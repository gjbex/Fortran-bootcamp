program time_stepping
    use iso_fortran_env, only: real64
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    type(simulation_parameters) :: params
    integer :: completed_steps, status
    logical :: converged
    real(real64) :: tolerance, max_rate
    real(real64) :: dx, dy, rx, ry
    real(real64), allocatable :: temperature(:, :), next_temperature(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(params, output, tolerance=tolerance)
    dx = params%dx()
    dy = params%dy()
    rx = params%rx()
    ry = params%ry()

    allocate(temperature(params%nx, params%ny), &
             next_temperature(params%nx, params%ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate grids: ' // trim(detail)
    call initialise_temperature(temperature, dx, dy)

    completed_steps = 0
    converged = .false.
    do while (completed_steps < params%steps)
        next_temperature(:, :) = advance(temperature, rx, ry)

        if (tolerance > 0.0_real64) then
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

    if (tolerance > 0.0_real64) then
        if (converged) then
            print '(a,i0,a)', 'steps = ', completed_steps, ', stop = tolerance'
        else
            print '(a,i0,a)', 'steps = ', completed_steps, ', stop = step limit'
        end if
        if (completed_steps > 0) print '(a,g0)', 'max_rate = ', max_rate
    end if

    if (allocated(output)) call write_snapshot(output, temperature, params%dt, completed_steps)
    print '(a,g0,a,g0)', 'time = ', params%dt * completed_steps, &
                        ', maximum = ', maxval(temperature)
end program time_stepping
