add_library(bootcamp_options INTERFACE)

if(CMAKE_Fortran_COMPILER_ID STREQUAL "GNU")
    target_compile_options(bootcamp_options INTERFACE
        -std=f2018 -Wall -Wextra -Wimplicit-interface
        "$<$<CONFIG:Debug>:-O0;-g;-fcheck=all;-fbacktrace;-ffpe-trap=invalid,zero,overflow>"
        "$<$<CONFIG:RelWithDebInfo>:-O3;-g>"
    )
endif()
