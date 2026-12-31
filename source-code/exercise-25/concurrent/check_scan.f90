! Isolate the reduction so affinity reports cannot come from the stencil.
program check_scan
    use iso_fortran_env, only: real64
    use change_scan, only: largest_change
    implicit none

    real(real64), allocatable :: phi_old(:, :), phi(:, :)
    integer :: nx, ny, i, j, k
    integer, parameter :: widths(*) = [257, 1025, 2049]

    ny = 385
    do i = 1, size(widths)
        nx = widths(i)
        allocate(phi_old(nx, ny), phi(nx, ny))
        phi_old = 0.0_real64
        phi = 100.0_real64
        phi(2:nx-1, 2:ny-1) = 0.0_real64
        do k = 1, 4
            j = merge(2, ny-1, k <= 2)
            phi(merge(2, nx-1, mod(k, 2) == 1), j) = -real(k, real64)
            if (.not. (abs(largest_change(phi_old, phi) - k) < epsilon(1.0_real64))) error stop 'Wrong interior maximum'
        end do
        if (.not. (abs(largest_change(phi_old, phi_old)) < epsilon(1.0_real64))) error stop 'Maximum was not reset'
        deallocate(phi_old, phi)
    end do
    print '(a)', 'Scan checks passed'
end program check_scan
