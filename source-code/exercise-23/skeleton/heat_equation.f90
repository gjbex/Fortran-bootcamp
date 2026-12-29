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

    subroutine integrate(field, updated, weight_x, weight_y, steps)
        real(real64), allocatable, intent(inout) :: field(:, :), updated(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer, intent(in) :: steps
        real(real64), allocatable :: temporary(:, :)
        integer :: step, i, j, nx, ny

        nx = size(field, 1)
        ny = size(field, 2)

        ! TODO: Start one parallel region. Share the buffers and parameters.
        ! Give every thread its own step counter and spatial indices.
        do step = 0, steps - 1
            ! TODO: Distribute the rows statically within the existing team.
            do j = 2, ny - 1
                do i = 2, nx - 1
                    updated(i, j) = field(i, j) &
                        + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                        + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
                end do
            end do
            ! TODO: Finish the worksharing loop. All rows must be ready before the swap.

            ! TODO: Let one thread finish the edges and exchange the allocations.
            updated(:, 1) = 0.0_real64
            updated(:, ny) = 0.0_real64
            updated(1, :) = 0.0_real64
            updated(nx, :) = 0.0_real64
            call move_alloc(field, temporary)
            call move_alloc(updated, field)
            call move_alloc(temporary, updated)
            ! TODO: Make the entire team wait for the swap to finish.
        end do
        ! TODO: End the parallel region.
    end subroutine integrate

end module heat_equation
