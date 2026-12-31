program time_stepping
    use iso_fortran_env, only: real64, int64
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, advance
    implicit none

    type(simulation_parameters) :: params
    integer :: step, status
    integer(int64) :: start, finish, rate
    real(real64) :: dx, dy, rx, ry
    real(real64), allocatable :: phi_old(:, :), phi(:, :), temporary(:, :)
    character(:), allocatable :: output
    character(256) :: detail

    call read_options(params, output)
    dx = params%dx()
    dy = params%dy()
    rx = params%rx()
    ry = params%ry()

    allocate(phi_old(params%nx, params%ny), &
             phi(params%nx, params%ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate grids: ' // trim(detail)
    call initialise_temperature(phi_old, dx, dy)

    ! Touch both grids before timing to avoid charging first writes to the stencil.
    phi = 0.0_real64
    call system_clock(start, rate)
    if (rate <= 0) error stop 'No system clock available'
    do step = 0, params%steps - 1
        ! TODO: Call the subroutine with phi as its second argument.
        phi(:, :) = advance(phi_old, rx, ry)

        ! Exchange the allocations only after every interior point is ready.
        call move_alloc(phi_old, temporary)
        call move_alloc(phi, phi_old)
        call move_alloc(temporary, phi)
    end do

    call system_clock(finish)
    if (finish < start) error stop 'Invalid clock interval'
    print '(a,es24.16)', 'elapsed_seconds = ', real(finish - start, real64) / real(rate, real64)

    if (allocated(output)) call write_snapshot(output, phi_old, params%dt, params%steps)
    print '(a,g0,a,g0)', 'time = ', params%dt * params%steps, ', maximum = ', maxval(phi_old)
end program time_stepping
