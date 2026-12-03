
/*----------------------------------------------------------------
  CPU-Multi-GPU Double Precision Matrix Multiplication (DGEMM)

  CPU: Manual matrix multiplication
  GPU: NVIDIA cuBLAS, distributed across all visible GPUs

  Each GPU calculates a separate set of output columns.
----------------------------------------------------------------*/

#include <stdio.h>
#include <stdlib.h>
#include <math.h>

#include <chrono>
#include <thread>
#include <vector>
#include <string>
#include <algorithm>

#include <cuda_runtime.h>
#include <cublas_v2.h>

#define N 1024

// Run the assigned columns of the matrix multiplication on one GPU.
bool run_on_gpu(
    int gpu_id,
    int start_col,
    int end_col,
    const double *A,
    const double *B,
    double *C_fromGPU,
    double &compute_ms,
    std::string &error)
{
    double *d_A = nullptr;
    double *d_B = nullptr;
    double *d_C = nullptr;

    cublasHandle_t handle = nullptr;
    cudaEvent_t start_event = nullptr;
    cudaEvent_t stop_event = nullptr;

    bool success = false;

    const double alpha = 1.0;
    const double beta = 0.0;
    float elapsed_ms = 0.0f;

    const int local_cols = end_col - start_col;
    const size_t matrix_bytes = (size_t)N * N * sizeof(double);
    const size_t local_bytes =
        (size_t)N * local_cols * sizeof(double);

    cudaError_t cuda_status = cudaSetDevice(gpu_id);

    if (cuda_status != cudaSuccess) {
        error = cudaGetErrorString(cuda_status);
        goto cleanup;
    }

    cuda_status = cudaMalloc((void **)&d_A, matrix_bytes);
    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": allocating A failed: " +
                cudaGetErrorString(cuda_status);
        goto cleanup;
    }

    cuda_status = cudaMalloc((void **)&d_B, local_bytes);
    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": allocating B failed: " +
                cudaGetErrorString(cuda_status);
        goto cleanup;
    }

    cuda_status = cudaMalloc((void **)&d_C, local_bytes);
    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": allocating C failed: " +
                cudaGetErrorString(cuda_status);
        goto cleanup;
    }

    // Copy the complete A matrix to this GPU.
    cuda_status = cudaMemcpy(
        d_A, A, matrix_bytes, cudaMemcpyHostToDevice);

    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": copying A failed: " +
                cudaGetErrorString(cuda_status);
        goto cleanup;
    }

    // Copy only this GPU's assigned columns of B.
    cuda_status = cudaMemcpy(
        d_B,
        B + (size_t)start_col * N,
        local_bytes,
        cudaMemcpyHostToDevice);

    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": copying B failed: " +
                cudaGetErrorString(cuda_status);
        goto cleanup;
    }

    {
        cublasStatus_t status = cublasCreate(&handle);

        if (status != CUBLAS_STATUS_SUCCESS) {
            error = "GPU " + std::to_string(gpu_id) +
                    ": cublasCreate failed";
            goto cleanup;
        }
    }

    cuda_status = cudaEventCreate(&start_event);
    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": creating start event failed";
        goto cleanup;
    }

    cuda_status = cudaEventCreate(&stop_event);
    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": creating stop event failed";
        goto cleanup;
    }


    // Time the cuBLAS computation on this GPU.
    cuda_status = cudaEventRecord(start_event);
    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": recording start event failed";
        goto cleanup;
    }

    {
        cublasStatus_t status = cublasDgemm(
            handle,
            CUBLAS_OP_N,
            CUBLAS_OP_N,
            N, local_cols, N,
            &alpha,
            d_A, N,
            d_B, N,
            &beta,
            d_C, N
        );

        if (status != CUBLAS_STATUS_SUCCESS) {
            error = "GPU " + std::to_string(gpu_id) +
                    ": cublasDgemm failed";
            goto cleanup;
        }
    }

    cuda_status = cudaEventRecord(stop_event);
    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": recording stop event failed";
        goto cleanup;
    }

    cuda_status = cudaEventSynchronize(stop_event);
    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": synchronizing computation failed";
        goto cleanup;
    }


    cuda_status = cudaEventElapsedTime(
        &elapsed_ms, start_event, stop_event);

    compute_ms = elapsed_ms;

    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": measuring computation time failed";
        goto cleanup;
    }

    // Copy this GPU's output columns back to the correct location.
    cuda_status = cudaMemcpy(
        C_fromGPU + (size_t)start_col * N,
        d_C,
        local_bytes,
        cudaMemcpyDeviceToHost);

    if (cuda_status != cudaSuccess) {
        error = "GPU " + std::to_string(gpu_id) +
                ": copying result failed: " +
                cudaGetErrorString(cuda_status);
        goto cleanup;
    }

    success = true;

cleanup:

    // Release resources on the GPU used by this thread.
    cudaSetDevice(gpu_id);

    if (start_event != nullptr)
        cudaEventDestroy(start_event);

    if (stop_event != nullptr)
        cudaEventDestroy(stop_event);

    if (handle != nullptr)
        cublasDestroy(handle);

    if (d_A != nullptr)
        cudaFree(d_A);

    if (d_B != nullptr)
        cudaFree(d_B);

    if (d_C != nullptr)
        cudaFree(d_C);

    return success;
}

