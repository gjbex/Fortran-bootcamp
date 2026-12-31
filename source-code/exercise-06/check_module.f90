program check_module
    use iso_fortran_env, only: real64
    use heat_equation, only: initialise_temperature, advance
    implicit none

    real(real64) :: phi_old(3, 3), phi(3, 3), expected(3, 3)

    call initialise_temperature(phi_old, 0.5_real64, 0.5_real64)
    expected = 0.0_real64
    expected(2, 2) = 1.0_real64
    if (.not. all(abs(phi_old - expected) < 1.0e-12_real64)) error stop 'Incorrect initial field'

    phi = advance(phi_old, 0.04_real64, 0.04_real64)
    expected(2, 2) = 0.84_real64
    if (.not. all(abs(phi - expected) < 1.0e-12_real64)) error stop 'Incorrect update'
    print *, 'PASS'
end program check_module
