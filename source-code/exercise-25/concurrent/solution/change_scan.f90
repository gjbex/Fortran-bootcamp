module change_scan
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: largest_change

contains

    function largest_change(even, odd) result(change)
        real(real64), contiguous, intent(in) :: even(:, :), odd(:, :)
        real(real64) :: change
        integer :: i, j

        change = 0.0_real64
        do concurrent (j = 2:size(even, 2)-1, i = 2:size(even, 1)-1) reduce(max:change)
            change = max(change, abs(even(i, j) - odd(i, j)))
        end do
    end function largest_change
end module change_scan
