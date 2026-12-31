module change_scan
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: largest_change

contains

    function largest_change(phi_old, phi) result(change)
        real(real64), contiguous, intent(in) :: phi_old(:, :), phi(:, :)
        real(real64) :: change
        integer :: i, j

        change = 0.0_real64
        ! TODO: Replace the two loops with one two-index do concurrent.
        ! Use a Fortran 2023 locality specification to combine the maxima.
        do j = 2, size(phi_old, 2) - 1
            do i = 2, size(phi_old, 1) - 1
                change = max(change, abs(phi_old(i, j) - phi(i, j)))
            end do
        end do
    end function largest_change
end module change_scan
