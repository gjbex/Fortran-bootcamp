function(add_heat_module target source)
    add_library(${target} STATIC EXCLUDE_FROM_ALL ${source})
    # The starter and solution both produce heat_equation.mod.
    set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/${target}/modules")
    set_target_properties(${target} PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
    target_include_directories(${target} PUBLIC "${module_dir}")
    target_link_libraries(${target} PRIVATE bootcamp_options)
endfunction()

add_heat_module(ex06_heat skeleton/heat_equation.f90)
add_heat_module(ex06_solution_heat solution/heat_equation.f90)

add_executable(ex06 EXCLUDE_FROM_ALL skeleton/main.f90)
target_link_libraries(ex06 PRIVATE ex06_heat snapshot_io bootcamp_options)
add_executable(ex06_solution solution/main.f90)
target_link_libraries(ex06_solution PRIVATE ex06_solution_heat snapshot_io bootcamp_options)

add_executable(ex06_check EXCLUDE_FROM_ALL check_module.f90)
target_link_libraries(ex06_check PRIVATE ex06_heat bootcamp_options)
if(BUILD_TESTING)
    add_executable(ex06_solution_check check_module.f90)
    target_link_libraries(ex06_solution_check PRIVATE ex06_solution_heat bootcamp_options)
    add_test(NAME ex06_module COMMAND ex06_solution_check)
endif()
