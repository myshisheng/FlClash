# CMake 4.4 also applies this property to NASM, where it is invalid.
set(CMAKE_MSVC_RUNTIME_LIBRARY "" CACHE STRING "" FORCE)
set(BUILD_TESTING OFF CACHE BOOL "" FORCE)
