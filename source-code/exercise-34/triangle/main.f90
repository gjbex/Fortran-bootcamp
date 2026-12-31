program triangular_plate
    use iso_fortran_env, only: real64, int64
    use omp_lib, only: omp_get_wtime, omp_get_num_threads
    use command_line, only: simulation_parameters, read_options
    use snapshot_io, only: write_snapshot
    use heat_equation, only: initialise_temperature
    implicit none (type, external)

    integer, parameter :: tile_x = 128, tile_y = 32
    type :: origin
        integer :: x, y
    end type origin
    type(origin), allocatable :: tiles(:)
    type(simulation_parameters) :: params
    character(:), allocatable :: output
    character(16) :: enumeration, policy
    real(real64), allocatable :: even(:, :), odd(:, :)
    integer, allocatable :: last(:)
    integer :: nx, ny, j, status, ntiles, team, completed
    real(real64) :: rx, ry, start, elapsed

    call read_options(params, output)
    call get_environment_variable('EX34_ENUMERATION', enumeration, status=status)
    if (status == 1) enumeration = 'dense'
    if (enumeration /= 'dense' .and. enumeration /= 'active') error stop 'Choose dense or active for EX34_ENUMERATION'
    call get_environment_variable('EX34_SCHEDULE', policy, status=status)
    if (status == 1) policy = 'static'
    select case (policy)
    case ('static', 'static,1', 'dynamic,1', 'tasks')
        continue
    case default
        error stop 'Choose static, static,1, dynamic,1 or tasks for EX34_SCHEDULE'
    end select

    nx = params%nx
    ny = params%ny
    rx = params%rx()
    ry = params%ry()
    allocate(even(nx, ny), odd(nx, ny), last(ny), stat=status)
    if (status /= 0) error stop 'Cannot allocate plate'
    call initialise_temperature(even, params%dx(), params%dy())
    odd = 0.0_real64
    ! Same integer test for the strict diagonal as Exercise 30.
    last = 1
    do j = 2, ny-1
        last(j) = 1 + int((int(j-1, int64) * (nx-1) - 1) / (ny-1))
        even(last(j)+1:nx, j) = 0.0_real64
    end do

    start = omp_get_wtime()
    call enumerate_tiles()
    !$omp parallel default(none) private(completed) shared(team, params, policy, even, odd, rx, ry)
    !$omp single
    team = omp_get_num_threads()
    !$omp end single
    completed = 0
    if (policy == 'tasks') then
        !$omp single
        call full_groups(completed)
        !$omp end single copyprivate(completed)
    else
        call full_groups(completed)
    end if

    do while (completed < params%steps)
        if (mod(completed, 2) == 0) then
            call advance_interior(even, odd, rx, ry)
        else
            call advance_interior(odd, even, rx, ry)
        end if
        completed = completed + 1
    end do
    !$omp end parallel
    elapsed = omp_get_wtime() - start
    print '(a,a,a,a)', 'enumeration = ', trim(enumeration), ', schedule = ', trim(policy)
    print '(a,i0,a,i0)', 'threads = ', team, ', tiles = ', ntiles
    print '(a,es24.16)', 'elapsed_seconds = ', elapsed
    if (mod(params%steps, 2) == 0) then
        call report(even)
    else
        call report(odd)
    end if

