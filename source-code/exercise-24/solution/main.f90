program time_stepping
    use iso_fortran_env, only: real64, int64
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, integrate
    implicit none

    type(simulation_parameters) :: params
    integer :: status
    integer(int64) :: start, finish, rate
    real(real64) :: dx, dy, rx, ry
    real(real64), allocatable :: phi_old(:, :), phi(:, :)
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
    call integrate(phi_old, phi, rx, ry, params%steps)

    call system_clock(finish)
    if (finish < start) error stop 'Invalid clock interval'
    print '(a,es24.16)', 'elapsed_seconds = ', real(finish - start, real64) / real(rate, real64)

    if (mod(params%steps, 2) == 0) then
        call report(phi_old)
    else
        call report(phi)
    end if

contains

    subroutine report(phi)
        real(real64), intent(in) :: phi(:, :)

        if (allocated(output)) call write_snapshot(output, phi, params%dt, params%steps)
        print '(a,g0,a,g0)', 'time = ', params%dt * params%steps, ', maximum = ', maxval(phi)
    end subroutine report
end program time_stepping
