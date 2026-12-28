program heated_plate
    use iso_fortran_env, only: real64, int64
    use working_precision, only: wp
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    type(simulation_parameters) :: params
    real(wp), parameter :: heater_temperature = 1.5_wp
    real(wp), allocatable :: temperature(:, :), next_temperature(:, :), temporary(:, :)
    logical, allocatable :: heater_mask(:, :)
    real(wp) :: rx, ry, outside_max
    real(real64) :: tolerance, max_rate, x, y
    integer :: i, j, completed_steps, status
    logical :: converged
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(params, output, tolerance=tolerance)
    rx = real(params%rx(), wp)
    ry = real(params%ry(), wp)
    allocate(temperature(params%nx, params%ny), next_temperature(params%nx, params%ny), &
             heater_mask(params%nx, params%ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate grids: ' // trim(detail)
    call initialise_temperature(temperature, real(params%dx(), wp), real(params%dy(), wp))

    ! Build the mask once. Use the same coordinates in both precision builds.
    do j = 1, params%ny
        y = real(j - 1, real64) / (params%ny - 1)
        do i = 1, params%nx
            x = real(i - 1, real64) / (params%nx - 1)
            heater_mask(i, j) = x >= 0.375_real64 .and. x <= 0.625_real64 .and. &
                                y >= 0.25_real64 .and. y <= 0.75_real64
        end do
    end do
    if (.not. any(heater_mask)) error stop 'No grid point lies in the heater. Refine the grid.'
    temperature(:, :) = merge(heater_temperature, temperature, heater_mask)

    completed_steps = 0
    converged = .false.
    do while (completed_steps < params%steps)
        next_temperature(:, :) = advance(temperature, rx, ry)
        where (heater_mask) next_temperature = heater_temperature

        if (tolerance > 0.0_real64) then
            max_rate = real(maxval(abs(next_temperature - temperature)), real64) / params%dt
            converged = max_rate <= tolerance
        end if

        call move_alloc(temperature, temporary)
        call move_alloc(next_temperature, temperature)
        call move_alloc(temporary, next_temperature)
        completed_steps = completed_steps + 1
        if (converged) exit
    end do

    outside_max = maxval(temperature, mask=.not. heater_mask)
    print '(a,i0)', 'heater points = ', count(heater_mask, kind=int64)
    print '(a,g0)', 'maximum outside heater = ', outside_max
    if (converged) then
        print '(a,i0,a)', 'steps = ', completed_steps, ', stop = tolerance'
    else
        print '(a,i0,a)', 'steps = ', completed_steps, ', stop = step limit'
    end if
    if (completed_steps > 0 .and. tolerance > 0.0_real64) print '(a,g0)', 'max_rate = ', max_rate
    if (allocated(output)) call write_snapshot(output, temperature, params%dt, completed_steps)
end program heated_plate
