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
    real(real64), allocatable :: temperature(:, :), next_temperature(:, :)
    real(real64), allocatable :: temporary(:, :)

    steps = read_step_count()
    allocate(temperature(nx, ny), next_temperature(nx, ny))
    call initialise_temperature(temperature, dx, dy)

    do step = 1, steps
        next_temperature(:, :) = advance(temperature, rx, ry)

        ! Exchange the allocations only after every interior point is ready.
        call move_alloc(temperature, temporary)
        call move_alloc(next_temperature, temperature)
        call move_alloc(temporary, next_temperature)
    end do

    call write_snapshot('final.txt', temperature, dt, steps)

contains

    ! TODO: Move advance into heat_equation.f90. Keep read_step_count here.
    pure function advance(field, weight_x, weight_y) result(updated)
        real(real64), intent(in) :: field(:, :), weight_x, weight_y
        real(real64) :: updated(size(field, 1), size(field, 2))
        integer :: i, j, nx, ny

        nx = size(field, 1)
        ny = size(field, 2)

        ! Define the boundary without clearing the interior before overwriting it.
        updated(:, 1) = 0.0_real64
        updated(:, ny) = 0.0_real64
        updated(1, :) = 0.0_real64
        updated(nx, :) = 0.0_real64

        do j = 2, ny - 1
            do i = 2, nx - 1
                updated(i, j) = field(i, j) &
                    + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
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
    subroutine initialise_temperature(field, dx, dy)
        real(real64), intent(out) :: field(:, :)
        real(real64), intent(in) :: dx, dy

        real(real64), parameter :: pi = acos(-1.0_real64)
        integer :: i, j
        real(real64) :: x, y

        ! Define the edges as well as the interior on every call.
        field = 0.0_real64
        do j = 2, size(field, 2) - 1
            y = (j - 1) * dy
            do i = 2, size(field, 1) - 1
                x = (i - 1) * dx
                field(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_real64 * sin(2 * pi * x))
            end do
        end do
    end subroutine initialise_temperature

end program time_stepping
