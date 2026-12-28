add_library(command_line STATIC
    ../exercise-09/solution/simulation_config.f90
    arguments.f90
    command_line.f90)
target_link_libraries(command_line PRIVATE bootcamp_options)

set(module_dir "${CMAKE_CURRENT_BINARY_DIR}/modules")
set_target_properties(command_line PROPERTIES Fortran_MODULE_DIRECTORY "${module_dir}")
target_include_directories(command_line PUBLIC "${module_dir}")
