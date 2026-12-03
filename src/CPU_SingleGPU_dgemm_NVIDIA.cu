
/*----------------------------------------------------------------
  CPU Single-GPU Double Precision Matrix Multiplication (DGEMM)

  CPU: Manual matrix multiplication
  GPU: NVIDIA CUDA and cuBLAS

  Computes C = A * B on the CPU and one NVIDIA GPU.
  Compares both results for correctness and reports timings.
----------------------------------------------------------------*/

#include <stdio.h>
#include <stdlib.h>
#include <math.h>
#include <time.h>

#include <cuda_runtime.h>
#include <cublas_v2.h>

#define N 1024

#define CUDA_CHECK(call)                                            \
do {                                                                \
    cudaError_t err = (call);                                       \
    if (err != cudaSuccess) {                                       \
        fprintf(stderr, "CUDA error at %s:%d: %s\n",                 \
                __FILE__, __LINE__, cudaGetErrorString(err));       \
        exit(EXIT_FAILURE);                                         \
    }                                                               \
} while (0)

#define CUBLAS_CHECK(call)                                          \
do {                                                                \
    cublasStatus_t status = (call);                                 \
    if (status != CUBLAS_STATUS_SUCCESS) {                           \
        fprintf(stderr, "cuBLAS error at %s:%d: code %d\n",          \
                __FILE__, __LINE__, (int)status);                   \
        exit(EXIT_FAILURE);                                         \
    }                                                               \
} while (0)

