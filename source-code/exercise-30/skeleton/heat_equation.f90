module heat_equation
    use iso_fortran_env, only: real64
    ! TODO 1: Import the thread ID and team size routines from omp_lib.
    implicit none (type, external)
    private
    public :: initialise_temperature, integrate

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

    subroutine integrate(phi_old, phi, rx, ry, steps, last, owner, team)
        real(real64), contiguous, intent(inout) :: phi_old(:, :), phi(:, :)
        real(real64), intent(in) :: rx, ry
        integer, intent(in) :: steps, last(:)
        integer, intent(out) :: owner(:), team
        integer :: step, thread

        !$omp parallel default(none) private(step, thread) shared(phi_old, phi, rx, ry, steps, last, owner, team)
        thread = 0  ! TODO 2: Obtain the calling thread ID.
        !$omp single
        team = 1  ! TODO 3: Query the actual size of this team.
        !$omp end single
        do step = 1, steps
            if (mod(step, 2) == 1) then
                call advance(phi_old, phi, rx, ry, last, owner, thread, step == steps)
            else
                call advance(phi, phi_old, rx, ry, last, owner, thread, step == steps)
            end if
        end do
        !$omp end parallel
    end subroutine integrate

    subroutine advance(phi_old, phi, rx, ry, last, owner, thread, record)
        real(real64), contiguous, intent(in) :: phi_old(:, :)
        real(real64), contiguous, intent(inout) :: phi(:, :)
        real(real64), intent(in) :: rx, ry
        integer, intent(in) :: last(:), thread
        integer, intent(inout) :: owner(:)
        logical, intent(in) :: record
        integer :: i, j

        ! TODO 4: Let OMP_SCHEDULE select the policy and chunk size.
        !$omp do schedule(static)
        do j = 2, size(phi_old, 2) - 1
            if (record) owner(j) = thread
            !$omp simd
            do i = 2, last(j)
                phi(i, j) = phi_old(i, j) &
                    + rx * (phi_old(i-1, j) - 2 * phi_old(i, j) + phi_old(i+1, j)) &
                    + ry * (phi_old(i, j-1) - 2 * phi_old(i, j) + phi_old(i, j+1))
            end do
            !$omp end simd
        end do
        !$omp end do
    end subroutine advance

end module heat_equation
