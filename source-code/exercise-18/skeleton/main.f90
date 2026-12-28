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
    integer :: completed, starting_step, status
    logical :: converged
    real(real64) :: tolerance, max_rate
    real(wp) :: rx, ry
    real(wp), allocatable :: temperature(:, :), next_temperature(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(params, output, tolerance=tolerance, checkpoint=checkpoint)
    if (allocated(checkpoint%restart)) then
        ! TODO: Use the binary reader for restarts.
        call read_snapshot(checkpoint%restart, temperature, params%dt, completed)
        params%nx = size(temperature, 1)
        params%ny = size(temperature, 2)
        if (completed > params%steps) error stop '--steps is below the saved step count'
    else
        allocate(temperature(params%nx, params%ny), stat=status, errmsg=detail)
        if (status /= 0) error stop 'Cannot allocate temperature: ' // trim(detail)
        call initialise_temperature(temperature, real(params%dx(), wp), real(params%dy(), wp))
        completed = 0
    end if

    ! Both paths now have a valid grid and time step.
    rx = real(params%rx(), wp)
    ry = real(params%ry(), wp)
    allocate(next_temperature(params%nx, params%ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate work grid: ' // trim(detail)

    starting_step = completed
    converged = .false.
    do while (completed < params%steps)
        next_temperature(:, :) = advance(temperature, rx, ry)
        if (tolerance > 0.0_real64) then
            max_rate = real(maxval(abs(next_temperature - temperature)), real64) / params%dt
            converged = max_rate <= tolerance
        end if

        call move_alloc(temperature, temporary)
        call move_alloc(next_temperature, temperature)
        call move_alloc(temporary, next_temperature)
        completed = completed + 1

        if (checkpoint%interval > 0) then
            if (mod(completed, checkpoint%interval) == 0) then
                ! TODO: Use the binary writer only for periodic checkpoints.
                call write_snapshot(checkpoint%filename, temperature, params%dt, completed)
            end if
        end if
        if (converged) exit
    end do

    if (allocated(output)) call write_snapshot(output, temperature, params%dt, completed)
    if (converged) then
        print '(a,i0,a)', 'steps = ', completed, ', stop = tolerance'
    else
        print '(a,i0,a)', 'steps = ', completed, ', stop = step limit'
    end if
    if (tolerance > 0.0_real64 .and. completed > starting_step) print '(a,g0)', 'max_rate = ', max_rate
    print '(a,g0,a,g0)', 'time = ', params%dt * completed, ', maximum = ', maxval(temperature)
end program checkpointing