int main()
{
    int num_gpus = 0;

    cudaError_t cuda_status = cudaGetDeviceCount(&num_gpus);

    if (cuda_status != cudaSuccess || num_gpus == 0) {
        fprintf(stderr, "No usable NVIDIA GPUs detected.\n");
        return EXIT_FAILURE;
    }

    printf("Matrix size: %d x %d\n", N, N);
    printf("Visible GPUs: %d\n", num_gpus);

    // Allocate CPU matrices.
    const size_t matrix_elements = (size_t)N * N;

    std::vector<double> A(matrix_elements);
    std::vector<double> B(matrix_elements);
    std::vector<double> C(matrix_elements, 0.0);
    std::vector<double> C_fromGPU(matrix_elements, 0.0);

    // Generate input matrices using the same method as the
    // single-GPU NVIDIA example.
    srand(1);

    const double max_value = 10.0;

    for (size_t i = 0; i < matrix_elements; i++) {
        A[i] = (double)rand() / (double)(RAND_MAX / max_value);
        B[i] = (double)rand() / (double)(RAND_MAX / max_value);
    }

    // ----------------------------------------------------------
    // CPU matrix multiplication
    // ----------------------------------------------------------

    printf("Running CPU DGEMM (manual implementation)...\n");

    auto cpu_start = std::chrono::steady_clock::now();

    for (int col = 0; col < N; col++) {
        for (int row = 0; row < N; row++) {
            double sum = 0.0;

            for (int k = 0; k < N; k++) {
                sum += A[(size_t)k * N + row] *
                       B[(size_t)col * N + k];
            }

            C[(size_t)col * N + row] = sum;
        }
    }

    auto cpu_end = std::chrono::steady_clock::now();

    double cpu_seconds =
        std::chrono::duration<double>(
            cpu_end - cpu_start).count();

    printf("CPU DGEMM completed.\n");

    // ----------------------------------------------------------
    // Multi-GPU matrix multiplication
    // ----------------------------------------------------------

    printf("Running multi-GPU DGEMM using NVIDIA cuBLAS...\n");

    std::vector<std::thread> workers;
    std::vector<double> gpu_compute_ms(num_gpus, 0.0);
    std::vector<std::string> errors(num_gpus);
    std::vector<bool> gpu_success(num_gpus, false);

    auto gpu_start = std::chrono::steady_clock::now();

    for (int gpu = 0; gpu < num_gpus; gpu++) {

        // Divide the output columns among the visible GPUs.
        int start_col = gpu * N / num_gpus;
        int end_col = (gpu + 1) * N / num_gpus;

        printf("GPU %d assigned columns %d to %d\n",
               gpu, start_col, end_col - 1);

        workers.emplace_back(
            run_on_gpu,
            gpu,
            start_col,
            end_col,
            A.data(),
            B.data(),
            C_fromGPU.data(),
            std::ref(gpu_compute_ms[gpu]),
            std::ref(errors[gpu])
        );
    }

    for (auto &worker : workers) {
        worker.join();
    }

    auto gpu_end = std::chrono::steady_clock::now();

    double gpu_end_to_end_seconds =
        std::chrono::duration<double>(
            gpu_end - gpu_start).count();

    bool all_gpus_successful = true;
    double max_gpu_compute_ms = 0.0;

    for (int gpu = 0; gpu < num_gpus; gpu++) {
        if (!errors[gpu].empty()) {
            fprintf(stderr, "%s\n", errors[gpu].c_str());
            all_gpus_successful = false;
        }

        max_gpu_compute_ms =
            std::max(max_gpu_compute_ms, gpu_compute_ms[gpu]);
    }

    if (!all_gpus_successful) {
        fprintf(stderr, "Multi-GPU computation failed.\n");
        return EXIT_FAILURE;
    }

    printf("Multi-GPU DGEMM completed.\n");

    // ----------------------------------------------------------
    // Compare CPU and multi-GPU results
    // ----------------------------------------------------------

    printf("Checking CPU and multi-GPU results...\n");

    const double tolerance = 1.0e-12;
    double max_error = 0.0;
    int mismatches = 0;

    for (size_t i = 0; i < matrix_elements; i++) {

        double error = fabs(C[i] - C_fromGPU[i]);
        double allowed_error =
            tolerance * (1.0 + fabs(C[i]));

        if (error > allowed_error) {
            if (mismatches < 10) {
                fprintf(stderr,
                    "Mismatch at element %zu: CPU=%f GPU=%f Error=%e\n",
                    i, C[i], C_fromGPU[i], error);
            }

            mismatches++;
        }

        if (error > max_error) {
            max_error = error;
        }
    }

    // ----------------------------------------------------------
    // Print timing and correctness results
    // ----------------------------------------------------------

    printf("\n--- Results ---\n");
    printf("Matrix size: %d x %d\n", N, N);
    printf("Number of GPUs: %d\n", num_gpus);
    printf("CPU time: %.6f seconds\n", cpu_seconds);
    printf("Multi-GPU computation time (slowest GPU): %.6f seconds\n",
           max_gpu_compute_ms / 1000.0);
    printf("Multi-GPU end-to-end time: %.6f seconds\n",
           gpu_end_to_end_seconds);
    printf("Maximum absolute error: %e\n", max_error);
    printf("Numerical mismatches: %d\n", mismatches);

    if (max_gpu_compute_ms > 0.0) {
        printf("CPU / GPU compute speedup: %.3fx\n",
               cpu_seconds / (max_gpu_compute_ms / 1000.0));
    }

    if (gpu_end_to_end_seconds > 0.0) {
        printf("CPU / GPU end-to-end speedup: %.3fx\n",
               cpu_seconds / gpu_end_to_end_seconds);
    }

    if (mismatches == 0) {
        printf("__SUCCESS__\n");
    } else {
        printf("__FAILURE__\n");
    }

    return (mismatches == 0) ? EXIT_SUCCESS : EXIT_FAILURE;
}
