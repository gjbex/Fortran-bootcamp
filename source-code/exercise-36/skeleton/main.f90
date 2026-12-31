program broadcast_parameters
    use mpi_f08
    use command_line, only: simulation_parameters, read_options, options_ok, options_error
    implicit none (type, external)

    integer, parameter :: root = 0
    integer :: rank, status
    type(simulation_parameters) :: params

    call MPI_Init()
    call MPI_Comm_rank(MPI_COMM_WORLD, rank)

    if (rank == root) call read_options(params, status=status)

    ! All processes must agree whether to continue, including on --help.
    call MPI_Bcast(status, 1, MPI_INTEGER, root, MPI_COMM_WORLD)
    if (status == options_ok) then
        ! TODO 1: Broadcast params%nx and params%ny separately from root.
        ! TODO 2: Broadcast params%dt using the matching real datatype.
        ! TODO 3: Broadcast params%steps. All ranks must make the same calls.

        print '(a,i0,a,i0,a,i0,a,es24.16e3,a,i0)', 'Rank ', rank, &
            ' nx=', params%nx, ' ny=', params%ny, ' dt=', params%dt, ' steps=', params%steps
    end if

    call MPI_Finalize()
    if (status == options_error) stop 2, quiet=.true.
end program broadcast_parameters
