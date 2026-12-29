![OS](https://img.shields.io/badge/os-linux%20%7C%20macos%20%7C%20windows-blue?style=flat-square)
[![License: Apache-2.0 WITH LLVM-exception](https://img.shields.io/badge/license-Apache--2.0%20WITH%20LLVM--exception-blue.svg?style=flat-square)](LICENSE)
[![CI](https://img.shields.io/github/actions/workflow/status/munich-quantum-software/portable-mlir-toolchain/build-portable-mlir-toolchain.yml?branch=main&style=flat-square&logo=github&label=ci)](https://github.com/munich-quantum-software/portable-mlir-toolchain/actions/workflows/build-portable-mlir-toolchain.yml)

# Portable MLIR Toolchain

This repository provides pre-built MLIR binaries. Standalone `zstd` executables
are also provided as separate assets for each supported platform to facilitate
decompression.

Windows builds support Release mode only. The Linux and macOS build scripts also
support Debug mode. macOS builds require Apple silicon (`arm64`) and target
macOS 13.3 or newer. Linux targets glibc 2.28 or newer on x86-64 and AArch64.
Both architectures use baseline CPU instructions. Linux installation tests run
inside the manylinux 2.28 build image. macOS CI checks deployment metadata on
its current runner, but does not run on macOS 13.3.

## Installation

For installation instructions, please refer to the
[`setup-mlir`](https://github.com/munich-quantum-software/setup-mlir/)
repository. The repository provides

- an action for setting up MLIR in GitHub Actions and
- installation scripts for setting up MLIR locally.

## Build Scripts

If desired, you can run the staged build scripts directly. Refer to

- `scripts/toolchain/linux/build-zstd.sh`,
  `scripts/toolchain/linux/build-mold.sh`, and
  `scripts/toolchain/linux/build-mlir.sh` for Linux,
- `scripts/toolchain/macos/build-zstd.sh`,
  `scripts/toolchain/macos/build-mold.sh`, and
  `scripts/toolchain/macos/build-mlir.sh` for macOS, and
- `scripts/toolchain/windows/build-zstd.ps1`,
  `scripts/toolchain/windows/build-lld.ps1`, and
  `scripts/toolchain/windows/build-mlir.ps1` for Windows.

All platforms build the SDK with LLVM’s `install-distribution` target. The
[shared component list](scripts/toolchain/distribution.cmake) includes the LLVM
and MLIR development libraries, headers and CMake packages, all MLIR tools, and
selected LLVM utilities. Each SDK includes the LLVM backend for its host.

Linux and macOS share the [mold build](scripts/toolchain/common/mold.sh) and the
[LLVM/MLIR build](scripts/toolchain/common/mlir.sh). On both platforms,
`build-mold.sh` verifies the default mold 3.1.0 source archive and builds it
with Rust 1.100.0. Pass the resulting archive to `build-mlir.sh` with `-m`. Both
SDK variants include the linker used to build LLVM/MLIR. To use it with Clang,
add the SDK’s `bin` to `PATH` and pass `-fuse-ld=mold`.

Linux builds require Docker and run in the stock manylinux 2.28 image. Each
stage builds as the calling user with a read-only checkout and a fresh directory
under `HOST_BUILD_WORKSPACE`, `RUNNER_TEMP` in CI, or the system temporary
directory. The build stages install PyPA’s Clang 23.1.6 in the container. Clang
builds zstd, the native C code in mold, and LLVM/MLIR. Rust uses Clang as its
link driver. LLVM/MLIR uses the manylinux system C++ library.

The Linux SDK includes mold, its linker aliases, and `lib/LLVMgold.so`. The
wrapper for `mold -run` is embedded in the mold executable. Clang consumers can
link ThinLTO objects by adding the SDK’s `bin` to `PATH` and passing
`-fuse-ld=mold -Wl,-plugin,<sdk>/lib/LLVMgold.so`.

All platforms include `llvm-profdata`. The Linux SDK also ships LLD and
compiler-rt’s host profiling runtime. Use `-B<sdk>/bin -fuse-ld=lld` for both
profile-guided links. Add `-resource-dir=<sdk>` when linking with
`-fprofile-generate`. Keep Clang’s default resource directory when compiling so
it can find its built-in headers. For startup ordering, pass
`-Wl,--irpgo-profile=<profile>,--bp-startup-sort=function` at the final link.

macOS builds use Xcode’s Apple Clang and require C++20 support, CMake, uv, and
rustup. Apple Clang selects mold through the SDK’s `ld64.mold` alias.

Windows builds require PowerShell 7.4+, CMake, uv, and Visual Studio. They use
Visual Studio’s bundled `clang-cl` when available and fall back to `clang-cl` on
`PATH`. The Windows SDK bundles LLD, and CI tests consumers with MSVC.
`PMT_TEMP_ROOT` can select a Windows temporary parent directory with sufficient
free space. Each invocation owns and removes its temporary subtree.

When linking against a Windows SDK, use an MSVC toolset at least as recent as
the one used to build the SDK. For example, the LLVM 23.1.7 Windows SDKs use the
MSVC 14.52 libraries from Visual Studio 2026. To run a binary built with the
dynamic MSVC runtime, use a Visual C++ Redistributable at least as recent as the
newest toolset used by its components. See Microsoft's
[C++ binary compatibility requirements](https://learn.microsoft.com/en-us/cpp/porting/binary-compat-2015-2017#restrictions-on-binary-compatibility).

## Assertion-free release builds

Archives ending in `_noassert.tar.zst` disable LLVM assertions and the
associated ABI-breaking checks. Archives without this suffix retain assertions.
Build scripts accept `LLVM_ENABLE_ASSERTIONS=ON` (the default) or `OFF`; release
CI builds and tests both. Always use headers and libraries from the same
variant. Both variants contain native static libraries and tools, with LLVM
exception handling and RTTI disabled.

## Release provenance

CI accepts an LLVM tag, commit hash, or branch name without slashes. It resolves
the ref to one commit for all platforms. Archives use the `llvmorg-X.Y.Z` label
for LLVM release tags and the full commit hash for other refs.

Non-release CI builds use zstd level 13 for `.tar.zst` artifacts. Release
workflows and local builds use level 19 by default. Both use a 32-byte minimum
match length for long-distance matching to compress repeated code across the
SDK's static libraries and tools.

After merging the release preparation PR, run **Build Portable MLIR Toolchain**
on `main`. Enable `release` and supply the upstream LLVM ref, an unused
`YYYY.MM.DD` release tag, and the release notes. Once all platform builds and
installation tests pass, the MQT App creates a lightweight tag at the commit
that was built and publishes the archives. An existing tag on a different commit
is never moved.

## Validation

Run `bash tests/test-ci.sh` and `uvx prek run -a` for orchestration and
repository checks. On Windows, run
`tests/test-windows.ps1 -ZstdArchivePath <archive>` to check native pipeline
failures, binary archive round trips, and workspace cleanup. Each platform's
installation test builds a consumer using installed TableGen, lowers an
arithmetic function to the LLVM dialect, and translates it to LLVM IR.
