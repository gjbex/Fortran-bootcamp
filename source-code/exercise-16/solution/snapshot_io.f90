module snapshot_io
    use iso_fortran_env, only: real32, real64
    use snapshot_records, only: read_file, write_file
    implicit none
    private
    public :: read_snapshot, write_snapshot

    interface read_snapshot
        module procedure read_snapshot_32, read_snapshot_64
    end interface read_snapshot

    interface write_snapshot
        module procedure write_snapshot_32, write_snapshot_64
    end interface write_snapshot

contains

    subroutine read_snapshot_64(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real64), allocatable, intent(out) :: field(:, :)
        real(real64), intent(out) :: dt
        integer, intent(out) :: steps
        character(:), allocatable, optional, intent(out) :: message

        call read_file(filename, dt, steps, message, field64=field)
    end subroutine read_snapshot_64

    subroutine read_snapshot_32(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real32), allocatable, intent(out) :: field(:, :)
        real(real64), intent(out) :: dt
        integer, intent(out) :: steps
        character(:), allocatable, optional, intent(out) :: message

        call read_file(filename, dt, steps, message, field32=field)
    end subroutine read_snapshot_32

    subroutine write_snapshot_64(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real64), intent(in) :: field(:, :)
        real(real64), intent(in) :: dt
        integer, intent(in) :: steps
        character(:), allocatable, optional, intent(out) :: message

        call write_file(filename, dt, steps, message, field64=field)
    end subroutine write_snapshot_64

    subroutine write_snapshot_32(filename, field, dt, steps, message)
        character(*), intent(in) :: filename
        real(real32), intent(in) :: field(:, :)
        real(real64), intent(in) :: dt
        integer, intent(in) :: steps
        character(:), allocatable, optional, intent(out) :: message

        call write_file(filename, dt, steps, message, field32=field)
    end subroutine write_snapshot_32

end module snapshot_io
