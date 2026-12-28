program time_stepping
    use iso_fortran_env, only: real64
    use arguments, only: next_option, integer_value, real_value, fail
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    ! TODO: Define simulation_parameters with default values for missing options.
    ! Replace nx, ny, dt and steps with one instance named params.
    integer :: nx, ny, step, steps, status
    real(real64) :: dx, dy, dt, rx, ry
    real(real64), allocatable :: temperature(:, :), next_temperature(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    ! TODO: Pass params and output. Use components throughout the main program.
    call read_options(nx, ny, dt, steps, output)
    dx = 1.0_real64 / (nx - 1)
    dy = 1.0_real64 / (ny - 1)
    rx = dt / dx**2
    ry = dt / dy**2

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

    ! TODO: Replace the four numerical arguments with one intent(out) argument.
    ! Use its components for parsing and validation. Remove the redundant initialisation.
    subroutine read_options(nx, ny, dt, steps, output)
        integer, intent(out) :: nx, ny, steps
        real(real64), intent(out) :: dt
        character(:), allocatable, intent(out) :: output
        character(:), allocatable :: option, value
        integer :: position
        real(real64) :: limit
        character(32) :: limit_text

        ! Start outside the valid ranges so that omitted options fail validation.
        nx = 0
        ny = 0
        dt = 0.0_real64
        steps = -1
        position = 1
        do while (position <= command_argument_count())
            call next_option(position, option, value)
            select case (option)
            case ('--steps')
                steps = integer_value(option, value)
            case ('--nx')
                nx = integer_value(option, value)
            case ('--ny')
                ny = integer_value(option, value)
            case ('--dt')
                dt = real_value(option, value)
            case ('-o', '--output')
                output = value
            case default
                call fail('Unknown option: ' // option)
            end select
        end do

        if (steps < 0) call fail('--steps is required and must be non-negative')
        if (nx < 3) call fail('--nx is required and must be at least 3')
        if (ny < 3) call fail('--ny is required and must be at least 3')
        if (dt <= 0.0_real64) call fail('--dt is required and must be positive')

        ! Convert before squaring to avoid overflow in integer arithmetic.
        limit = 0.5_real64 / (real(nx - 1, real64)**2 + real(ny - 1, real64)**2)
        if (dt > limit) then
            write(limit_text, '(g0)') limit
            call fail('Unstable --dt for this grid. Maximum is ' // trim(limit_text))
        end if
    end subroutine read_options

end program time_stepping
