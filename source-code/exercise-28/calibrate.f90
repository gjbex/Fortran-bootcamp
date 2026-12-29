program calibrate
    use iso_fortran_env, only: real64
    use omp_lib, only: omp_get_wtime, omp_get_num_threads
    use ieee_arithmetic, only: ieee_is_finite
    implicit none

    integer, parameter :: block_size = 1024, passes = 12
    real(real64), parameter :: factor = 1.000001_real64, offset = 0.000001_real64
    real(real64), allocatable :: a(:), b(:)
    real(real64) :: block(block_size), start, stream_time, compute_time, expected, error
    integer :: n, iterations, threads, i, k, status
    character(32) :: option

    n = 4097**2
    iterations = 250000
    if (command_argument_count() > 0) then
        call get_command_argument(1, option)
        if (option /= '--small' .or. command_argument_count() /= 1) error stop 'Usage: ex28_calibrate [--small]'
        n = 4097
        iterations = 100
    end if
    allocate(a(n), b(n), stat=status)
    if (status /= 0) error stop 'Cannot allocate bandwidth arrays'
    a = 1.0_real64
    b = 0.0_real64

    ! Match the stencil's alternating grids and one input and output stream.
    start = omp_get_wtime()
    !$omp parallel default(none) shared(a, b, n, threads) private(k, i)
    !$omp single
    threads = omp_get_num_threads()
    !$omp end single
    do k = 1, passes / 2
        !$omp do simd schedule(static)
        do i = 1, n
            b(i) = factor * a(i)
        end do
        !$omp end do simd
        !$omp do simd schedule(static)
        do i = 1, n
            a(i) = factor * b(i)
        end do
        !$omp end do simd
    end do
    !$omp end parallel
    stream_time = omp_get_wtime() - start
    expected = factor**passes
    if (.not. all(ieee_is_finite(a)) .or. maxval(abs(a - expected)) > 1e-12_real64) error stop 'Scale check failed'

    ! Reuse a private 8 KiB block to measure arithmetic with little DRAM traffic.
    expected = 1.0_real64
    do k = 1, iterations
        expected = factor * expected + offset
    end do
    error = 0.0_real64
    start = omp_get_wtime()
    !$omp parallel default(none) shared(iterations, expected, threads) private(block, k, i) reduction(max:error)
    if (omp_get_num_threads() /= threads) error stop 'Team size changed'
    block = 1.0_real64
    do k = 1, iterations
        !$omp simd
        do i = 1, block_size
            block(i) = factor * block(i) + offset
        end do
        !$omp end simd
    end do
    if (.not. all(ieee_is_finite(block))) error stop 'Non-finite compute result'
    error = max(error, maxval(abs(block - expected)))
    !$omp end parallel
    compute_time = omp_get_wtime() - start
    if (error > 1e-9_real64) error stop 'Compute check failed'
    if (min(stream_time, compute_time) <= 0.0_real64) error stop 'Invalid clock interval'

    print '(a,i0)', 'threads = ', threads
    print '(a,es24.16)', 'GB/s = ', 16.0e-9_real64 * n * passes / stream_time
    print '(a,es24.16)', 'GFLOP/s = ', 2.0e-9_real64 * block_size * iterations * threads / compute_time
end program calibrate
