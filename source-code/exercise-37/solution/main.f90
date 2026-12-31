program distribute_rows
    use iso_fortran_env, only: real64, error_unit
    use mpi_f08, only: MPI_Init, MPI_Finalize, MPI_COMM_WORLD, MPI_Comm_rank, MPI_Comm_size, &
                       MPI_Bcast, MPI_INTEGER, MPI_DOUBLE_PRECISION, MPI_Abort
    use command_line, only: simulation_parameters, read_options, options_ok, options_error
    use domain_decomposition, only: row_block, initialise_local
    implicit none (type, external)

    integer, parameter :: root = 0
    integer :: rank, nprocs, status, first, nrows, allocation_status
    type(simulation_parameters) :: params
    real(real64), allocatable :: temperature(:, :)

    call MPI_Init()
    call MPI_Comm_rank(MPI_COMM_WORLD, rank)
    call MPI_Comm_size(MPI_COMM_WORLD, nprocs)

    if (rank == root) then
        call read_options(params, status=status)
        if (status == options_ok) then
            if (nprocs > params%ny - 2) then
                write(error_unit, '(a)') 'Error: more processes than interior rows'
                status = options_error
            else if (params%steps /= 0) then
                write(error_unit, '(a)') 'Error: use --steps 0 for the initial field'
                status = options_error
            end if
        end if
    end if

    call MPI_Bcast(status, 1, MPI_INTEGER, root, MPI_COMM_WORLD)
    if (status == options_ok) then
        call MPI_Bcast(params%nx, 1, MPI_INTEGER, root, MPI_COMM_WORLD)
        call MPI_Bcast(params%ny, 1, MPI_INTEGER, root, MPI_COMM_WORLD)
        call MPI_Bcast(params%dt, 1, MPI_DOUBLE_PRECISION, root, MPI_COMM_WORLD)
        call MPI_Bcast(params%steps, 1, MPI_INTEGER, root, MPI_COMM_WORLD)

        call row_block(params%ny, nprocs, rank, first, nrows)
        ! One extra row on either side of the owned block.
        allocate(temperature(params%nx, nrows + 2), stat=allocation_status)
        if (allocation_status /= 0) then
            write(error_unit, '(a,i0)') 'Cannot allocate local field on rank ', rank
            call MPI_Abort(MPI_COMM_WORLD, 1)
        end if
        call initialise_local(temperature, first, params%dx(), params%dy())

        print '(4(a,i0),a,es24.16e3)', 'Rank ', rank, ' first=', first, ' last=', first + nrows - 1, &
            ' rows=', nrows, ' sum=', sum(temperature(:, 2:nrows+1))
    end if

    call MPI_Finalize()
    if (status == options_error) stop 2, quiet=.true.
end program distribute_rows
