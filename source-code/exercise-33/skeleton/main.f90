program material_fields
    use iso_fortran_env, only: real64
    use ieee_arithmetic, only: ieee_is_finite
    use omp_lib, only: omp_get_num_threads, omp_get_wtime
    use arguments, only: argument, integer_value, fail
    use snapshot_io, only: read_snapshot, write_snapshot
    implicit none (type, external)

    character(:), allocatable :: path, prefix, message
    real(real64), allocatable :: temperature(:, :), conductivity(:, :), capacity(:, :), diffusivity(:, :)
    real(real64) :: dt
    integer :: steps, repeats, passes, trial, status

    call read_options()
    call read_snapshot(path, temperature, dt, steps, message)
    if (allocated(message)) call fail(message)
    if (any(temperature < 0.0_real64)) call fail('This material model requires nonnegative temperatures')
    allocate(conductivity, capacity, diffusivity, mold=temperature, stat=status)
    if (status /= 0) call fail('Cannot allocate material fields')

    do trial = 1, repeats
        if (mod(trial, 2) == 1) then
            call measure(.false.)
            call measure(.true.)
        else
            call measure(.true.)
            call measure(.false.)
        end if
    end do

contains

    subroutine independent_loops()
        integer :: i, j

        ! TODO 1: Suppress both implicit waits at the ends of the producer loops.

        !$omp do schedule(static)
        do j = 1, size(temperature, 2)
            do i = 1, size(temperature, 1)
                conductivity(i, j) = 1.0_real64 + 0.2_real64 * temperature(i, j)
            end do
        end do
        !$omp end do

        !$omp do schedule(static)
        do j = 1, size(temperature, 2)
            do i = 1, size(temperature, 1)
                capacity(i, j) = 1.0_real64 + 0.1_real64 * temperature(i, j)
            end do
        end do
        !$omp end do

        ! TODO 2: Synchronise the whole team here before row ownership changes.
    end subroutine independent_loops

    subroutine baseline_loops()
        integer :: i, j

        !$omp do schedule(static)
        do j = 1, size(temperature, 2)
            do i = 1, size(temperature, 1)
                conductivity(i, j) = 1.0_real64 + 0.2_real64 * temperature(i, j)
            end do
        end do
        !$omp end do

        !$omp do schedule(static)
        do j = 1, size(temperature, 2)
            do i = 1, size(temperature, 1)
                capacity(i, j) = 1.0_real64 + 0.1_real64 * temperature(i, j)
            end do
        end do
        !$omp end do
    end subroutine baseline_loops

    subroutine measure(use_nowait)
        logical, intent(in) :: use_nowait
        integer :: team, pass, i, j
        real(real64) :: start, seconds
        character(:), allocatable :: label

        label = trim(merge('nowait  ', 'baseline', use_nowait))
        ! Touch the output pages and clear results left by the preceding method.
        conductivity = 0.0_real64
        capacity = 0.0_real64
        diffusivity = 0.0_real64
        start = omp_get_wtime()
        !$omp parallel default(none) private(pass, i, j) &
        !$omp& shared(use_nowait, passes, team, temperature, conductivity, capacity, diffusivity)
        !$omp single
        team = omp_get_num_threads()
        !$omp end single
        do pass = 1, passes
            if (use_nowait) then
                call independent_loops()
            else
                call baseline_loops()
            end if

            ! Cyclic assignment deliberately changes row ownership.
            !$omp do schedule(static, 1)
            do j = 1, size(temperature, 2)
                do i = 1, size(temperature, 1)
                    diffusivity(i, j) = conductivity(i, j) / capacity(i, j)
                end do
            end do
            ! Finish reading both arrays before the next pass overwrites them.
            !$omp end do
        end do
        !$omp end parallel
        seconds = omp_get_wtime() - start

        call check_fields()
        print '(a,a,i0,a,es24.16)', label, ' threads = ', team, ', seconds = ', seconds
        if (use_nowait .and. trial == repeats .and. allocated(prefix)) then
            call write_snapshot(prefix // '-conductivity.txt', conductivity, dt, steps)
            call write_snapshot(prefix // '-capacity.txt', capacity, dt, steps)
            call write_snapshot(prefix // '-diffusivity.txt', diffusivity, dt, steps)
        end if
    end subroutine measure

    subroutine check_fields()
        integer :: i, j
        real(real64) :: k, c, a

        do j = 1, size(temperature, 2)
            do i = 1, size(temperature, 1)
                k = 1.0_real64 + 0.2_real64 * temperature(i, j)
                c = 1.0_real64 + 0.1_real64 * temperature(i, j)
                a = k / c
                if (.not. ieee_is_finite(diffusivity(i, j)) .or. &
                    abs(conductivity(i, j) - k) > 1e-12_real64 * k .or. &
                    abs(capacity(i, j) - c) > 1e-12_real64 * c .or. &
                    abs(diffusivity(i, j) - a) > 1e-12_real64 * a) call fail('Incorrect material fields')
            end do
        end do
    end subroutine check_fields

    subroutine read_options()
        character(:), allocatable :: token, value
        integer :: pos

        repeats = 1
        passes = 1
        pos = 1
        do while (pos <= command_argument_count())
            token = argument(pos)
            select case (token)
            case ('-h', '--help')
                print '(a)', 'Usage: ' // argument(0) // ' FILE [--output PREFIX] [--passes N] [--repeats N]'
                print '(a)', 'Each repeat times both versions for N passes through the same temperature field.'
                print '(a)', 'Save the three relative fields with names starting with PREFIX.'
                stop, quiet=.true.
            case ('--passes', '--repeats', '-o', '--output')
                pos = pos + 1
                if (pos > command_argument_count()) call fail('Missing value for ' // token)
                value = argument(pos)
                select case (token)
                case ('--passes')
                    passes = integer_value(token, value)
                    if (passes < 1) call fail('--passes must be positive')
                case ('--repeats')
                    repeats = integer_value(token, value)
                    if (repeats < 1) call fail('--repeats must be positive')
                case default
                    if (len_trim(value) == 0) call fail('Empty output prefix')
                    prefix = value
                end select
            case default
                if (index(token, '-') == 1) call fail('Unknown option: ' // token)
                if (allocated(path)) call fail('Expected one snapshot file')
                path = token
            end select
            pos = pos + 1
        end do
        if (.not. allocated(path)) call fail('Missing snapshot file. Try --help')
        if (allocated(prefix)) then
            if (path == prefix // '-conductivity.txt' .or. path == prefix // '-capacity.txt' .or. &
                path == prefix // '-diffusivity.txt') call fail('Output would overwrite input')
        end if
    end subroutine read_options
end program material_fields
