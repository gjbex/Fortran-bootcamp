module heat_equation
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: initialise_temperature, advance

contains

    pure subroutine initialise_temperature(field, dx, dy)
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

    pure function advance(field, weight_x, weight_y) result(updated)
        real(real64), intent(in) :: field(:, :), weight_x, weight_y
        real(real64) :: updated(size(field, 1), size(field, 2))
        integer :: nx, ny

        nx = size(field, 1)
        ny = size(field, 2)

        ! Define the boundary without clearing the interior before overwriting it.
        updated(:, 1) = 0.0_real64
        updated(:, ny) = 0.0_real64
        updated(1, :) = 0.0_real64
        updated(nx, :) = 0.0_real64

        ! Each section has the same shape as the interior of the grid.
        updated(2:nx-1, 2:ny-1) = field(2:nx-1, 2:ny-1) &
            + weight_x * (field(1:nx-2, 2:ny-1) - 2 * field(2:nx-1, 2:ny-1) &
                        + field(3:nx,   2:ny-1)) &
            + weight_y * (field(2:nx-1, 1:ny-2) - 2 * field(2:nx-1, 2:ny-1) &
                        + field(2:nx-1, 3:ny))
    end function advance

end module heat_equation
