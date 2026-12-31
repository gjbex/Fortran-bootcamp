module heat_equation
    use iso_fortran_env, only: real64
    use change_scan, only: largest_change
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

    subroutine integrate(even, odd, weight_x, weight_y, steps, dt, tolerance, completed_steps, max_rate)
        real(real64), contiguous, intent(inout) :: even(:, :), odd(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer, intent(in) :: steps
        real(real64), intent(in) :: dt, tolerance
        integer, intent(out) :: completed_steps
        real(real64), intent(out) :: max_rate
        integer :: completed

        completed_steps = steps
        max_rate = 0.0_real64
        ! Both variants call one stencil and one scan from a serial time loop.
        do completed = 0, steps - 1
            if (mod(completed, 2) == 0) then
                call advance_interior(even, odd, weight_x, weight_y)
            else
                call advance_interior(odd, even, weight_x, weight_y)
            end if

            if (tolerance > 0.0_real64) then
                max_rate = largest_change(even, odd) / dt
                completed_steps = completed + 1
                if (max_rate <= tolerance) exit
            end if
        end do
    end subroutine integrate

    subroutine advance_interior(field, updated, weight_x, weight_y)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: weight_x, weight_y
        integer :: i, j

        ! Both grids already have cold edges. Only write the interior.
        !$omp parallel do default(none) shared(field, updated, weight_x, weight_y) private(i) schedule(static)
        do j = 2, size(field, 2) - 1
            do i = 2, size(field, 1) - 1
                updated(i, j) = field(i, j) &
                    + weight_x * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + weight_y * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
        end do
        !$omp end parallel do
    end subroutine advance_interior

end module heat_equation
