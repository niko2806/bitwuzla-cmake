/* The parts of POSIX <unistd.h> used by Bitwuzla and its dependencies, for the
 * MSVC ABI. Only on the include path when building with clang-cl. */
#ifndef BZLA_MSVC_UNISTD_H
#define BZLA_MSVC_UNISTD_H

#include <direct.h>
#include <io.h>
#include <process.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/stat.h>
#include <sys/types.h>

typedef intptr_t ssize_t;
typedef int pid_t;

#define STDIN_FILENO 0
#define STDOUT_FILENO 1
#define STDERR_FILENO 2

#define F_OK 0
#define R_OK 4
#define W_OK 2
#define X_OK 0

#ifndef S_ISDIR
#define S_ISDIR(m) (((m) & _S_IFMT) == _S_IFDIR)
#endif
#ifndef S_ISREG
#define S_ISREG(m) (((m) & _S_IFMT) == _S_IFREG)
#endif
#ifndef S_ISFIFO
#define S_ISFIFO(m) (((m) & _S_IFMT) == _S_IFIFO)
#endif

#define access _access
#define chdir _chdir
#define close _close
#define getcwd _getcwd
#define getpid _getpid
#define isatty _isatty
#define popen _popen
#define pclose _pclose
#define read _read
#define rmdir _rmdir
#define unlink _unlink
#define write _write

#endif
