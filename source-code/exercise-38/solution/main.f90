program gather_initial_field
    use iso_fortran_env, only: real64, error_unit
    use mpi_f08, only: MPI_Init, MPI_Finalize, MPI_COMM_WORLD, MPI_Comm_rank, MPI_Comm_size, &
                       MPI_Bcast, MPI_INTEGER, MPI_DOUBLE_PRECISION, MPI_Abort, MPI_Gatherv
    use snapshot_io, only: write_snapshot
    use command_line, only: simulation_parameters, read_options, options_ok, options_error
    use domain_decomposition, only: row_block, initialise_local
    implicit none (type, external)

    integer, parameter :: root = 0
    integer :: rank, nprocs, status, first, nrows, allocation_status
    integer :: source, source_first, source_rows
    integer, allocatable :: counts(:), displs(:)
    character(:), allocatable :: output, message
    type(simulation_parameters) :: params
    real(real64), allocatable :: temperature(:, :), global(:, :)

    call MPI_Init()
    call MPI_Comm_rank(MPI_COMM_WORLD, rank)
    call MPI_Comm_size(MPI_COMM_WORLD, nprocs)

    if (rank == root) then
        call read_options(params, output, status=status)
        if (status == options_ok) then
            if (.not. allocated(output)) then
                write(error_unit, '(a)') 'Error: supply --output for the gathered snapshot'
                status = options_error
            else if (params%nx > huge(0) / params%ny) then
                write(error_unit, '(a)') 'Error: grid too large for default integer MPI counts and displacements'
                status = options_error
            else if (nprocs > params%ny - 2) then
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

        if (rank == root) then
            allocate(global(params%nx, params%ny), counts(0:nprocs-1), displs(0:nprocs-1), stat=allocation_status)
        else
            ! MPI ignores the receive arguments here, but Fortran needs valid actual arguments.
            allocate(global(1, 1), counts(0:0), displs(0:0), stat=allocation_status)
        end if
        if (allocation_status /= 0) then
            write(error_unit, '(a,i0)') 'Cannot allocate gather buffers on rank ', rank
            call MPI_Abort(MPI_COMM_WORLD, 1)
        end if

        if (rank == root) then
            global = 0.0_real64
            do source = 0, nprocs - 1
                call row_block(params%ny, nprocs, source, source_first, source_rows)
                counts(source) = params%nx * source_rows
                displs(source) = params%nx * (source_first - 1)
            end do
        end if

        ! Each strip is contiguous. Skip both ghost rows, including on the root.
        call MPI_Gatherv(temperature(:, 2:nrows+1), params%nx * nrows, MPI_DOUBLE_PRECISION, &
                         global, counts, displs, MPI_DOUBLE_PRECISION, root, MPI_COMM_WORLD)

        if (rank == root) then
            call write_snapshot(output, global, params%dt, 0, message)
            if (allocated(message)) then
                write(error_unit, '(a)') 'Cannot write snapshot: ' // message
                status = options_error
            end if
        end if
        ! All ranks leave with the same status, even if the write failed.
        call MPI_Bcast(status, 1, MPI_INTEGER, root, MPI_COMM_WORLD)
    end if

    call MPI_Finalize()
    if (status == options_error) stop 2, quiet=.true.
end program gather_initial_field
