function(add_exercise name)
    # Unfinished starters must not block other exercises.
    add_executable(${name} EXCLUDE_FROM_ALL skeleton.f90)
    target_link_libraries(${name} PRIVATE snapshot_io bootcamp_options ${ARGN})

    add_executable(${name}_solution solution.f90)
    target_link_libraries(${name}_solution PRIVATE snapshot_io bootcamp_options ${ARGN})
endfunction()

add_subdirectory(snapshot_io)
add_subdirectory(exercise-01)
add_subdirectory(exercise-02)
add_subdirectory(exercise-03)
add_subdirectory(exercise-04)
add_subdirectory(exercise-05)
add_subdirectory(exercise-06)
add_subdirectory(exercise-07)
