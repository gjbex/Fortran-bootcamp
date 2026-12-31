program count_hot_points
    use iso_fortran_env, only: real64, int64, error_unit
    use omp_lib, only: omp_get_num_threads, omp_get_wtime
    use arguments, only: argument, real_value, integer_value, fail
    use snapshot_io, only: read_snapshot
    implicit none (type, external)

    character(*), parameter :: methods(*) = [character(9) :: 'atomic', 'critical', 'reduction']
    character(:), allocatable :: path, method, message
    real(real64), allocatable :: field(:, :)
    real(real64) :: threshold, dt
    integer(int64) :: expected
    integer :: steps, repeats, trial, k

    call read_options()
    call read_snapshot(path, field, dt, steps, message)
    if (allocated(message)) call fail(message)
    expected = count(field > threshold, kind=int64)
    print '(a,i0)', 'reference = ', expected
    if (method == 'race') write(error_unit, '(a)') 'Warning: intentional data race. Do not rely on this count.'

    do trial = 1, repeats
        if (method == 'all') then
            ! Rotate which protected method runs first on each pass.
            do k = 1, size(methods)
                call measure(trim(methods(1 + mod(trial-1+k-1, size(methods)))))
            end do
        else
            call measure(method)
        end if
    end do

contains

    subroutine measure(which)
        character(*), intent(in) :: which
        integer(int64) :: above
        integer :: team
        real(real64) :: start, seconds

        above = 0_int64
        start = omp_get_wtime()
        select case (which)
        case ('race')
            call count_unsafe(above, team)
        case ('atomic')
            call count_atomic(above, team)
        case ('critical')
            call count_critical(above, team)
        case ('reduction')
            call count_reduction(above, team)
        end select
        seconds = omp_get_wtime() - start
        print '(a,a,i0,a,i0,a,es24.16)', which, ' threads = ', team, ', above = ', above, ', seconds = ', seconds
        if (which /= 'race' .and. above /= expected) call fail('Count disagrees with serial reference')
    end subroutine measure

    subroutine count_unsafe(above, team)
        integer(int64), intent(inout) :: above
        integer, intent(out) :: team
        integer :: i, j

        ! Deliberately incorrect. Two threads can overwrite each other's increments.
        !$omp parallel do default(none) shared(field, threshold, above, team) private(i) schedule(static)
        do j = 1, size(field, 2)
            if (j == 1) team = omp_get_num_threads()
            do i = 1, size(field, 1)
                if (field(i, j) > threshold) above = above + 1_int64
            end do
        end do
        !$omp end parallel do
    end subroutine count_unsafe

    subroutine count_atomic(above, team)
        integer(int64), intent(inout) :: above
        integer, intent(out) :: team
        integer :: i, j

        error stop 'Finish the atomic counter before running it'
        !$omp parallel do default(none) shared(field, threshold, above, team) private(i) schedule(static)
        do j = 1, size(field, 2)
            if (j == 1) team = omp_get_num_threads()
            do i = 1, size(field, 1)
                if (field(i, j) > threshold) then
                    ! TODO 1: Protect the increment with an atomic update.
                    above = above + 1_int64
                end if
            end do
        end do
        !$omp end parallel do
    end subroutine count_atomic

    subroutine count_critical(above, team)
        integer(int64), intent(inout) :: above
        integer, intent(out) :: team
        integer :: i, j

        error stop 'Finish the critical counter before running it'
        !$omp parallel do default(none) shared(field, threshold, above, team) private(i) schedule(static)
        do j = 1, size(field, 2)
            if (j == 1) team = omp_get_num_threads()
            do i = 1, size(field, 1)
                if (field(i, j) > threshold) then
                    ! TODO 2: Start a named critical region.
                    above = above + 1_int64
                    ! TODO 2: End the same named region.
                end if
            end do
        end do
        !$omp end parallel do
    end subroutine count_critical

    subroutine count_reduction(above, team)
        integer(int64), intent(inout) :: above
        integer, intent(out) :: team
        integer :: i, j

        ! TODO 3: Move above out of shared and into a sum reduction.
        error stop 'Finish the reduction counter before running it'
        !$omp parallel do default(none) shared(field, threshold, above, team) private(i) schedule(static)
        do j = 1, size(field, 2)
            if (j == 1) team = omp_get_num_threads()
            do i = 1, size(field, 1)
                if (field(i, j) > threshold) above = above + 1_int64
            end do
        end do
        !$omp end parallel do
    end subroutine count_reduction

    subroutine read_options()
        character(:), allocatable :: token, value
        integer :: pos

        method = 'reduction'
        threshold = 0.5_real64
        repeats = 1
        pos = 1
        do while (pos <= command_argument_count())
            token = argument(pos)
            select case (token)
            case ('-h', '--help')
                print '(a)', 'Usage: ' // argument(0) // ' FILE [--threshold VALUE] [--method NAME] [--repeats N]'
                print '(a)', 'Count all points strictly above VALUE (default 0.5).'
                print '(a)', 'Methods: reduction (default), atomic, critical, all (safe methods), race (unsafe).'
                stop, quiet=.true.
            case ('--threshold', '--method', '--repeats')
                pos = pos + 1
                if (pos > command_argument_count()) call fail('Missing value for ' // token)
                value = argument(pos)
                select case (token)
                case ('--threshold')
                    threshold = real_value(token, value)
                case ('--method')
                    method = value
                    if (.not. any(method == methods) .and. method /= 'race' .and. method /= 'all') &
                        call fail('Unknown method: ' // method)
                case ('--repeats')
                    repeats = integer_value(token, value)
                    if (repeats < 1) call fail('--repeats must be positive')
                end select
            case default
                if (index(token, '-') == 1) call fail('Unknown option: ' // token)
                if (allocated(path)) call fail('Expected one snapshot file')
                path = token
            end select
            pos = pos + 1
        end do
        if (.not. allocated(path)) call fail('Missing snapshot file. Try --help')
    end subroutine read_options
end program count_hot_points
