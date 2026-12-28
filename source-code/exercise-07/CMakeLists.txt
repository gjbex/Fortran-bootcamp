add_library(ex07_arguments STATIC arguments.f90)
target_link_libraries(ex07_arguments PRIVATE bootcamp_options)
target_include_directories(ex07_arguments PUBLIC "${CMAKE_CURRENT_BINARY_DIR}")

# Reuse the numerical module from the completed sixth exercise.
add_exercise(ex07 ex06_solution_heat ex07_arguments)
