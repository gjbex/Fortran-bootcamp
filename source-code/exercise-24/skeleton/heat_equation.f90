module heat_equation
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: initialise_temperature, integrate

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

    subroutine integrate(even, odd, weight_x, weight_y, steps)
        real(real64), contiguous, intent(inout) :: even(:, :), odd(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer, intent(in) :: steps
        integer :: completed

        ! TODO: Add one parallel region with a private time counter.
        do completed = 0, steps - 1
            ! TODO: Select input and output by the parity of the completed count.
            ! Every thread must call the same procedure with the same argument order.
            call advance_interior(even, odd, weight_x, weight_y)
        end do
        ! TODO: End the parallel region.
    end subroutine integrate

    subroutine advance_interior(field, updated, weight_x, weight_y)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer :: i, j

        ! TODO: Share the rows statically within the existing team.
        do j = 2, size(field, 2) - 1
            do i = 2, size(field, 1) - 1
                updated(i, j) = field(i, j) &
                    + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
        end do
        ! TODO: Finish the worksharing loop and retain its implicit barrier.
    end subroutine advance_interior

end module heat_equation
