<!-- Entries in each category are sorted by merge time, with the latest PRs appearing first. -->

# Changelog

All notable changes to this project will be documented in this file.

The format is based on a mixture of [Keep a Changelog] and [Common Changelog].

## [Unreleased]

## [2026.12.29]

### Distribution

- LLVM tag: `llvmorg-23.1.8`
- zstd version: `1.6.0`
- mold version: `3.1.0`

### Added

- 📦 Bundle LLD and the compiler-rt profile runtime in both Linux SDK variants
  for profile-guided builds ([#163]) ([**@burgholzer**])

### Changed

- ⚡ Reduce CI archive size and compression time with zstd level 13 and shorter
  long-distance matches. Release archives still use level 19 ([#166])
  ([**@burgholzer**])
- 👷 Build and test both macOS SDKs on one runner. Build zstd and mold together
  on each Linux architecture ([#167]) ([**@burgholzer**])
- ⚡ Avoid a second TableGen build in Release mode with assertions enabled
  ([#164]) ([**@burgholzer**])
- 👷 Show `YYYY.MM.DD` in the workflow input description so changing the release
  date no longer triggers a full SDK build ([#165]) ([**@burgholzer**])
- 👷 Publish SDKs through the `release` environment on GitHub ([#159])
  ([**@denialhaag**])
- 🔧 Group related Renovate updates and keep major updates in separate PRs
  ([#160]) ([**@denialhaag**])
- ⬆️ Update the rumdl pre-commit hook to 0.4.4 ([#158]) ([**Renovate**])
- 🍎 Link LLVM/MLIR with mold and bundle the linker in both macOS SDK variants
  ([#156]) ([**@denialhaag**])
- 📦 Reduce the installed size of Linux SDKs by stripping unneeded symbols from
  mold ([#155]) ([**@denialhaag**])
- ⬆️ Update the default mold version to 3.1.0 ([#154]) ([**@denialhaag**])

### Fixed

- 🐛 Preserve address-significance tables in Linux static libraries so LLD can
  safely fold identical code ([#162]) ([**@burgholzer**])

## [2026.12.21]

### Distribution

- LLVM tag: `llvmorg-23.1.8`
- zstd version: `1.6.0`
- mold version: `3.0.0`

### Changed

- ✅ Test both macOS and Windows SDK variants on their build runners before
  uploading the archives ([#149]) ([**@burgholzer**])
- 🏁 Clarify which MSVC toolset and Visual C++ Redistributable versions Windows
  SDK consumers need ([#148]) ([**@burgholzer**])
- 👷 Let the MQT App tag the built commit after all platform builds and
  installation tests pass. Maintainers no longer need to sign and push a tag
  before starting the release workflow ([#146]) ([**@denialhaag**])

### Fixed

- 🐛 Fail platform selection when Git cannot compare the PR revisions so CI
  cannot silently skip all SDK builds ([#147]) ([**@burgholzer**])

## [2026.12.07]

### Distribution

- LLVM tag: `llvmorg-23.1.7`
- zstd version: `1.6.0`
- mold version: `3.0.0`

## [2026.11.25]

### Distribution

- LLVM tag: `llvmorg-23.1.6`
- zstd version: `1.6.0`
- mold version: `3.0.0`

### Added

- 🐧 Bundle `lib/LLVMgold.so` in both Linux SDK variants so Clang consumers can
  link ThinLTO objects with the bundled mold ([#136]) ([**@burgholzer**])

### Changed

- 📦 Package all MLIR tools, LLVM and MLIR development libraries, headers and
  CMake packages, and a selection of LLVM tools on every platform. Standalone
  LLVM utilities such as `lli`, `llvm-cov` and `llvm-reduce` are omitted
  ([#136]) ([**@burgholzer**])
- 🐧 Build Linux LLVM/MLIR, zstd and mold's C sources with Clang 23.1.6.
  LLVM/MLIR links with mold and uses the manylinux system C++ library ([#136])
  ([**@burgholzer**])
- ⚡ Reduce the size of Linux Release tools with mold's safe identical code
  folding ([#136]) ([**@burgholzer**])
- 🏁 Build Windows zstd with the same `clang-cl` compiler as LLVM and LLD
  ([#136]) ([**@burgholzer**])
- 🐧 Update the manylinux 2.28 images to `2026.11.21-1` ([#135])
  ([**@burgholzer**])
- 🦀 Build the bundled mold linker with Rust 1.100.0 ([#135])
  ([**@burgholzer**])
- 🛠️ Build with Ninja 1.13.2 on all platforms ([#135]) ([**@burgholzer**])
- ⚡ Use zstd level 15 for non-release CI archives and level 19 for release
  archives ([#135]) ([**@burgholzer**])
- 📦 Use the full resolved LLVM commit in archive names for branch and commit
  builds. LLVM release builds keep the upstream tag in their filenames ([#129])
  ([**@burgholzer**])
- 👷 Skip LLVM builds for orchestration-only changes and run Windows helper-only
  checks with the zstd build ([#129]) ([**@burgholzer**])
- ✅ Test each Linux SDK in a fresh manylinux container on the build runner
  before uploading its archive ([#129]) ([**@burgholzer**])

### Fixed

- 🏁 Prefer Visual Studio's bundled `clang-cl` for compatibility with its MSVC
  headers ([#133]) ([**@burgholzer**])
- 🏁 Skip upstream test symlinks when extracting zstd sources on Windows
  ([#133]) ([**@burgholzer**])

## [2026.10.28]

### Distribution

- LLVM tag: `llvmorg-23.1.4`
- zstd version: `1.5.7`
- mold version: `3.0.0`

### Added

- ✅ Test installed TableGen, MLIR lowering, and LLVM IR translation on all
  supported platforms ([#117]) ([**@burgholzer**])

### Changed

- 🍎 Require macOS 13.3 or newer for Apple Silicon binaries ([#117])
  ([**@burgholzer**])
- 🐧 Bundle mold 3.0.0, built with Rust 1.95.0 inside manylinux ([#117])
  ([**@burgholzer**])
- 🏁 Require PowerShell 7.4 or newer for Windows build scripts ([#117])
  ([**@burgholzer**])
- 🔐 Require a signed, GitHub-verified release tag and build every platform from
  the same resolved LLVM commit ([#117]) ([**@burgholzer**])

### Fixed

- 🐛 Run the relevant platform checks when shared scripts, workflows, tests, or
  deleted files change ([#117]) ([**@burgholzer**])
- 🛠️ Isolate build workspaces ([#117]) ([**@burgholzer**])
- 🏁 Propagate native Windows archive-pipeline failures ([#117])
  ([**@burgholzer**])

## [2026.10.27]

### Distribution

- LLVM tag: `llvmorg-23.1.3`
- zstd version: `1.5.7`
- mold version: `2.42.1`

## [2026.10.06]

### Distribution

- LLVM tag: `llvmorg-23.1.2`
- zstd version: `1.5.7`
- mold version: `2.42.1`

### Added

- 📦 Provide assertion-free `_noassert.tar.zst` SDK assets alongside the
  existing assertion-enabled assets on all supported platforms ([#107])
  ([**@burgholzer**])

### Changed

- 🏁 Build Windows LLVM and lld with `clang-cl` ([#107]) ([**@burgholzer**])
- 🏁 Build Windows x86-64 binaries on the `windows-2025` runner ([#107])
  ([**@burgholzer**])
- 🐧 Update manylinux 2.28 build images to `2026.10.03-1` ([#107])
  ([**@burgholzer**])
- 🐧 Build Linux binaries on the `ubuntu-26.04` and `ubuntu-26.04-arm` runners
  ([#101]) ([**@denialhaag**])

## [2026.09.11]

### Distribution

- LLVM tag: `llvmorg-23.1.1`
- zstd version: `1.5.7`
- mold version: `2.42.1`

### Changed

- ⬆️ Update default mold version to 2.42.1 ([#97]) ([**@denialhaag**])

### Removed

- 🔥 Remove Windows Debug builds ([#93]) ([**@denialhaag**])

## [2026.08.31]

### Distribution

- LLVM tag: `llvmorg-23.1.0`
- zstd version: `1.5.7`
- mold version: `2.42.0`

### Changed

- 🍎 Build macOS binaries on the `macos-26` runner ([#87]) ([**@denialhaag**])
- ⬆️ Update default mold version to 2.42.0 ([#76]) ([**@denialhaag**])

### Removed

- 🍎 Stop distributing x86 macOS binaries ([#87]) ([**@denialhaag**])

### Fixed

- 🏁 Fix Windows Debug linker failures and packaging timeouts ([#88])
  ([**@denialhaag**])
- 🐛 Retain `libc` required to configure LLVM 23 ([#88]) ([**@denialhaag**])

## [2026.08.11]

### Distribution

- LLVM tag: `llvmorg-22.1.8`
- zstd version: `1.5.7`
- mold version: `2.41.0`

### Changed

- 🛠️ Build LLVM and MLIR without runtime type information (RTTI) ([#74])
  ([**@burgholzer**])

## [2026.07.13]

### Distribution

- LLVM tag: `llvmorg-22.1.8`
- zstd version: `1.5.7`
- mold version: `2.41.0`

## [2026.06.12]

### Distribution

- LLVM tag: `llvmorg-22.1.7`
- zstd version: `1.5.7`
- mold version: `2.41.0`

### Changed

- 🏁 Disable `LLVM_ENABLE_DIA_SDK` to ensure builds are compatible with Visual
  Studio 2022 and 2026 ([#57]) ([**@denialhaag**])

## [2026.06.10]

### Distribution

- LLVM tag: `llvmorg-22.1.7`
- zstd version: `1.5.7`
- mold version: `2.41.0`

## [2026.06.09]

### Distribution

- LLVM tag: `llvmorg-22.1.6`
- zstd version: `1.5.7`
- mold version: `2.41.0`

### Changed

- 🏁 Use `windows-2022` runner for building to ensure builds are compatible with
  Visual Studio 2022 and 2026 ([#55]) ([**@denialhaag**])

## [2026.05.18]

### Distribution

- LLVM tag: `llvmorg-22.1.5`
- zstd version: `1.5.7`
- mold version: `2.41.0`

## [2026.05.16]

### Distribution

- LLVM tag: `llvmorg-22.1.4`
- zstd version: `1.5.7`
- mold version: `2.41.0`

## [2026.05.13]

### Distribution

- LLVM commit: `8f264586d7521b0e305ca7bb78825aa3382ffef7`
  ([same as Xanadu's PennyLane Catalyst `v0.15.0`](https://github.com/PennyLaneAI/catalyst/blob/c1c082c9bde5bb56deeeb1c18dd34d6ce05318dd/doc/releases/changelog-0.15.0.md#L613-L614))
- zstd version: `1.5.7`
- mold version: `2.41.0`

## [2026.04.14]

### Distribution

- LLVM tag: `llvmorg-22.1.3`
- zstd version: `1.5.7`
- mold version: `2.41.0`

### Changed

- ⬆️ Update default mold version to 2.41.0 ([#40]) ([**@denialhaag**])

## [2026.03.29]

### Distribution

- LLVM tag: `llvmorg-22.1.2`
- zstd version: `1.5.7`
- mold version: `2.40.4`

## [2026.03.18]

### Distribution

- LLVM tag: `llvmorg-22.1.1`
- zstd version: `1.5.7`
- mold version: `2.40.4`

## [2026.03.09]

### Distribution

- LLVM tag: `llvmorg-22.1.0`
- zstd version: `1.5.7`
- mold version: `2.40.4`

### Added

- ✅ Add a small test suite to verify that the toolchain works as expected
  ([#30]) ([**@burgholzer**])
- 🐧 Distribute the `mold` linker as part of the toolchain ([#30])
  ([**@burgholzer**])
- 🏁 Distribute the `lld` linker as part of the toolchain ([#30])
  ([**@burgholzer**])

### Changed

- 🐧 Link Linux binaries with the `mold` linker ([#30]) ([**@burgholzer**])
- 🍎 Link with Apple's system linker on macOS ([#30]) ([**@burgholzer**])
- 🏁 Link with LLVM's `lld` linker on Windows ([#30]) ([**@burgholzer**])
- ♻️ Modularize the build scripts ([#30]) ([**@burgholzer**])

### Fixed

- 🏁 Re-enable Windows debug builds and embed debug information directly ([#30])
  ([**@burgholzer**])

## [2026.02.28]

### Distribution

- LLVM tag: `llvmorg-22.1.0`
- zstd version: `1.5.7`

### Removed

- 🔥 Remove Debug builds for Windows ([#28]) ([**@denialhaag**])

## [2026.01.13]

### Distribution

- LLVM commit: `113f01aa82d055410f22a9d03b3468fa68600589`
  ([same as Xanadu's PennyLane Catalyst `v0.14.0`](https://github.com/PennyLaneAI/catalyst/blob/7601be537f7e18fb880925743b6c13f429accb50/doc/releases/changelog-0.14.0.md#L516))
- zstd version: `1.5.7`

## [2026.01.08]

### Distribution

- LLVM tag: `llvmorg-21.1.8` (redistributed without zstd support)
- zstd version: `1.5.7`

### Fixed

- 🐛 Disable zstd support for the LLVM distribution again ([#13])
  ([**@burgholzer**])

## [2026.01.07]

> [!NOTE]
> This release has been removed due to another oversight in packaging `zstd`.
> The distribution of LLVM would still require the static `zstd` library to be
> available at CMake configuration time, but we never ship it. This has been
> fixed in the latest release by disabling zstd support for the LLVM
> distribution explicitly.

### Distribution

- LLVM tag: `llvmorg-21.1.8` (redistributed with statically linked `zstd`)
- zstd version: `1.5.7`

### Fixed

- 🐛 Ensure that `zstd` is statically linked on all platforms ([#11])
  ([**@burgholzer**])

### Changed

- 📦 Only distribute `zstd` once for Windows ([#11]) ([**@burgholzer**])
- 📦 Use `.tar.gz` instead of `.tar` for `zstd` binary archives on Linux and
  macOS to follow standard format conventions ([#11]) ([**@burgholzer**])

## [2026.01.05]

> [!NOTE]
> This release has been removed due to an oversight in packaging `zstd` that has
> subsequently been fixed.

### Distribution

- LLVM tag: `llvmorg-21.1.8` (redistributed based on the changes below)

### Added

- 📦 Package and upload `zstd` as a standalone asset for all platforms ([#4])
  ([**@burgholzer**])
- ✨🚸 Add Debug builds for Windows ([#4]) ([**@burgholzer**])

### Changed

- 📦 Build the `lld` linker on all platforms and use it as a linker for building
  LLVM ([#4]) ([**@burgholzer**])
- 📦 Build `zstd` from source on all platforms and use it for building LLVM and
  compressing the final archives ([#4]) ([**@burgholzer**])
- 📉 Optimize size of distributed toolchain by using more aggressive compression
  (`--long=30`) ([#4]) ([**@burgholzer**])

## [2025.12.23]

### Distribution

- LLVM commit: `f8cb7987c64dcffb72414a40560055cb717dbf74`
  ([same as Xanadu's PennyLane Catalyst `v0.13.0`](https://github.com/PennyLaneAI/catalyst/blob/afb608306603b6269e50f008f6215df89feb23c0/doc/releases/changelog-0.13.0.md?plain=1#L440))

## [2025.12.22]

_This is the initial release of the `portable-mlir-toolchain` project._

### Distribution

- LLVM tag: `llvmorg-21.1.8`

### Added

- 🚚 Move build setup from [munich-quantum-software/setup-mlir] ([#1])
  ([**@denialhaag**], [**@burgholzer**])

<!-- Version links -->

[unreleased]: https://github.com/munich-quantum-software/portable-mlir-toolchain/compare/2026.12.29...HEAD
[2026.12.29]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.12.29
[2026.12.21]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.12.21
[2026.12.07]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.12.07
[2026.11.25]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.11.25
[2026.10.28]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.10.28
[2026.10.27]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.10.27
[2026.10.06]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.10.06
[2026.09.11]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.09.11
[2026.08.31]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.08.31
[2026.08.11]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.08.11
[2026.07.13]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.07.13
[2026.06.12]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.06.12
[2026.06.10]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.06.10
[2026.06.09]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.06.09
[2026.05.18]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.05.18
[2026.05.16]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.05.16
[2026.05.13]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.05.13
[2026.04.14]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.04.14
[2026.03.29]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.03.29
[2026.03.18]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.03.18
[2026.03.09]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.03.09
[2026.02.28]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.02.28
[2026.01.13]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.01.13
[2026.01.08]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.01.08
[2026.01.07]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.01.07
[2026.01.05]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2026.01.05
[2025.12.23]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2025.12.23
[2025.12.22]: https://github.com/munich-quantum-software/portable-mlir-toolchain/releases/tag/2025.12.22

<!-- PR links -->

[#167]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/167
[#166]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/166
[#165]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/165
[#164]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/164
[#163]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/163
[#162]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/162
[#160]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/160
[#159]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/159
[#158]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/158
[#156]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/156
[#155]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/155
[#154]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/154
[#149]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/149
[#148]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/148
[#147]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/147
[#146]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/146
[#136]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/136
[#135]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/135
[#133]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/133
[#129]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/129
[#117]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/117
[#107]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/107
[#101]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/101
[#97]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/97
[#93]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/93
[#88]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/88
[#87]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/87
[#76]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/76
[#74]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/74
[#57]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/57
[#55]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/55
[#40]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/40
[#30]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/30
[#28]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/28
[#13]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/13
[#11]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/11
[#4]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/4
[#1]: https://github.com/munich-quantum-software/portable-mlir-toolchain/pull/1

<!-- Contributor -->

[**@burgholzer**]: https://github.com/burgholzer
[**@denialhaag**]: https://github.com/denialhaag
[**Renovate**]: https://github.com/apps/renovate

<!-- General links -->

[munich-quantum-software/setup-mlir]: https://github.com/munich-quantum-software/setup-mlir
[Keep a Changelog]: https://keepachangelog.com/en/1.1.0/
[Common Changelog]: https://common-changelog.org
