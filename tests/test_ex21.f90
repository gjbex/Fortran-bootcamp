program test_ex21
    use iso_fortran_env, only: real64
    use heat_equation, only: advance
    implicit none

    real(real64) :: phi_old(5, 4), phi(5, 4), expected(5, 4)

    ! A single hot point and unequal weights expose swapped axes.
    phi_old = 0.0_real64
    phi_old(3, 2) = 1.0_real64
    phi = -1.0_real64
    call advance(phi_old, phi, 0.125_real64, 0.25_real64)

    expected = 0.0_real64
    expected(2:4, 2) = [0.125_real64, 0.25_real64, 0.125_real64]
    expected(3, 3) = 0.25_real64
    if (.not. all(abs(phi - expected) <= epsilon(1.0_real64))) error stop 'Incorrect output grid'
end program test_ex21
