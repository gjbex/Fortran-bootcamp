find_package(OpenMP QUIET COMPONENTS Fortran)
if(NOT OpenMP_Fortran_FOUND)
    return()
endif()

function(add_search target folder)
    add_executable(${target} ${ARGN} main.f90 model.f90 ${folder}/search.f90 ${folder}/pruning.f90
                   ../exercise-21/solution/heat_equation.f90)
    set(modules "${CMAKE_CURRENT_BINARY_DIR}/${target}/modules")
    set_target_properties(${target} PROPERTIES Fortran_MODULE_DIRECTORY "${modules}")
    target_include_directories(${target} PRIVATE "${modules}")
    target_link_libraries(${target} PRIVATE OpenMP::OpenMP_Fortran command_line bootcamp_options)
endfunction()

add_search(heater_search skeleton EXCLUDE_FROM_ALL)
add_search(heater_search_solution solution)
