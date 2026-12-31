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
        do concurrent (j = 2:size(phi_old, 2)-1, i = 2:size(phi_old, 1)-1) reduce(max:change)
            change = max(change, abs(phi_old(i, j) - phi(i, j)))
        end do
    end function largest_change
end module change_scan
