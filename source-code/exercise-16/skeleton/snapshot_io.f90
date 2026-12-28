module snapshot_io
    use iso_fortran_env, only: real32, real64
    use snapshot_records, only: read_file, write_file
    implicit none
    private
    public :: read_snapshot, write_snapshot

    ! TODO: Add a generic interface for each public name.
    ! Keep the four specific procedures private.

contains

    subroutine read_snapshot_64(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real64), allocatable, intent(out) :: field(:, :)
        real(real64), intent(out) :: dt
        integer, intent(out) :: steps
        character(:), allocatable, optional, intent(out) :: message

        call read_file(filename, dt, steps, message, field64=field)
    end subroutine read_snapshot_64

    ! TODO: Add read_snapshot_32 with a real(real32) field and the field32 keyword.

    subroutine write_snapshot_64(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real64), intent(in) :: field(:, :)
        real(real64), intent(in) :: dt
        integer, intent(in) :: steps
        character(:), allocatable, optional, intent(out) :: message

        call write_file(filename, dt, steps, message, field64=field)
    end subroutine write_snapshot_64

    ! TODO: Add write_snapshot_32 with a real(real32) field and the field32 keyword.

end module snapshot_io
