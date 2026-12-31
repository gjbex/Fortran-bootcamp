program time_stepping
    use iso_fortran_env, only: real64
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    type(simulation_parameters) :: params
    integer :: step, status
    real(real64) :: dx, dy, rx, ry
    real(real64), allocatable :: phi_old(:, :), phi(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(params, output)
    ! TODO: Replace the four expressions with calls to the type-bound functions.
    dx = 1.0_real64 / (params%nx - 1)
    dy = 1.0_real64 / (params%ny - 1)
    rx = params%dt / dx**2
    ry = params%dt / dy**2

    allocate(phi_old(params%nx, params%ny), &
             phi(params%nx, params%ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate grids: ' // trim(detail)
    call initialise_temperature(phi_old, dx, dy)

    do step = 0, params%steps - 1
        phi(:, :) = advance(phi_old, rx, ry)

        ! Exchange the allocations only after every interior point is ready.
        call move_alloc(phi_old, temporary)
        call move_alloc(phi, phi_old)
        call move_alloc(temporary, phi)
    end do

    if (allocated(output)) call write_snapshot(output, phi_old, params%dt, params%steps)
    print '(a,g0,a,g0)', 'time = ', params%dt * params%steps, ', maximum = ', maxval(phi_old)
end program time_stepping
