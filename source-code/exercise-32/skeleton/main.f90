program temperature_distribution
    use iso_fortran_env, only: real64, int64
    use omp_lib, only: omp_get_num_threads, omp_get_wtime
    use arguments, only: argument, integer_value, fail
    use snapshot_io, only: read_snapshot
    implicit none (type, external)

    integer, parameter :: bins = 8
    character(:), allocatable :: path, message
    real(real64), allocatable :: field(:, :), row_sums(:)
    real(real64) :: dt
    integer :: steps, repeats, trial

    call read_options()
    call read_snapshot(path, field, dt, steps, message)
    if (allocated(message)) call fail(message)
    allocate(row_sums(size(field, 2)))
    do trial = 1, repeats
        ! Alternate the order so that each method gets to go first.
        if (mod(trial, 2) == 1) then
            call measure('ordinary')
            call measure('fixed')
        else
            call measure('fixed')
            call measure('ordinary')
        end if
    end do

contains

    pure integer function bin_index(value) result(k)
        real(real64), intent(in) :: value

        ! Quarter-unit bins with open-ended tails. Clamp before integer conversion.
        k = 1 + int(4 * min(1.75_real64, max(0.0_real64, value)))
    end function bin_index

    subroutine ordinary_sum(total, histogram, team)
        real(real64), intent(out) :: total
        integer(int64), intent(out) :: histogram(bins)
        integer, intent(out) :: team
        integer :: i, j, k

        total = 0.0_real64
        histogram = 0_int64
        ! TODO 1: Share the rows with schedule(runtime). Reduce both the
        ! floating-point total and the whole integer histogram by addition.
        do j = 1, size(field, 2)
            if (j == 1) team = omp_get_num_threads()
            do i = 1, size(field, 1)
                total = total + field(i, j)
                k = bin_index(field(i, j))
                histogram(k) = histogram(k) + 1_int64
            end do
        end do
        ! TODO: End the combined parallel loop here.
    end subroutine ordinary_sum

    subroutine fixed_sum(total, histogram, team)
        real(real64), intent(out) :: total
        integer(int64), intent(out) :: histogram(bins)
        integer, intent(out) :: team
        integer :: i, j, k
        real(real64) :: subtotal

        histogram = 0_int64
        ! TODO 2: Parallelise the rows and reduce only the histogram.
        ! Share row_sums. Give each thread its own subtotal.
        do j = 1, size(field, 2)
            if (j == 1) team = omp_get_num_threads()
            subtotal = 0.0_real64
            do i = 1, size(field, 1)
                subtotal = subtotal + field(i, j)
                k = bin_index(field(i, j))
                histogram(k) = histogram(k) + 1_int64
            end do
            row_sums(j) = subtotal
        end do
        ! TODO: End the combined parallel loop here.

        ! TODO 3: Replace this intrinsic with an explicit serial loop.
        ! Add the row sums in increasing index order, starting from zero.
        total = sum(row_sums)
    end subroutine fixed_sum

    subroutine measure(method)
        character(*), intent(in) :: method
        integer(int64) :: histogram(bins), points
        integer :: team
        real(real64) :: start, seconds, total, average

        points = size(field, kind=int64)
        start = omp_get_wtime()
        if (method == 'ordinary') then
            call ordinary_sum(total, histogram, team)
        else
            call fixed_sum(total, histogram, team)
        end if
        average = total / real(points, real64)
        seconds = omp_get_wtime() - start
        if (sum(histogram) /= points) call fail('Histogram must count every point once')
        print '(a,a,i0,a,es24.16e3,a,z16.16,a,es24.16)', method, ' threads = ', team, &
            ', mean = ', average, ', bits = ', transfer(average, 0_int64), ', seconds = ', seconds
        print '(a,*(1x,i0))', 'histogram =', histogram
    end subroutine measure

    subroutine read_options()
        character(:), allocatable :: token
        integer :: pos

        repeats = 1
        pos = 1
        do while (pos <= command_argument_count())
            token = argument(pos)
            select case (token)
            case ('-h', '--help')
                print '(a)', 'Usage: ' // argument(0) // ' FILE [--repeats N]'
                print '(a)', 'Compare ordinary and fixed-order means with eight histogram bins.'
                print '(a)', 'Bin boundaries: 0.25, 0.5, 0.75, 1, 1.25, 1.5, 1.75. Ties go to the higher bin.'
                stop, quiet=.true.
            case ('--repeats')
                pos = pos + 1
                if (pos > command_argument_count()) call fail('Missing --repeats value')
                repeats = integer_value(token, argument(pos))
                if (repeats < 1) call fail('--repeats must be positive')
            case default
                if (index(token, '-') == 1) call fail('Unknown option: ' // token)
                if (allocated(path)) call fail('Expected one snapshot file')
                path = token
            end select
            pos = pos + 1
        end do
        if (.not. allocated(path)) call fail('Missing snapshot file. Try --help')
    end subroutine read_options
end program temperature_distribution
