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
    real(real64), allocatable :: temperature(:, :), next_temperature(:, :)
    real(real64), allocatable :: temporary(:, :)
    integer :: step

    steps = number_of_steps()
    allocate(temperature(nx, ny), next_temperature(nx, ny))
    call initialise_temperature(temperature, dx, dy)
    ! TODO: Let the function define the edges of its result on every call.
    next_temperature = 0.0_real64

    do step = 1, steps
        ! TODO: Replace the two spatial loops with one function assignment.
        do j = 2, ny - 1
            do i = 2, nx - 1
                next_temperature(i, j) = temperature(i, j) &
                    + rx * (temperature(i-1, j) - 2 * temperature(i, j) + temperature(i+1, j)) &
                    + ry * (temperature(i, j-1) - 2 * temperature(i, j) + temperature(i, j+1))
            end do
        end do

        ! Exchange the allocations only after every interior point is ready.
        call move_alloc(temperature, temporary)
        call move_alloc(next_temperature, temperature)
        call move_alloc(temporary, next_temperature)
    end do

    call write_snapshot('final.txt', temperature, dt, steps)

contains

    ! TODO: Define a pure function advance(field, weight_x, weight_y) result(updated).
    ! Take the shape from field. Return the complete grid after one update.

    ! Optional command-line argument for testing different numbers of updates.
    integer function number_of_steps() result(count)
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
    end function number_of_steps

    subroutine initialise_temperature(field, hx, hy)
        real(real64), intent(out) :: field(:, :)
        real(real64), intent(in) :: hx, hy

        real(real64), parameter :: pi = acos(-1.0_real64)
        integer :: column, row
        real(real64) :: x, y

        ! Define the edges as well as the interior on every call.
        field = 0.0_real64
        do row = 2, size(field, 2) - 1
            y = (row - 1) * hy
            do column = 2, size(field, 1) - 1
                x = (column - 1) * hx
                field(column, row) = sin(pi * y) * (sin(pi * x) + 0.25_real64 * sin(2 * pi * x))
            end do
        end do
    end subroutine initialise_temperature

end program time_stepping
