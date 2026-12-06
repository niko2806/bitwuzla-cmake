# Cross compile for 64-bit ARM Linux.
#   -DBZLA_CLANG=ON             compile with Clang instead of GCC
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)
include("${CMAKE_CURRENT_LIST_DIR}/common.cmake")
bzla_cross_toolchain(aarch64-linux-gnu qemu-aarch64 qemu-aarch64-static)
