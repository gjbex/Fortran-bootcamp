module heat_equation
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: initialise_temperature, advance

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

    pure function advance(field, weight_x, weight_y) result(updated)
        real(real64), intent(in) :: field(:, :), weight_x, weight_y
        real(real64) :: updated(size(field, 1), size(field, 2))
        integer :: i, j, columns, rows

        columns = size(field, 1)
        rows = size(field, 2)

        ! Define the boundary without clearing the interior before overwriting it.
        updated(:, 1) = 0.0_real64
        updated(:, rows) = 0.0_real64
        updated(1, :) = 0.0_real64
        updated(columns, :) = 0.0_real64

        ! TODO: Replace the two loops below with one array assignment.
        ! Shift each neighbour section along one axis and keep the edges fixed.
        ! Remove the unused loop counters from the declarations in advance.
        do j = 2, rows - 1
            do i = 2, columns - 1
                updated(i, j) = field(i, j) &
                    + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
        end do
    end function advance

end module heat_equation
