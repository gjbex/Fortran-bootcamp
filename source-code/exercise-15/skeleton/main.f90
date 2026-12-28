program time_stepping
    use iso_fortran_env, only: real64, int64
    ! TODO: Import wp from working_precision.
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    type(simulation_parameters) :: params
    integer :: completed_steps, status
    integer(int64) :: start, finish, rate
    logical :: converged
    real(real64) :: tolerance, max_rate
    ! TODO: Use wp for grid spacings, weights and all three grid variables.
    real(real64) :: dx, dy, rx, ry
    real(real64), allocatable :: temperature(:, :), next_temperature(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(params, output, tolerance=tolerance)
    ! TODO: Convert the four parameter function results to wp.
    dx = params%dx()
    dy = params%dy()
    rx = params%rx()
    ry = params%ry()

    allocate(temperature(params%nx, params%ny), &
             next_temperature(params%nx, params%ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate grids: ' // trim(detail)
    call initialise_temperature(temperature, dx, dy)

    print '(a,i0,a,i0)', 'field_bits = ', storage_size(temperature), ', digits = ', precision(temperature)
    print '(a,g0)', 'epsilon = ', epsilon(temperature)
    ! Touch both grids before timing.
    ! TODO: Use a working-precision literal here.
    next_temperature = 0.0_real64
    completed_steps = 0
    converged = .false.
    call system_clock(start, rate)
    if (rate <= 0) error stop 'No system clock available'
    do while (completed_steps < params%steps)
        next_temperature(:, :) = advance(temperature, rx, ry)

        if (tolerance > 0.0_real64) then
            ! TODO: Widen the scalar reduction to real64 before dividing.
            max_rate = maxval(abs(next_temperature - temperature)) / params%dt
            converged = max_rate <= tolerance
        end if

        ! Keep the newest field even on the last update.
        call move_alloc(temperature, temporary)
        call move_alloc(next_temperature, temperature)
        call move_alloc(temporary, next_temperature)
        completed_steps = completed_steps + 1
        if (converged) exit
    end do
    call system_clock(finish)
    if (finish < start) error stop 'Invalid clock interval'
    print '(a,es24.16)', 'elapsed_seconds = ', real(finish - start, real64) / real(rate, real64)

    if (tolerance > 0.0_real64) then
        if (converged) then
            print '(a,i0,a)', 'steps = ', completed_steps, ', stop = tolerance'
        else
            print '(a,i0,a)', 'steps = ', completed_steps, ', stop = step limit'
        end if
        if (completed_steps > 0) print '(a,g0)', 'max_rate = ', max_rate
    end if

    ! TODO: Convert the final field to real64 for the supplied writer.
    if (allocated(output)) call write_snapshot(output, temperature, params%dt, completed_steps)
    print '(a,g0,a,g0)', 'time = ', params%dt * completed_steps, &
                        ', maximum = ', maxval(temperature)
end program time_stepping
