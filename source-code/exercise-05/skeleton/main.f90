program time_stepping
    use iso_fortran_env, only: real64
    use snapshot_io, only: write_snapshot
    implicit none

    integer, parameter :: nx = 33, ny = 25
    real(real64), parameter :: dx = 1.0_real64 / (nx - 1)
    real(real64), parameter :: dy = 1.0_real64 / (ny - 1)
    real(real64), parameter :: dt = 0.0001_real64

    real(real64), parameter :: rx = dt / dx**2
    real(real64), parameter :: ry = dt / dy**2

    ! TODO: Make the spatial loop counters local to the function.
    integer :: i, j, steps
    real(real64), allocatable :: phi_old(:, :), phi(:, :)
    real(real64), allocatable :: temporary(:, :)
    integer :: step

    steps = read_step_count()
    allocate(phi_old(nx, ny), phi(nx, ny))
    call initialise_temperature(phi_old, dx, dy)
    ! TODO: Let the function define the edges of its result on every call.
    phi = 0.0_real64

    do step = 1, steps
        ! TODO: Replace the two spatial loops with one function assignment.
        do j = 2, ny - 1
            do i = 2, nx - 1
                phi(i, j) = phi_old(i, j) &
                    + rx * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
                    + ry * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
            end do
        end do

        ! Exchange the allocations only after every interior point is ready.
        call move_alloc(phi_old, temporary)
        call move_alloc(phi, phi_old)
        call move_alloc(temporary, phi)
    end do

    call write_snapshot('final.txt', phi_old, dt, steps)

contains

    ! TODO: Define a pure function advance(phi_old, weight_x, weight_y) result(phi).
    ! Take the shape from phi_old. Return the complete grid after one update.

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
