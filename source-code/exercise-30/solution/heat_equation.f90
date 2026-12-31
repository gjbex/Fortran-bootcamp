module heat_equation
    use iso_fortran_env, only: real64
    use omp_lib, only: omp_get_thread_num, omp_get_num_threads
    implicit none (type, external)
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

    subroutine integrate(even, odd, rx, ry, steps, last, owner, team)
        real(real64), contiguous, intent(inout) :: even(:, :), odd(:, :)
        real(real64), intent(in) :: rx, ry
        integer, intent(in) :: steps, last(:)
        integer, intent(out) :: owner(:), team
        integer :: step, thread

        !$omp parallel default(none) private(step, thread) shared(even, odd, rx, ry, steps, last, owner, team)
        thread = omp_get_thread_num()
        !$omp single
        team = omp_get_num_threads()
        !$omp end single
        do step = 1, steps
            if (mod(step, 2) == 1) then
                call advance(even, odd, rx, ry, last, owner, thread, step == steps)
            else
                call advance(odd, even, rx, ry, last, owner, thread, step == steps)
            end if
        end do
        !$omp end parallel
    end subroutine integrate

    subroutine advance(field, updated, rx, ry, last, owner, thread, record)
        real(real64), contiguous, intent(in) :: field(:, :)
        real(real64), contiguous, intent(inout) :: updated(:, :)
        real(real64), intent(in) :: rx, ry
        integer, intent(in) :: last(:), thread
        integer, intent(inout) :: owner(:)
        logical, intent(in) :: record
        integer :: i, j

        !$omp do schedule(runtime)
        do j = 2, size(field, 2) - 1
            if (record) owner(j) = thread
            !$omp simd
            do i = 2, last(j)
                updated(i, j) = field(i, j) &
                    + rx * (field(i-1, j) - 2 * field(i, j) + field(i+1, j)) &
                    + ry * (field(i, j-1) - 2 * field(i, j) + field(i, j+1))
            end do
            !$omp end simd
        end do
        !$omp end do
    end subroutine advance

end module heat_equation
