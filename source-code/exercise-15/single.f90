module working_precision
    use iso_fortran_env, only: real32
    implicit none
    private
    public :: wp

    integer, parameter :: wp = real32
end module working_precision
