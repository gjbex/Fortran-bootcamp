program broadcast_parameters
    use mpi_f08, only: MPI_Init, MPI_Finalize, MPI_COMM_WORLD, MPI_Comm_rank, &
                       MPI_Bcast, MPI_INTEGER, MPI_DOUBLE_PRECISION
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
        call MPI_Bcast(params%nx, 1, MPI_INTEGER, root, MPI_COMM_WORLD)
        call MPI_Bcast(params%ny, 1, MPI_INTEGER, root, MPI_COMM_WORLD)
        call MPI_Bcast(params%dt, 1, MPI_DOUBLE_PRECISION, root, MPI_COMM_WORLD)
        call MPI_Bcast(params%steps, 1, MPI_INTEGER, root, MPI_COMM_WORLD)

        print '(a,i0,a,i0,a,i0,a,es24.16e3,a,i0)', 'Rank ', rank, &
            ' nx=', params%nx, ' ny=', params%ny, ' dt=', params%dt, ' steps=', params%steps
    end if

    call MPI_Finalize()
    if (status == options_error) stop 2, quiet=.true.
end program broadcast_parameters
