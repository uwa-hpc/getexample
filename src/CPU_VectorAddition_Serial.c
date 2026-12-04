
#include <stdlib.h>
#include <stdio.h>
#include <sys/time.h>

int main(void)
{
    // Number of elements in each vector
    const int N = 100000000;

    // Timing variables
    struct timeval start_time, stop_time, elapsed_time;

    // Calculate memory required for each array
    size_t bytes_in_array = N * sizeof(double);

    // Allocate memory for the three arrays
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

    // Start timing the vector addition
    gettimeofday(&start_time, NULL);

    // Add corresponding elements from A and B
    for (int i = 0; i < N; i++) {
        C[i] = A[i] + B[i];
    }

    // Stop timing
    gettimeofday(&stop_time, NULL);
    timersub(&stop_time, &start_time, &elapsed_time);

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
    printf("Vector addition completed successfully.\n");
    printf("Number of elements      : %d\n", N);
    printf("All results verified    : PASS\n");
    printf("Elapsed Time (s)         : %.06f\n",
           elapsed_time.tv_sec + elapsed_time.tv_usec / 1000000.0);

    // Release allocated memory
    free(A);
    free(B);
    free(C);

    return 0;
}
