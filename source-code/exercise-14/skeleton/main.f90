program time_stepping
    use iso_fortran_env, only: real64
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    type(simulation_parameters) :: params
    integer :: completed_steps, status
    logical :: converged
    real(real64) :: tolerance
    ! TODO: Declare max_rate with the same kind as tolerance.
    real(real64) :: dx, dy, rx, ry
    real(real64), allocatable :: phi_old(:, :), phi(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(params, output, tolerance=tolerance)
    dx = params%dx()
    dy = params%dy()
    rx = params%rx()
    ry = params%ry()

    allocate(phi_old(params%nx, params%ny), &
             phi(params%nx, params%ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate grids: ' // trim(detail)
    call initialise_temperature(phi_old, dx, dy)

    completed_steps = 0
    converged = .false.
    do while (completed_steps < params%steps)
        phi(:, :) = advance(phi_old, rx, ry)

        ! TODO: When the tolerance is positive, compute max_rate and set converged.

        ! Keep the newest field even on the last update.
        call move_alloc(phi_old, temporary)
        call move_alloc(phi, phi_old)
        call move_alloc(temporary, phi)
        completed_steps = completed_steps + 1
        ! TODO: Leave the loop if the stopping criterion is satisfied.
    end do

    if (tolerance > 0.0_real64) then
        if (converged) then
            print '(a,i0,a)', 'steps = ', completed_steps, ', stop = tolerance'
        else
            print '(a,i0,a)', 'steps = ', completed_steps, ', stop = step limit'
        end if
        ! TODO: Print max_rate only if at least one update was made.
    end if

    if (allocated(output)) call write_snapshot(output, phi_old, params%dt, completed_steps)
    print '(a,g0,a,g0)', 'time = ', params%dt * completed_steps, &
                        ', maximum = ', maxval(phi_old)
end program time_stepping
