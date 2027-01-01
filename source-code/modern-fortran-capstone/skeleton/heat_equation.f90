module heat_equation
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: initialise_temperature, advance

contains

    pure subroutine initialise_temperature(phi, dx, dy)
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

    pure subroutine advance(phi_old, phi, weight_x, weight_y)
        real(real64), intent(in) :: phi_old(:, :), weight_x, weight_y
        real(real64), intent(out) :: phi(size(phi_old, 1), size(phi_old, 2))
        ! CMake supplies the positive integer parameters tile_x and tile_y.
        include 'tile_shape.inc'
        integer :: i, j, nx, ny

        nx = size(phi_old, 1)
        ny = size(phi_old, 2)

        ! Define the boundary without clearing the interior before overwriting it.
        phi(:, 1) = 0.0_real64
        phi(:, ny) = 0.0_real64
        phi(1, :) = 0.0_real64
        phi(nx, :) = 0.0_real64

        ! TODO: Declare two tile origins and two upper bounds.
        ! TODO: Step through tile origins starting at (2, 2). Clip the last
        ! tile in each direction so the four physical edges stay cold.
        ! TODO: Restrict the loops below to the current tile. Keep i innermost.
        ! Read neighbours across tile boundaries from the full phi_old array.
        do j = 2, ny - 1
            do i = 2, nx - 1
                phi(i, j) = phi_old(i, j) &
                    + weight_x * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
                    + weight_y * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
            end do
        end do
    end subroutine advance

end module heat_equation
