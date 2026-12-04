program CPU_GPU_VectorAddition_PGI

    use iso_fortran_env, only: int64

    implicit none

    ! ----------------------------------------------------------
    ! Fixed vector size
    ! ----------------------------------------------------------

    integer, parameter :: N = 100000

    ! ----------------------------------------------------------
    ! Variables and arrays
    ! ----------------------------------------------------------

    real(8), allocatable :: A(:), B(:), C(:), C_CPU(:)

    integer :: i
    integer :: mismatches

    integer(int64) :: cpu_start, cpu_end
    integer(int64) :: gpu_start, gpu_end
    integer(int64) :: clock_rate

    real(8) :: cpu_elapsed, gpu_elapsed
    real(8) :: max_error
    real(8) :: gpu_average

    allocate(A(N), B(N), C(N), C_CPU(N))

    ! ----------------------------------------------------------
    ! Initialise input vectors
    ! ----------------------------------------------------------

    do i = 1, N
        A(i) = sin(real(i,8))**2
        B(i) = cos(real(i,8))**2
    end do

    ! ----------------------------------------------------------
    ! Get wall-clock timer resolution
    ! ----------------------------------------------------------

    call system_clock(count_rate=clock_rate)

    ! ----------------------------------------------------------
    ! CPU vector addition
    ! ----------------------------------------------------------

    call system_clock(count=cpu_start)

    do i = 1, N
        C_CPU(i) = A(i) + B(i)
    end do

    call system_clock(count=cpu_end)

    cpu_elapsed = real(cpu_end - cpu_start, 8) / real(clock_rate, 8)

    ! ----------------------------------------------------------
    ! GPU vector addition using NVIDIA OpenACC
    ! ----------------------------------------------------------

    call system_clock(count=gpu_start)

    !$acc data copyin(A, B) copyout(C)

    !$acc parallel loop
    do i = 1, N
        C(i) = A(i) + B(i)
    end do
    !$acc end parallel loop

    !$acc end data

    call system_clock(count=gpu_end)

    gpu_elapsed = real(gpu_end - gpu_start, 8) / real(clock_rate, 8)

    ! ----------------------------------------------------------
    ! Check numerical correctness
    ! ----------------------------------------------------------

    max_error = 0.0d0
    mismatches = 0

    do i = 1, N

        max_error = max(max_error, abs(C(i) - C_CPU(i)))

        if (abs(C(i) - C_CPU(i)) > 1.0d-12) then
            mismatches = mismatches + 1
        end if

    end do

    ! ----------------------------------------------------------
    ! Calculate average
    ! ----------------------------------------------------------

    gpu_average = sum(C) / real(N,8)

    ! ----------------------------------------------------------
    ! Display results
    ! ----------------------------------------------------------

    print *, "========================================"
    print *, " PGI / NVIDIA OpenACC Vector Addition"
    print *, "========================================"

    print *, "Vector size: ", N

    print *, "CPU wall-clock time: ", cpu_elapsed, " seconds"
    print *, "GPU end-to-end wall-clock time: ", gpu_elapsed, " seconds"

    print *, "GPU average: ", gpu_average
    print *, "Expected average: ", 1.0d0

    print *, "Maximum absolute error: ", max_error
    print *, "Numerical mismatches: ", mismatches

    ! ----------------------------------------------------------
    ! Verify result
    ! ----------------------------------------------------------

    if (mismatches == 0 .and. &
        abs(gpu_average - 1.0d0) < 1.0d-12) then

        print *, "__SUCCESS__"

    else

        print *, "__FAILURE__"

        deallocate(A, B, C, C_CPU)
        stop 1

    end if

    deallocate(A, B, C, C_CPU)

end program CPU_GPU_VectorAddition_PGI
