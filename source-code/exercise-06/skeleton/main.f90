program time_stepping
    use iso_fortran_env, only: real64
    use snapshot_io, only: write_snapshot
    ! TODO: Import only the two numerical procedures from heat_equation.
    implicit none

    integer, parameter :: nx = 33, ny = 25
    real(real64), parameter :: dx = 1.0_real64 / (nx - 1)
    real(real64), parameter :: dy = 1.0_real64 / (ny - 1)
    real(real64), parameter :: dt = 0.0001_real64

    real(real64), parameter :: rx = dt / dx**2
    real(real64), parameter :: ry = dt / dy**2

    integer :: step, steps
    real(real64), allocatable :: phi_old(:, :), phi(:, :)
    real(real64), allocatable :: temporary(:, :)

    steps = read_step_count()
    allocate(phi_old(nx, ny), phi(nx, ny))
    call initialise_temperature(phi_old, dx, dy)

    do step = 1, steps
        phi(:, :) = advance(phi_old, rx, ry)

        ! Exchange the allocations only after every interior point is ready.
        call move_alloc(phi_old, temporary)
        call move_alloc(phi, phi_old)
        call move_alloc(temporary, phi)
    end do

    call write_snapshot('final.txt', phi_old, dt, steps)

contains

    ! TODO: Move advance into heat_equation.f90. Keep read_step_count here.
    pure function advance(phi_old, weight_x, weight_y) result(phi)
        real(real64), intent(in) :: phi_old(:, :), weight_x, weight_y
        real(real64) :: phi(size(phi_old, 1), size(phi_old, 2))
        integer :: i, j, nx, ny

        nx = size(phi_old, 1)
        ny = size(phi_old, 2)

        ! Define the boundary without clearing the interior before overwriting it.
        phi(:, 1) = 0.0_real64
        phi(:, ny) = 0.0_real64
        phi(1, :) = 0.0_real64
        phi(nx, :) = 0.0_real64

        do j = 2, ny - 1
            do i = 2, nx - 1
                phi(i, j) = phi_old(i, j) &
                    + weight_x * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
                    + weight_y * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
            end do
        end do
    end function advance

    ! Optional command-line argument for testing different numbers of updates.
    integer function read_step_count() result(count)
        character(32) :: argument
        integer :: status

        count = 100
        if (command_argument_count() == 0) return
        if (command_argument_count() /= 1) error stop 'Expected one non-negative step count'
        call get_command_argument(1, argument, status=status)
        if (status /= 0 .or. len_trim(argument) == 0) error stop 'Invalid step count'
        if (verify(trim(argument), '0123456789') /= 0) error stop 'Expected a non-negative integer'
        read(argument, *, iostat=status) count
        if (status /= 0) error stop 'Step count out of range'
    end function read_step_count

    ! TODO: Move initialise_temperature into the module and make it pure.
    subroutine initialise_temperature(phi, dx, dy)
        real(real64), intent(out) :: phi(:, :)
        real(real64), intent(in) :: dx, dy

        real(real64), parameter :: pi = acos(-1.0_real64)
        integer :: i, j
        real(real64) :: x, y

        ! Define the edges as well as the interior on every call.
        phi = 0.0_real64
        do j = 2, size(phi, 2) - 1
            y = (j - 1) * dy
            do i = 2, size(phi, 1) - 1
                x = (i - 1) * dx
                phi(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_real64 * sin(2 * pi * x))
            end do
        end do
    end subroutine initialise_temperature

end program time_stepping
