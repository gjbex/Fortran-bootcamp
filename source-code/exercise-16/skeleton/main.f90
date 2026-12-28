program convert_snapshot
    use iso_fortran_env, only: real32, real64
    use arguments, only: argument
    use snapshot_io, only: read_snapshot, write_snapshot
    implicit none

    character(:), allocatable :: input, output64, output32
    real(real64), allocatable :: double_field(:, :)
    ! TODO: Declare an allocatable, two-dimensional single_field of kind real32.
    real(real64) :: dt
    integer :: steps

    if (command_argument_count() /= 3) error stop 'Usage: ex16 INPUT DOUBLE_OUTPUT SINGLE_OUTPUT'
    input = argument(1)
    output64 = argument(2)
    output32 = argument(3)
    if (input == output64 .or. input == output32 .or. output64 == output32) &
        error stop 'Use three different filenames'

    call read_snapshot(input, double_field, dt, steps)
    call write_snapshot(output64, double_field, dt, steps)
    deallocate(double_field)

    ! TODO: Read the original input into single_field and write it to output32.
    ! Use the same generic names without any explicit conversion.
end program convert_snapshot
