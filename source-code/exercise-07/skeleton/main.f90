program time_stepping
    use iso_fortran_env, only: real64
    use arguments, only: next_option, integer_value, real_value, fail
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    integer :: nx, ny, step, steps, status
    real(real64) :: dx, dy, dt, rx, ry
    real(real64), allocatable :: temperature(:, :), next_temperature(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(nx, ny, dt, steps, output)
    ! TODO: Compute the spacings and weights from the validated inputs.
    dx = 1.0_real64 / 32
    dy = 1.0_real64 / 24
    rx = 0.1024_real64
    ry = 0.0576_real64

    allocate(temperature(nx, ny), next_temperature(nx, ny), stat=status, errmsg=detail)
    if (status /= 0) call fail('Cannot allocate grids: ' // trim(detail))
    call initialise_temperature(temperature, dx, dy)

    do step = 0, steps - 1
        next_temperature(:, :) = advance(temperature, rx, ry)

        ! Exchange the allocations only after every interior point is ready.
        call move_alloc(temperature, temporary)
        call move_alloc(next_temperature, temperature)
        call move_alloc(temporary, next_temperature)
    end do

    if (allocated(output)) call write_snapshot(output, temperature, dt, steps)
    print '(a,g0,a,g0)', 'time = ', dt * steps, ', maximum = ', maxval(temperature)

contains

    subroutine read_options(nx, ny, dt, steps, output)
        integer, intent(out) :: nx, ny, steps
        real(real64), intent(out) :: dt
        character(:), allocatable, intent(out) :: output
        character(:), allocatable :: option, value
        integer :: position
        ! TODO: Declare a real stability limit. Replace the three fixed values
        ! with invalid starting values so a missing option is detected.
        nx = 33
        ny = 25
        dt = 0.0001_real64
        steps = -1
        position = 1
        do while (position <= command_argument_count())
            call next_option(position, option, value)
            select case (option)
            case ('--steps')
                steps = integer_value(option, value)
            ! TODO: Add cases for --nx, --ny and --dt using integer_value and real_value.
            case ('-o', '--output')
                output = value
            case default
                call fail('Unknown option: ' // option)
            end select
        end do

        if (steps < 0) call fail('--steps is required and must be non-negative')
        ! TODO: Check both dimensions and dt, then enforce the stability limit.
    end subroutine read_options

end program time_stepping
