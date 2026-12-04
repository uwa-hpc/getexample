
#include <stdlib.h>
#include <stdio.h>
#include <omp.h>

int main(void)
{
    // Number of elements in each vector
    const int N = 100000000;

    // Check whether an OpenMP target device is available
    int num_devices = omp_get_num_devices();

    // Timing variables
    double start_time, stop_time, elapsed_time;

    // Calculate memory required for each array
    size_t bytes_in_array = N * sizeof(double);

    if (num_devices == 0) {
        printf("Error: No OpenMP GPU device is available.\n");
        return 1;
    }

    // Allocate memory for the three host arrays
    double *A = malloc(bytes_in_array);
    double *B = malloc(bytes_in_array);
    double *C = malloc(bytes_in_array);

    // Check whether memory allocation succeeded
    if (A == NULL || B == NULL || C == NULL) {
        printf("Error: Memory allocation failed.\n");
        free(A);
        free(B);
        free(C);
        return 1;
    }

    // Initialise the input vectors and output vector
    for (int i = 0; i < N; i++) {
        A[i] = 1.0;
        B[i] = 2.0;
        C[i] = 0.0;
    }

    // Start timing the GPU vector addition, including data transfers
    start_time = omp_get_wtime();

    // Transfer input vectors to the GPU and output vector back to the host
    #pragma omp target map(to: A[0:N], B[0:N]) map(from: C[0:N])
    {
        #pragma omp teams distribute parallel for
        for (int i = 0; i < N; i++) {
            C[i] = A[i] + B[i];
        }
    }

    // Stop timing
    stop_time = omp_get_wtime();
    elapsed_time = stop_time - start_time;


    // Verify that every result is correct
    for (int i = 0; i < N; i++) {
        if (C[i] != 3.0) {
            printf("Error: C[%d] = %f instead of 3.0\n", i, C[i]);
            free(A);
            free(B);
            free(C);
            return 1;
        }
    }

    // Print execution results
    printf("OpenMP GPU vector addition completed successfully.\n");
    printf("Number of elements      : %d\n", N);
    printf("Available GPU devices   : %d\n", num_devices);
    printf("Execution location      : GPU\n");
    printf("All results verified    : PASS\n");
    printf("Elapsed Time (s)         : %.06f\n", elapsed_time);

    // Release allocated memory
    free(A);
    free(B);
    free(C);

    return 0;
}
