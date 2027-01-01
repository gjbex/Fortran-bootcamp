cmake_minimum_required(VERSION 3.22)
project(MPIStartingPoint LANGUAGES Fortran)
find_package(MPI REQUIRED COMPONENTS Fortran)

add_library(support STATIC simulation_config.f90 arguments.f90 command_line.f90
                           snapshot_records.f90 snapshot_io.f90)
target_include_directories(support PUBLIC "${CMAKE_CURRENT_BINARY_DIR}")

add_executable(serial main.f90 heat_equation.f90)
target_link_libraries(serial PRIVATE support)

add_executable(ranks starter/main.f90)
target_link_libraries(ranks PRIVATE MPI::MPI_Fortran)

add_executable(gather_initial gather/main.f90 gather/domain_decomposition.f90)
target_link_libraries(gather_initial PRIVATE support MPI::MPI_Fortran)
