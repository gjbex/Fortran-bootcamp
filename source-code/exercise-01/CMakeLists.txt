# A participant's unfinished program must not block other exercises.
add_executable(ex01 EXCLUDE_FROM_ALL skeleton.f90)
target_link_libraries(ex01 PRIVATE snapshot_io bootcamp_options)

add_executable(ex01_solution solution.f90)
target_link_libraries(ex01_solution PRIVATE snapshot_io bootcamp_options)
