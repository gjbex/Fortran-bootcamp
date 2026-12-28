program check_parameters
    use iso_fortran_env, only: real64
    use simulation_config, only: simulation_parameters
    implicit none

    type(simulation_parameters) :: params

    params = simulation_parameters(nx=33, ny=25, dt=0.0001_real64, steps=100)
    call check(params, [1.0_real64/32, 1.0_real64/24, 0.1024_real64, 0.0576_real64])

    ! Change only one axis, then only the time step.
    params%nx = 17
    call check(params, [1.0_real64/16, 1.0_real64/24, 0.0256_real64, 0.0576_real64])
    params%dt = 0.0002_real64
    call check(params, [1.0_real64/16, 1.0_real64/24, 0.0512_real64, 0.1152_real64])
    print *, 'PASS'

contains

    subroutine check(settings, expected)
        type(simulation_parameters), intent(in) :: settings
        real(real64), intent(in) :: expected(4)
        real(real64) :: actual(4)

        actual = [settings%dx(), settings%dy(), settings%rx(), settings%ry()]
        if (.not. all(abs(actual - expected) < 1.0e-12_real64)) then
            print *, 'Expected dx, dy, rx, ry:', expected
            print *, 'Received dx, dy, rx, ry:', actual
            error stop 'Incorrect spacings or weights'
        end if
    end subroutine check
end program check_parameters
