cmake_minimum_required(VERSION 3.22)
project(FortranBootcamp LANGUAGES Fortran)

set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
include(cmake/CompilerOptions.cmake)
include(CTest)
find_package(MPI QUIET COMPONENTS Fortran)
add_subdirectory(source-code)

if(BUILD_TESTING)
    add_subdirectory(tests)
endif()
