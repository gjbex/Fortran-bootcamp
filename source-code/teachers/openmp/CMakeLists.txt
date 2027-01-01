cmake_minimum_required(VERSION 3.22)
project(OpenMPStartingPoint LANGUAGES Fortran)
find_package(OpenMP REQUIRED COMPONENTS Fortran)

add_library(support STATIC simulation_config.f90 arguments.f90 command_line.f90
                           snapshot_records.f90 snapshot_io.f90)
add_executable(serial main.f90 heat_equation.f90)
add_executable(stencil starter/main.f90 starter/heat_equation.f90)
target_link_libraries(stencil PRIVATE OpenMP::OpenMP_Fortran)

# Both solvers define a different module named heat_equation.
foreach(target IN ITEMS support serial stencil)
    set(modules "${CMAKE_CURRENT_BINARY_DIR}/${target}_modules")
    set_target_properties(${target} PROPERTIES Fortran_MODULE_DIRECTORY "${modules}")
    target_include_directories(${target} PUBLIC "${modules}")
endforeach()
target_link_libraries(serial PRIVATE support)
target_link_libraries(stencil PRIVATE support)
