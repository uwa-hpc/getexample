/*---------------------------------------------------------------
  CPU-GPU Double Precision Matrix Multiplication (DGEMM)

  CPU: Manual matrix multiplication
  GPU: NVIDIA cuBLAS

  Performs matrix multiplication on both CPU and GPU and
  compares the results for correctness.
----------------------------------------------------------------*/

#include <stdio.h>
#include <stdlib.h>
#include <math.h>

#include <cuda_runtime.h>
#include <cublas_v2.h>

// CUDA error checking
#define cudaErrorCheck(call)                                      \
do {                                                              \
    cudaError_t err = call;                                       \
    if (err != cudaSuccess) {                                     \
        fprintf(stderr, "CUDA Error at %s:%d: %s\n",               \
                __FILE__, __LINE__, cudaGetErrorString(err));     \
        return EXIT_FAILURE;                                      \
    }                                                             \
} while (0)

#define N 512

int main(int argc, char *argv[])
{
    // Select GPU
    cudaErrorCheck(cudaSetDevice(0));

    // Allocate CPU matrices
    double *A = (double *)malloc(N * N * sizeof(double));
    double *B = (double *)malloc(N * N * sizeof(double));
    double *C = (double *)malloc(N * N * sizeof(double));
    double *C_fromGPU = (double *)malloc(N * N * sizeof(double));

    if (!A || !B || !C || !C_fromGPU) {
        fprintf(stderr, "CPU memory allocation failed\n");
        return EXIT_FAILURE;
    }

    // Generate input matrices
    srand(1);

    double max_value = 10.0;

    for (int i = 0; i < N * N; i++) {
        A[i] = (double)rand() / (double)(RAND_MAX / max_value);
        B[i] = (double)rand() / (double)(RAND_MAX / max_value);
        C[i] = 0.0;
    }

    // Allocate GPU matrices
    double *d_A, *d_B, *d_C;

    cudaErrorCheck(cudaMalloc((void **)&d_A, N * N * sizeof(double)));
    cudaErrorCheck(cudaMalloc((void **)&d_B, N * N * sizeof(double)));
    cudaErrorCheck(cudaMalloc((void **)&d_C, N * N * sizeof(double)));

    // Copy input matrices to GPU
    cudaErrorCheck(cudaMemcpy(d_A, A, N * N * sizeof(double),
                              cudaMemcpyHostToDevice));

    cudaErrorCheck(cudaMemcpy(d_B, B, N * N * sizeof(double),
                              cudaMemcpyHostToDevice));

    cudaErrorCheck(cudaMemcpy(d_C, C, N * N * sizeof(double),
                              cudaMemcpyHostToDevice));

    const double alpha = 1.0;
    const double beta = 0.0;

    // ----------------------------------------------------------
    // CPU matrix multiplication (manual implementation)
    // ----------------------------------------------------------

    printf("Running CPU DGEMM (manual implementation)...\n");

    // CPU matrix multiplication (column-major layout)
    for (int col = 0; col < N; col++) {
        for (int row = 0; row < N; row++) {
            double sum = 0.0;

            for (int k = 0; k < N; k++) {
                sum += A[k * N + row] * B[col * N + k];
            }

            C[col * N + row] = alpha * sum + beta * C[col * N + row];
        }
    }

    printf("CPU DGEMM completed.\n");

    // ----------------------------------------------------------
    // GPU matrix multiplication using NVIDIA cuBLAS
    // ----------------------------------------------------------

    printf("Running GPU DGEMM using NVIDIA cuBLAS...\n");

    cublasHandle_t handle;

    cublasStatus_t status = cublasCreate(&handle);

    if (status != CUBLAS_STATUS_SUCCESS) {
        fprintf(stderr, "cublasCreate failed with code %d\n", status);
        return EXIT_FAILURE;
    }

    status = cublasDgemm(
        handle,
        CUBLAS_OP_N,
        CUBLAS_OP_N,
        N, N, N,
        &alpha,
        d_A, N,
        d_B, N,
        &beta,
        d_C, N
    );

    if (status != CUBLAS_STATUS_SUCCESS) {
        fprintf(stderr, "cublasDgemm failed with code %d\n", status);
        cublasDestroy(handle);
        return EXIT_FAILURE;
    }

    printf("GPU DGEMM completed.\n");

    // Copy GPU result back to CPU
    cudaErrorCheck(cudaMemcpy(C_fromGPU, d_C,
                              N * N * sizeof(double),
                              cudaMemcpyDeviceToHost));

    // ----------------------------------------------------------
    // Compare CPU and GPU results
    // ----------------------------------------------------------

    printf("Checking CPU and GPU results...\n");

    double tolerance = 1.0e-12;
    double max_error = 0.0;

    for (int i = 0; i < N * N; i++) {

        double error = fabs(C[i] - C_fromGPU[i]);
        double allowed_error = tolerance * (1.0 + fabs(C[i]));

        if (error > allowed_error) {
            fprintf(stderr,
                    "Mismatch at element %d: CPU=%f GPU=%f Error=%e\n",
                    i, C[i], C_fromGPU[i], error);

            cublasDestroy(handle);
            return EXIT_FAILURE;
        }

        if (error > max_error) {
            max_error = error;
        }
    }

    // ----------------------------------------------------------
    // Clean up
    // ----------------------------------------------------------

    cublasDestroy(handle);

    cudaErrorCheck(cudaFree(d_A));
    cudaErrorCheck(cudaFree(d_B));
    cudaErrorCheck(cudaFree(d_C));

    free(A);
    free(B);
    free(C);
    free(C_fromGPU);

    printf("Maximum absolute error: %e\n", max_error);
    printf("__SUCCESS__\n");

    return EXIT_SUCCESS;
}
