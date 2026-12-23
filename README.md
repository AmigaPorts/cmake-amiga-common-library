# Common CMake functions for Amiga projects

Fetch them with [CPM](https://github.com/cpm-cmake/CPM.cmake), at a fixed version. The functions
that start with `amiga_` need a version after 1.0.9.

```cmake
CPMAddPackage("gh:AmigaPorts/cmake-amiga-common-library#VERSION")
```

| Function | |
|---|---|
| `sfdc(file [target])` | The headers for programs, from an SFD, as a target with the library's name |
| `get_verstring(OUTPUT)` | A `$VER:` string with the date and the git hash |
| `add_project_info()`, `add_aminet_readme_generator()` | An Aminet readme from `README.md` |
| `bin_to_header(target)` | A target's file as a C header |
| `check_rom(target module)` | Fails if a ROM module has writable sections |
| `extract_lha_file()` | One file out of an `.lha` |

The rest of this page is about the functions for shared libraries, which start with `amiga_`.

## Shared libraries

They need a toolchain file and `M68K_CPU`, `M68K_FPU` and `M68K_CRT` set to `custom`: each
target has its own CPU, so that one build can make a library for the 68000 and for the 68020.

```cmake
amiga_sfd(example_sfd SFD library/sfd/example_lib.sfd AUTODOC autodocs/example.txt
    NOTICE "BSD 2-Clause License: see LICENSE")

foreach(cpu 68000 68020)
    amiga_objects(init-${cpu} CPU ${cpu} INIT SFD example_sfd INCLUDES include
        SOURCES library/noexec.c library/lib_main.c)
    amiga_objects(code-${cpu} CPU ${cpu} SFD example_sfd INCLUDES include
        SOURCES ${PROJECT_BINARY_DIR}/gen/example/gates.c src/example.c)
    amiga_library(example-${cpu} CPU ${cpu} OUTPUT ${cpu}/example.library
        OBJECTS init-${cpu} code-${cpu})
    amiga_install(example-${cpu} STRIP DESTINATION Libs-${cpu})
endforeach()

amiga_program(test_library CPU 68000 OUTPUT test_library SOURCES tests/test_library.c SFD example_sfd)
amiga_test(library CPU 68060 LIBS ${PROJECT_BINARY_DIR}/68020
    COMMAND ${PROJECT_BINARY_DIR}/test_library)

amiga_install_sdk(example_sfd)
amiga_archive(dist NAME example_library README release/example_library.readme)
```

`CPU` is 68000, 68010, 68020, 68030, 68040 or 68060. 68020 also runs on a 68040 and a 68060.
Floating point is always soft (`-msoft-float`). `lz4.library` uses all of these.

### `amiga_sfd(target SFD file [NOTICE text] [EDIT script] [AUTODOC file] [AUTODOC_OPTIONS option...])`

Makes these in `gen/` of the build directory:

- `clib/`, `inline/` and `proto/` headers for programs
- `gates.c`, `gateproto.h` and `functable.inc` for the library, in a directory with its name:
  functions that take their arguments in registers, `gate_NAME()`, and the function table
- an autodoc, if there is an `AUTODOC` text

sfdc writes a copyright notice of its own into the headers. `NOTICE` replaces the line "All
Rights Reserved" in it. `EDIT` is a CMake script that makes other changes to the variable
`text`; `INPUT` has the name of the header. The headers are for GCC. It is an error if a
function returns a 64-bit integer or a `double` through a macro of `inline/macros.h`, with which
the compiler can take the wrong value for the second half: write one, and let `EDIT` put it in.

The SFD must have `==bias 30`, and no `==alias` or `==reserve`, because sfdc then makes a function
table that does not match the headers.

`make_autodoc.py --help` describes the text and the options.

### `amiga_objects(target CPU cpu [INIT] SOURCES file... [SFD target...] [INCLUDES dir...] [OPTIONS option...])`

An object library. `INIT` is for the file with the library's init: it is compiled for a 68000,
with `NEEDS_68020` defined in the 68020 build, so that it can check the CPU and refuse to open.

### `amiga_library(target CPU cpu OUTPUT file OBJECTS target... [FORBID regex...] [NO_TOOLCHAIN_FLOAT])`

Links the objects, in this order, without startup code. The first function of the first file
runs if somebody starts the library as a program: it should return -1. The build fails if the
linker map has newlib's `malloc()`, `exit()` or their data, which don't work in a library, or
something that matches `FORBID`. `NO_TOOLCHAIN_FLOAT` forbids the toolchain's floating point.

### `amiga_program(target CPU cpu OUTPUT file SOURCES file... [SFD target...] [INCLUDES dir...] [OPTIONS option...])`

A program that uses the library.

### `amiga_test(name CPU cpu LIBS dir [WORK dir] [VOLUMES NAME:dir...] [STACK bytes] [RC code] [PLAIN] [DEPENDS test...] COMMAND program [argument...])`

Runs a program under [volamos](https://github.com/sidick/volamos) with a 4 KB stack and checks
its memory use. `PLAIN` leaves out the checks. The program finds its libraries in `LIBS`, and
its current directory is `WORK:`. All directories and the program must be full paths. `RC` is the return code to expect, 0 if there is none.

### `amiga_check_vectors(name sfd_target CALLED_IN file [AFTER text] [FROZEN file] [EXCEPT regex])`

A test that every function of the SFD is called in a source file, after the first `AFTER` in it.
`FROZEN` has the released vectors, as they are in the SFD: it fails if one has moved or changed.

### `amiga_install(target DESTINATION dir [STRIP])`, `amiga_install_sdk(sfd_target)`, `amiga_archive(target NAME name README file [DEPENDS target...])`

`amiga_install()` installs a library or a program. `amiga_install_sdk()` installs the headers,
the SFD and the autodoc in `Developer`. The target of `amiga_archive()` packs all that the
project installs into `dist/NAME.lha`, and puts the Aminet readme beside it. Call it last.
If the project installs a target with CMake's own `install()`, name it in `DEPENDS`.

### `amiga_unpack_archive(archive OUTPUT)`

For a second project that tests the archive: unpacks it, and sets `OUTPUT` to its directory.
