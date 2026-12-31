module heat_equation
    use working_precision, only: wp
    implicit none
    private
    public :: initialise_temperature, advance

contains

    pure subroutine initialise_temperature(phi, dx, dy)
        real(wp), intent(out) :: phi(:, :)
        real(wp), intent(in) :: dx, dy

        real(wp), parameter :: pi = acos(-1.0_wp)
        integer :: i, j
        real(wp) :: x, y

        ! Define the edges as well as the interior on every call.
        phi = 0.0_wp
        do j = 2, size(phi, 2) - 1
            y = (j - 1) * dy
            do i = 2, size(phi, 1) - 1
                x = (i - 1) * dx
                phi(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_wp * sin(2 * pi * x))
            end do
        end do
    end subroutine initialise_temperature

    pure function advance(phi_old, weight_x, weight_y) result(phi)
        real(wp), intent(in) :: phi_old(:, :), weight_x, weight_y
        real(wp) :: phi(size(phi_old, 1), size(phi_old, 2))
        integer :: i, j, nx, ny

        nx = size(phi_old, 1)
        ny = size(phi_old, 2)

        ! Define the boundary without clearing the interior before overwriting it.
        phi(:, 1) = 0.0_wp
        phi(:, ny) = 0.0_wp
        phi(1, :) = 0.0_wp
        phi(nx, :) = 0.0_wp

        do j = 2, ny - 1
            do i = 2, nx - 1
                phi(i, j) = phi_old(i, j) &
                    + weight_x * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
                    + weight_y * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
            end do
        end do
    end function advance

end module heat_equation