int main(void)
{
    const size_t bytes = (size_t)N * N * sizeof(double);

    const double alpha = 1.0;
    const double beta = 0.0;

    printf("========================================\n");
    printf(" NVIDIA Single-GPU DGEMM Example\n");
    printf(" Matrix size: %d x %d\n", N, N);
    printf("========================================\n");

    // ----------------------------------------------------------
    // Allocate CPU matrices
    // ----------------------------------------------------------

    double *A = (double *)malloc(bytes);
    double *B = (double *)malloc(bytes);
    double *C = (double *)malloc(bytes);
    double *C_fromGPU = (double *)malloc(bytes);

    if (!A || !B || !C || !C_fromGPU) {
        fprintf(stderr, "CPU memory allocation failed\n");
        free(A);
        free(B);
        free(C);
        free(C_fromGPU);
        return EXIT_FAILURE;
    }

    // ----------------------------------------------------------
    // Generate reproducible input matrices
    // ----------------------------------------------------------

    srand(1);

    for (int i = 0; i < N * N; i++) {
        A[i] = (double)rand() / RAND_MAX * 10.0;
        B[i] = (double)rand() / RAND_MAX * 10.0;
        C[i] = 0.0;
    }

    // ----------------------------------------------------------
    // CPU matrix multiplication
    // ----------------------------------------------------------

    printf("\nRunning CPU DGEMM...\n");

    double cpu_start = (double)clock() / CLOCKS_PER_SEC;

    for (int col = 0; col < N; col++) {
        for (int row = 0; row < N; row++) {
            double sum = 0.0;

            for (int k = 0; k < N; k++) {
                sum += A[k * N + row] * B[col * N + k];
            }

            C[col * N + row] = alpha * sum + beta * C[col * N + row];
        }
    }

    double cpu_end = (double)clock() / CLOCKS_PER_SEC;
    double cpu_time = cpu_end - cpu_start;

    printf("CPU DGEMM completed.\n");
    printf("CPU time: %.6f seconds\n", cpu_time);

    // ----------------------------------------------------------
    // Select one allocated NVIDIA GPU
    // ----------------------------------------------------------

    int device_count = 0;
    CUDA_CHECK(cudaGetDeviceCount(&device_count));

    if (device_count < 1) {
        fprintf(stderr, "No NVIDIA GPU available to this job\n");
        return EXIT_FAILURE;
    }

    CUDA_CHECK(cudaSetDevice(0));

    cudaDeviceProp device_prop;
    CUDA_CHECK(cudaGetDeviceProperties(&device_prop, 0));

    printf("\nUsing GPU: %s\n", device_prop.name);

    // ----------------------------------------------------------
    // Allocate GPU memory
    // ----------------------------------------------------------

    double *d_A = NULL;
    double *d_B = NULL;
    double *d_C = NULL;

    CUDA_CHECK(cudaMalloc((void **)&d_A, bytes));
    CUDA_CHECK(cudaMalloc((void **)&d_B, bytes));
    CUDA_CHECK(cudaMalloc((void **)&d_C, bytes));

    // ----------------------------------------------------------
    // Create cuBLAS handle
    // ----------------------------------------------------------

    cublasHandle_t handle;
    CUBLAS_CHECK(cublasCreate(&handle));

    // ----------------------------------------------------------
    // GPU end-to-end timing
    // Includes transfers, DGEMM and result transfer
    // ----------------------------------------------------------

    printf("\nRunning NVIDIA cuBLAS DGEMM...\n");

    cudaEvent_t total_start, total_end;
    cudaEventCreate(&total_start);
    cudaEventCreate(&total_end);

    cudaEventRecord(total_start);

    CUDA_CHECK(cudaMemcpy(d_A, A, bytes, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_B, B, bytes, cudaMemcpyHostToDevice));
    CUDA_CHECK(cudaMemcpy(d_C, C, bytes, cudaMemcpyHostToDevice));

    // ----------------------------------------------------------
    // GPU computation timing
    // ----------------------------------------------------------

    cudaEvent_t compute_start, compute_end;
    cudaEventCreate(&compute_start);
    cudaEventCreate(&compute_end);

    cudaEventRecord(compute_start);

    CUBLAS_CHECK(cublasDgemm(
        handle,
        CUBLAS_OP_N,
        CUBLAS_OP_N,
        N, N, N,
        &alpha,
        d_A, N,
        d_B, N,
        &beta,
        d_C, N
    ));

    cudaEventRecord(compute_end);
    cudaEventSynchronize(compute_end);

    float gpu_compute_ms = 0.0f;
    cudaEventElapsedTime(&gpu_compute_ms, compute_start, compute_end);

    // Copy result back to CPU
    CUDA_CHECK(cudaMemcpy(
        C_fromGPU, d_C, bytes, cudaMemcpyDeviceToHost
    ));

    cudaEventRecord(total_end);
    cudaEventSynchronize(total_end);

    float gpu_total_ms = 0.0f;
    cudaEventElapsedTime(&gpu_total_ms, total_start, total_end);

    printf("GPU DGEMM completed.\n");

    // ----------------------------------------------------------
    // Compare CPU and GPU results
    // ----------------------------------------------------------

    printf("\nChecking numerical correctness...\n");

    const double tolerance = 1.0e-12;
    double max_error = 0.0;
    int mismatch_count = 0;

    for (int i = 0; i < N * N; i++) {
        double error = fabs(C[i] - C_fromGPU[i]);
        double allowed_error = tolerance * (1.0 + fabs(C[i]));

        if (error > max_error) {
            max_error = error;
        }

        if (error > allowed_error) {
            mismatch_count++;
        }
    }

    // ----------------------------------------------------------
    // Display benchmark results
    // ----------------------------------------------------------

    printf("\n========================================\n");
    printf(" Benchmark Results\n");
    printf("========================================\n");

    printf("Matrix size:              %d x %d\n", N, N);
    printf("GPU:                      %s\n", device_prop.name);
    printf("CPU time:                 %.6f seconds\n", cpu_time);
    printf("GPU computation time:     %.6f seconds\n",
           gpu_compute_ms / 1000.0);
    printf("GPU end-to-end time:      %.6f seconds\n",
           gpu_total_ms / 1000.0);
    printf("Maximum absolute error:   %.12e\n", max_error);
    printf("Numerical mismatches:     %d\n", mismatch_count);

    if (gpu_total_ms > 0.0f) {
        printf("CPU/GPU compute speedup:  %.3fx\n",
               (cpu_time * 1000.0) / gpu_compute_ms);
    }

    printf("========================================\n");

    // ----------------------------------------------------------
    // Clean up
    // ----------------------------------------------------------

    CUBLAS_CHECK(cublasDestroy(handle));

    cudaEventDestroy(total_start);
    cudaEventDestroy(total_end);
    cudaEventDestroy(compute_start);
    cudaEventDestroy(compute_end);

    CUDA_CHECK(cudaFree(d_A));
    CUDA_CHECK(cudaFree(d_B));
    CUDA_CHECK(cudaFree(d_C));

    free(A);
    free(B);
    free(C);
    free(C_fromGPU);

    if (mismatch_count != 0) {
        fprintf(stderr, "\n__FAILURE__: CPU and GPU results differ\n");
        return EXIT_FAILURE;
    }

    printf("\n__SUCCESS__\n");

    return EXIT_SUCCESS;
}
