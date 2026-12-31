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
        !$omp parallel do default(none) shared(even, odd) private(i) schedule(static) reduction(max:change)
        do j = 2, size(even, 2) - 1
            do i = 2, size(even, 1) - 1
                change = max(change, abs(even(i, j) - odd(i, j)))
            end do
        end do
        !$omp end parallel do
    end function largest_change
end module change_scan
