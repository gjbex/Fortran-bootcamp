# Compile the same parser against the participant's definition of the type.
# Keep its module files separate from the shared solution library.
add_library(ex09_cli STATIC EXCLUDE_FROM_ALL
    skeleton/simulation_config.f90
    ../command_line/arguments.f90
    ../command_line/command_line.f90)
set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/modules")
set_target_properties(ex09_cli PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
target_include_directories(ex09_cli PUBLIC "${module_dir}")
target_link_libraries(ex09_cli PRIVATE bootcamp_options)

add_executable(ex09 EXCLUDE_FROM_ALL skeleton/main.f90)
target_link_libraries(ex09 PRIVATE ex09_cli ex06_solution_heat snapshot_io bootcamp_options)
add_executable(ex09_solution solution/main.f90)
target_link_libraries(ex09_solution PRIVATE command_line ex06_solution_heat snapshot_io bootcamp_options)

add_executable(ex09_check EXCLUDE_FROM_ALL check_parameters.f90)
target_link_libraries(ex09_check PRIVATE ex09_cli bootcamp_options)
if(BUILD_TESTING)
    add_executable(ex09_solution_check check_parameters.f90)
    target_link_libraries(ex09_solution_check PRIVATE command_line bootcamp_options)
    add_test(NAME ex09_parameters COMMAND ex09_solution_check)
endif()
