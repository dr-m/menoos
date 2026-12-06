# Find the compiler
find_program(
    CMAKE_XA_COMPILER
        NAMES "xa"
        DOC "XA cross assembler"
)
mark_as_advanced(CMAKE_XA_COMPILER)

set(CMAKE_XA_SOURCE_FILE_EXTENSIONS s)
set(CMAKE_XA_OUTPUT_EXTENSION .obj)
set(CMAKE_XA_COMPILER_ENV_VAR "XA")

# Configure variables set in this file for fast reload later on
configure_file(${CMAKE_CURRENT_LIST_DIR}/CMakeXACompiler.cmake.in
               ${CMAKE_PLATFORM_INFO_DIR}/CMakeXACompiler.cmake)
