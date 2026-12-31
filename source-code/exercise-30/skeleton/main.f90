program scheduling
    use iso_fortran_env, only: real64, int64
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature, integrate
    use omp_lib, only: omp_get_wtime, omp_get_max_threads
    implicit none (type, external)

    type(simulation_parameters) :: params
    integer :: status, team, j, nx, ny
    integer, allocatable :: last(:), owner(:)
    real(real64) :: start, elapsed
    real(real64), allocatable :: phi_old(:, :), phi(:, :)
    character(:), allocatable :: output
    character(256) :: detail
    character(16) :: plate

    call read_options(params, output)
    nx = params%nx
    ny = params%ny
    call get_environment_variable('BOOTCAMP_PLATE', plate, status=status)
    if (status == 1) plate = 'square'
    if (plate /= 'square' .and. plate /= 'triangle') error stop 'BOOTCAMP_PLATE must be square or triangle'

    allocate(phi_old(nx, ny), phi(nx, ny), last(ny), owner(ny), stat=status, errmsg=detail)
    if (status /= 0) error stop 'Cannot allocate grids: ' // trim(detail)
    call initialise_temperature(phi_old, params%dx(), params%dy())
    phi = 0.0_real64
    last = nx - 1
    if (plate == 'triangle') then
        ! Only x < y is active. Integer arithmetic excludes points exactly on the diagonal.
        do j = 2, ny - 1
            last(j) = 1 + int((int(j-1, int64) * (nx-1) - 1) / (ny-1))
            phi_old(last(j)+1:nx, j) = 0.0_real64
        end do
    end if

    print '(a,a)', 'plate = ', trim(plate)
    print '(a,i0)', 'max_threads = ', omp_get_max_threads()
    start = omp_get_wtime()
    call integrate(phi_old, phi, params%rx(), params%ry(), params%steps, last, owner, team)
    elapsed = omp_get_wtime() - start
    print '(a,es24.16)', 'elapsed_seconds = ', elapsed
    print '(a,i0)', 'threads = ', team
    if (params%steps > 0) call report_work()
    if (mod(params%steps, 2) == 0) then
        call report(phi_old)
    else
        call report(phi)
    end if

contains

    subroutine report_work()
        integer :: thread
        integer(int64) :: points

        ! Inspect one sweep outside the timer. No competing writes to the terminal.
        if (ny <= 34) print '(a,*(1x,i0))', 'last_row_owners =', owner(2:ny-1)
        do thread = 0, team - 1
            points = sum(int(last(2:ny-1)-1, int64), mask=owner(2:ny-1) == thread)
            print '(a,i0,a,i0,a,i0)', 'thread ', thread, ' rows ', count(owner(2:ny-1) == thread), ' points ', points
        end do
    end subroutine report_work

    subroutine report(phi)
        real(real64), intent(in) :: phi(:, :)

        if (allocated(output)) call write_snapshot(output, phi, params%dt, params%steps)
        print '(a,g0,a,g0)', 'time = ', params%dt * params%steps, ', maximum = ', maxval(phi)
    end subroutine report
end program scheduling
