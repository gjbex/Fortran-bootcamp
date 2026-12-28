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
        ! TODO: Add a contains section and bind dx, dy, rx and ry.
    end type simulation_parameters

contains

    ! TODO: Implement the four pure functions here. Reuse dx and dy in the weights.

end module simulation_config
