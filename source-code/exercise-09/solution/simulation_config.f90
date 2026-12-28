module simulation_config
    use iso_fortran_env, only: real64
    implicit none
    private
    public :: simulation_parameters

    ! Values outside the valid ranges let validation detect missing options.
    type :: simulation_parameters
        integer :: nx = 0, ny = 0
        real(real64) :: dt = 0.0_real64
        integer :: steps = -1
    contains
        procedure :: dx, dy, rx, ry
    end type simulation_parameters

contains

    pure real(real64) function dx(self)
        class(simulation_parameters), intent(in) :: self
        dx = 1.0_real64 / (self%nx - 1)
    end function dx

    pure real(real64) function dy(self)
        class(simulation_parameters), intent(in) :: self
        dy = 1.0_real64 / (self%ny - 1)
    end function dy

    pure real(real64) function rx(self)
        class(simulation_parameters), intent(in) :: self
        rx = self%dt / self%dx()**2
    end function rx

    pure real(real64) function ry(self)
        class(simulation_parameters), intent(in) :: self
        ry = self%dt / self%dy()**2
    end function ry

end module simulation_config
