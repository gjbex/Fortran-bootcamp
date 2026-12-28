program temperature_statistics
    use iso_fortran_env, only: real64, int64
    use arguments, only: argument, real_value, fail
    use snapshot_io, only: read_snapshot
    implicit none

    real(real64), allocatable :: field(:, :)
    real(real64), allocatable :: mean_over_x(:), mean_over_y(:)
    real(real64) :: dt, threshold, minimum, maximum, average
    integer :: steps, peak_location(2)
    integer(int64) :: count_above_threshold
    logical :: peak_only, profiles
    character(:), allocatable :: filename, message

    call read_options(filename, threshold, peak_only, profiles)
    call read_snapshot(filename, field, dt, steps, message)
    if (allocated(message)) call fail(message)

    ! TODO: Replace the placeholder results with two calls selected by peak_only.
    ! In peak-only mode request maximum and peak_location by keyword.
    minimum = 0.0_real64
    maximum = 0.0_real64
    average = 0.0_real64
    peak_location = 0
    count_above_threshold = 0_int64

    print '(a,i0,a,i0)', 'grid = ', size(field, 1), ' x ', size(field, 2)
    print '(a,es24.16e3)', 'time = ', dt * steps
    print '(a,es24.16e3)', 'maximum = ', maximum
    print '(a,i0,a,i0,a)', 'location = (', peak_location(1), ', ', peak_location(2), ')'
    if (.not. peak_only) then
        print '(a,es24.16e3)', 'minimum = ', minimum
        print '(a,es24.16e3)', 'mean = ', average
        print '(a,es24.16e3)', 'threshold = ', threshold
        print '(a,i0)', 'above = ', count_above_threshold
    end if
    if (profiles) then
        allocate(mean_over_x(size(field, 2)), mean_over_y(size(field, 1)))
        ! TODO: Replace these placeholders with a keyword call requesting just the two profiles.
        mean_over_x = 0.0_real64
        mean_over_y = 0.0_real64
        print '(a,*(1x,es24.16e3))', 'mean over x (by y) =', mean_over_x
        print '(a,*(1x,es24.16e3))', 'mean over y (by x) =', mean_over_y
    end if

contains

    ! TODO: Write a pure subroutine compute_statistics(values, limit, &
    !     minimum, maximum, average, peak_location, count_above_threshold, &
    !     mean_over_x, mean_over_y).
    ! Use sum with dim and divide by the number of points along the reduced axis.
    ! Only values and limit are required. Guard each reduction with present().

    subroutine read_options(path, limit, only_peak, show_profiles)
        character(:), allocatable, intent(out) :: path
        real(real64), intent(out) :: limit
        logical, intent(out) :: only_peak, show_profiles
        character(:), allocatable :: token
        integer :: position

        limit = 0.5_real64
        only_peak = .false.
        show_profiles = .false.
        position = 1
        do while (position <= command_argument_count())
            token = argument(position)
            select case (token)
            case ('-h', '--help')
                print '(a)', 'Usage: ' // argument(0) // ' FILE [--threshold VALUE] [--peak-only | --profiles]'
                print '(a)', 'Profiles add the mean over x for each row and over y for each column.'
                print '(a)', 'Count grid points strictly above VALUE (default 0.5).'
                print '(a)', 'Peak-only mode reports grid, time, maximum and one-based location.'
                stop, quiet=.true.
            case ('--peak-only')
                only_peak = .true.
            case ('--profiles')
                show_profiles = .true.
            case ('--threshold')
                position = position + 1
                if (position > command_argument_count()) call fail('Missing --threshold value')
                limit = real_value(token, argument(position))
            case default
                if (index(token, '-') == 1) call fail('Unknown option: ' // token)
                if (allocated(path)) call fail('Expected one snapshot file')
                path = token
            end select
            position = position + 1
        end do
        if (.not. allocated(path)) call fail('Missing snapshot file. Try --help')
        if (only_peak .and. show_profiles) call fail('Choose either --peak-only or --profiles')
    end subroutine read_options
end program temperature_statistics
