program meet_the_processes
    use mpi_f08, only: MPI_Init, MPI_Finalize, MPI_COMM_WORLD, MPI_Comm_rank, &
                       MPI_Comm_size, MPI_Get_processor_name, MPI_MAX_PROCESSOR_NAME
    implicit none (type, external)

    integer :: rank, nprocs, name_length
    character(len=MPI_MAX_PROCESSOR_NAME) :: processor

    call MPI_Init()
    call MPI_Comm_rank(MPI_COMM_WORLD, rank)
    call MPI_Comm_size(MPI_COMM_WORLD, nprocs)
    call MPI_Get_processor_name(processor, name_length)

    print '(a,i0,a,i0,a,a)', 'Rank ', rank, ' of ', nprocs, ' on ', processor(:name_length)

    call MPI_Finalize()
end program meet_the_processes
