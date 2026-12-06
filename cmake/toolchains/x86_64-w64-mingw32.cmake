# Cross compile for 64-bit Windows with MinGW-w64.
#   -DBZLA_CLANG=ON             compile with Clang instead of GCC
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR x86_64)
include("${CMAKE_CURRENT_LIST_DIR}/common.cmake")
bzla_cross_toolchain(x86_64-w64-mingw32 wine wine64)