contains

    subroutine report(field)
        real(real64), intent(in) :: field(:, :)
        if (allocated(output)) call write_snapshot(output, field, params%dt, params%steps)
        print '(a,g0,a,g0)', 'time = ', params%dt * params%steps, ', maximum = ', maxval(field)
    end subroutine report

    subroutine enumerate_tiles()
        integer :: x, y, top, stat

        ! Reserve the same upper bound for both lists. Only the prefix is scheduled.
        allocate(tiles((1+(nx-3)/tile_x) * (1+(ny-3)/tile_y)), stat=stat)
        if (stat /= 0) error stop 'Cannot allocate tile list'
        ntiles = 0
        do y = 2, ny-1, tile_y
            top = min(y + tile_y - 1, ny-1)
            do x = 2, nx-1, tile_x
                if (enumeration == 'active' .and. x > last(top)) exit
                ntiles = ntiles + 1
                tiles(ntiles) = origin(x, y)
            end do
        end do
    end subroutine enumerate_tiles

    subroutine full_groups(done)
        integer, intent(inout) :: done

        do while (params%steps - done >= 3)
            if (mod(done, 2) == 0) then
                call advance_three(even, odd)
            else
                call advance_three(odd, even)
            end if
            done = done + 3
        end do
    end subroutine full_groups

    subroutine advance_three(field, updated)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        integer :: t, x, y

        select case (policy)
        case ('static')
            !$omp do schedule(static)
            do t = 1, ntiles
                call advance_tile(field, updated, rx, ry, tiles(t)%x, tiles(t)%y)
            end do
            !$omp end do
        case ('static,1')
            !$omp do schedule(static,1)
            do t = 1, ntiles
                call advance_tile(field, updated, rx, ry, tiles(t)%x, tiles(t)%y)
            end do
            !$omp end do
        case ('dynamic,1')
            !$omp do schedule(dynamic,1)
            do t = 1, ntiles
                call advance_tile(field, updated, rx, ry, tiles(t)%x, tiles(t)%y)
            end do
            !$omp end do
        case ('tasks')
            do t = 1, ntiles
                x = tiles(t)%x
                y = tiles(t)%y
                !$omp task default(none) firstprivate(x, y, rx, ry) shared(field, updated)
                call advance_tile(field, updated, rx, ry, x, y)
                !$omp end task
            end do
            !$omp taskwait
        end select
    end subroutine advance_three

    subroutine advance_tile(field, updated, rx, ry, x, y)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: rx, ry
        integer, intent(in) :: x, y
        ! Private scratch arrays use global indices. Only the origin varies.
        real(real64) :: first(x-2:x+tile_x+1, y-2:y+tile_y+1)
        real(real64) :: second(x-1:x+tile_x, y-1:y+tile_y)
        integer :: i, j, last_x, last_y

        last_x = min(x + tile_x - 1, nx - 1)
        last_y = min(y + tile_y - 1, ny - 1)

        ! Active columns increase with j. Dense enumeration can send empty tiles here.
        if (x > last(last_y)) return

        ! Supply cold halo values where either scratch sweep meets a boundary.
        if (x <= 3 .or. y <= 3 .or. last_x >= nx-2 .or. last_y >= ny-2 .or. &
            last_x+2 > last(max(2, y-2))) then
            first = 0.0_real64
            second = 0.0_real64
        end if

        ! Step 1: include two layers around the output tile.
        do j = max(2, y-2), min(ny-1, last_y+2)
            !$omp simd
            do i = max(2, x-2), min(last(j), last_x+2)
                first(i, j) = field(i, j) &
                    + rx * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + ry * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
            !$omp end simd
        end do

        ! Step 2: one layer remains.
        do j = max(2, y-1), min(ny-1, last_y+1)
            !$omp simd
            do i = max(2, x-1), min(last(j), last_x+1)
                second(i, j) = first(i, j) &
                    + rx * (first(i-1, j) - 2 * first(i, j) + first(i+1, j)) &
                    + ry * (first(i, j-1) - 2 * first(i, j) + first(i, j+1))
            end do
            !$omp end simd
        end do

        ! Step 3: write just the owned interior points.
        do j = y, last_y
            !$omp simd
            do i = x, min(last(j), last_x)
                updated(i, j) = second(i, j) &
                    + rx * (second(i-1, j) - 2 * second(i, j) + second(i+1, j)) &
                    + ry * (second(i, j-1) - 2 * second(i, j) + second(i, j+1))
            end do
            !$omp end simd
        end do
    end subroutine advance_tile

    subroutine advance_interior(field, updated, weight_x, weight_y)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer :: i, j

        ! Both grids already have cold edges. Only write the interior.
        !$omp do schedule(static)
        do j = 2, size(field, 2) - 1
            !$omp simd
            do i = 2, last(j)
                updated(i, j) = field(i, j) &
                    + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
            !$omp end simd
        end do
        !$omp end do
    end subroutine advance_interior

end program triangular_plate
