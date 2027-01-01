program meet_the_processes
    use mpi_f08
    implicit none (type, external)

    integer :: rank, nprocs, name_length
    character(len=MPI_MAX_PROCESSOR_NAME) :: processor

    ! TODO 1: Initialise MPI on every process.

    ! TODO 2: Replace these placeholders with queries on MPI_COMM_WORLD.
    rank = -1
    nprocs = 0

    ! TODO 3: Ask MPI for the processor name and its actual length.
    processor = 'unknown'
    name_length = len_trim(processor)

    print '(a,i0,a,i0,a,a)', 'Rank ', rank, ' of ', nprocs, ' on ', processor(:name_length)

    ! TODO 4: Finalise MPI on every process.
end program meet_the_processes
