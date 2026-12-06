/* Force included for clang-cl: POSIX names the MSVC runtime lacks. */
#ifndef BZLA_MSVC_COMPAT_H_INCLUDED
#define BZLA_MSVC_COMPAT_H_INCLUDED

#include <io.h>
#include <process.h>
#include <stdio.h>
#include <sys/stat.h>
#include <sys/types.h>

#ifndef S_ISREG
#define S_ISREG(m) (((m) & _S_IFMT) == _S_IFREG)
#endif
#ifndef S_ISDIR
#define S_ISDIR(m) (((m) & _S_IFMT) == _S_IFDIR)
#endif
#ifndef S_ISFIFO
#define S_ISFIFO(m) (((m) & _S_IFMT) == _S_IFIFO)
#endif

#ifndef R_OK
#define R_OK 4
#define W_OK 2
#define F_OK 0
#endif

#ifndef popen
#define popen _popen
#define pclose _pclose
#endif

#endif
