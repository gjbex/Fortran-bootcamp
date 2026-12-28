program one_step
    use iso_fortran_env, only: real64
    use snapshot_io, only: write_snapshot
    implicit none

    integer, parameter :: nx = 33, ny = 25
    real(real64), parameter :: dx = 1.0_real64 / (nx - 1)
    real(real64), parameter :: dy = 1.0_real64 / (ny - 1)
    real(real64), parameter :: dt = 0.0001_real64

    real(real64), parameter :: rx = dt / dx**2
    real(real64), parameter :: ry = dt / dy**2

    integer :: i, j
    real(real64) :: temperature(nx, ny), next_temperature(nx, ny)

    call initialise_temperature(temperature, dx, dy)

    next_temperature = 0.0_real64
    do j = 2, ny - 1
        do i = 2, nx - 1
            next_temperature(i, j) = temperature(i, j) &
                + rx * (temperature(i-1, j) - 2 * temperature(i, j) + temperature(i+1, j)) &
                + ry * (temperature(i, j-1) - 2 * temperature(i, j) + temperature(i, j+1))
        end do
    end do

    call write_snapshot('step-01.txt', next_temperature, dt, 1)

contains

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

end program one_step
