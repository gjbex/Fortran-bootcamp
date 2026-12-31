module domain_decomposition
    use iso_fortran_env, only: real64
    implicit none (type, external)
    private
    public :: row_block, initialise_local

contains

    ! The caller ensures that every rank can own at least one interior row.
    pure subroutine row_block(ny, nprocs, rank, first, nrows)
        integer, intent(in) :: ny, nprocs, rank
        integer, intent(out) :: first, nrows
        integer :: base, extra

        base = (ny - 2) / nprocs
        extra = mod(ny - 2, nprocs)
        nrows = base
        if (rank < extra) nrows = nrows + 1

        ! Global row 1 is cold. Count all rows assigned to lower ranks.
        first = 2 + rank * base + min(rank, extra)
    end subroutine row_block

    pure subroutine initialise_local(field, first, dx, dy)
        real(real64), intent(out) :: field(:, :)
        integer, intent(in) :: first
        real(real64), intent(in) :: dx, dy
        real(real64), parameter :: pi = acos(-1.0_real64)
        real(real64) :: x, y
        integer :: i, j, global_j

        ! Keep both edge columns and both ghost rows cold for now.
        field = 0.0_real64
        do j = 2, size(field, 2) - 1
            global_j = first + j - 2
            y = (global_j - 1) * dy
            do i = 2, size(field, 1) - 1
                x = (i - 1) * dx
                field(i, j) = sin(pi * y) * (sin(pi * x) + 0.25_real64 * sin(2 * pi * x))
            end do
        end do
    end subroutine initialise_local
end module domain_decomposition
