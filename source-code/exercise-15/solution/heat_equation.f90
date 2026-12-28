module heat_equation
    use working_precision, only: wp
    implicit none
    private
    public :: initialise_temperature, advance

contains

    pure subroutine initialise_temperature(field, dx, dy)
        real(wp), intent(out) :: field(:, :)
        real(wp), intent(in) :: dx, dy

        real(wp), parameter :: pi = acos(-1.0_wp)
        integer :: i, j
        real(wp) :: x, y

        ! Define the edges as well as the interior on every call.
        field = 0.0_wp
        do j = 2, size(field, 2) - 1
            y = (j - 1) * dy
            do i = 2, size(field, 1) - 1
                x = (i - 1) * dx
                field(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_wp * sin(2 * pi * x))
            end do
        end do
    end subroutine initialise_temperature

    pure function advance(field, weight_x, weight_y) result(updated)
        real(wp), intent(in) :: field(:, :), weight_x, weight_y
        real(wp) :: updated(size(field, 1), size(field, 2))
        integer :: i, j, nx, ny

        nx = size(field, 1)
        ny = size(field, 2)

        ! Define the boundary without clearing the interior before overwriting it.
        updated(:, 1) = 0.0_wp
        updated(:, ny) = 0.0_wp
        updated(1, :) = 0.0_wp
        updated(nx, :) = 0.0_wp

        do j = 2, ny - 1
            do i = 2, nx - 1
                updated(i, j) = field(i, j) &
                    + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
        end do
    end function advance

end module heat_equation
