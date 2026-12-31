program checkpointing
    use iso_fortran_env, only: real64
    use working_precision, only: wp
    use command_line, only: simulation_parameters, checkpoint_options, read_options
    use snapshot_io, only: read_snapshot, write_snapshot
    use checkpoint_io, only: read_checkpoint, write_checkpoint
    use heat_equation, only: initialise_temperature, advance
    implicit none

    type(simulation_parameters) :: params
    type(checkpoint_options) :: checkpoint
    integer :: completed_steps, starting_step, status
    logical :: converged
    real(real64) :: tolerance, max_rate
    real(wp) :: rx, ry
    real(wp), allocatable :: phi_old(:, :), phi(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(params, output, tolerance=tolerance, checkpoint=checkpoint)
    if (allocated(checkpoint%restart)) then
        ! TODO: Use the binary reader for restarts.
        call read_snapshot(checkpoint%restart, phi_old, params%dt, completed_steps)
        params%nx = size(phi_old, 1)
        params%ny = size(phi_old, 2)
        if (completed_steps > params%steps) error stop '--steps is below the saved step count'
    else
        allocate(phi_old(params%nx, params%ny), stat=status, errmsg=detail)
        if (status /= 0) error stop 'Cannot allocate temperature: ' // trim(detail)
        call initialise_temperature(phi_old, real(params%dx(), wp), real(params%dy(), wp))
        completed_steps = 0
    end if

    ! Both paths now have a valid grid and time step.
    rx = real(params%rx(), wp)
    ry = real(params%ry(), wp)
    allocate(phi(params%nx, params%ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate work grid: ' // trim(detail)

    starting_step = completed_steps
    converged = .false.
    do while (completed_steps < params%steps)
        phi(:, :) = advance(phi_old, rx, ry)
        if (tolerance > 0.0_real64) then
            max_rate = real(maxval(abs(phi - phi_old)), real64) / params%dt
            converged = max_rate <= tolerance
        end if

        call move_alloc(phi_old, temporary)
        call move_alloc(phi, phi_old)
        call move_alloc(temporary, phi)
        completed_steps = completed_steps + 1

        if (checkpoint%interval > 0) then
            if (mod(completed_steps, checkpoint%interval) == 0) then
                ! TODO: Use the binary writer only for periodic checkpoints.
                call write_snapshot(checkpoint%filename, phi_old, params%dt, completed_steps)
            end if
        end if
        if (converged) exit
    end do

    if (allocated(output)) call write_snapshot(output, phi_old, params%dt, completed_steps)
    if (converged) then
        print '(a,i0,a)', 'steps = ', completed_steps, ', stop = tolerance'
    else
        print '(a,i0,a)', 'steps = ', completed_steps, ', stop = step limit'
    end if
    if (tolerance > 0.0_real64 .and. completed_steps > starting_step) &
        print '(a,g0)', 'max_rate = ', max_rate
    print '(a,g0,a,g0)', 'time = ', params%dt * completed_steps, &
                        ', maximum = ', maxval(phi_old)
end program checkpointing
