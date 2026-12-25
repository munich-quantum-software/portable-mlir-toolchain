#!/usr/bin/env bash
# Copyright (c) 2025 - 2026 Munich Quantum Software Company GmbH
# Copyright (c) 2025 - 2026 Chair for Design Automation, TUM
# All rights reserved.
#
# Licensed under the Apache License v2.0 with LLVM Exceptions (the "License"); you
# may not use this file except in compliance with the License. You may obtain a
# copy of the License at https://llvm.org/LICENSE.txt
#
# Unless required by applicable law or agreed to in writing, software distributed
# under the License is distributed on an "AS IS" BASIS, WITHOUT WARRANTIES OR
# CONDITIONS OF ANY KIND, either express or implied. See the License for the
# specific language governing permissions and limitations under the License.
#
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception

set -euo pipefail

usage() {
  echo "Usage: $0 -r <llvm_project_ref> -z <zstd_archive_path> -m <mold_archive_path> -a <mlir_archive_path> [-n <ninja_version>] [-b <Release|Debug>]"
  exit 1
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
# shellcheck source=./common.sh
source "$SCRIPT_DIR/common.sh"

NINJA_VERSION="1.13.2"
BUILD_TYPE="Release"
while getopts ":r:z:m:a:n:b:" opt; do
  case "$opt" in
    r) LLVM_PROJECT_REF="$OPTARG" ;;
    z) ZSTD_ARCHIVE_PATH="$OPTARG" ;;
    m) MOLD_ARCHIVE_PATH="$OPTARG" ;;
    a) MLIR_ARCHIVE_PATH="$OPTARG" ;;
    n) NINJA_VERSION="$OPTARG" ;;
    b) BUILD_TYPE="$OPTARG" ;;
    *) usage ;;
  esac
done

[[ -z "${LLVM_PROJECT_REF:-}" || -z "${ZSTD_ARCHIVE_PATH:-}" || -z "${MOLD_ARCHIVE_PATH:-}" || -z "${MLIR_ARCHIVE_PATH:-}" ]] && usage
[[ "$BUILD_TYPE" != "Release" && "$BUILD_TYPE" != "Debug" ]] && { echo "Error: build type must be Release or Debug" >&2; exit 1; }

ZSTD_ARCHIVE_PATH="$(resolve_abs_path "$ZSTD_ARCHIVE_PATH")"
MOLD_ARCHIVE_PATH="$(resolve_abs_path "$MOLD_ARCHIVE_PATH")"
MLIR_ARCHIVE_PATH="$(resolve_abs_path "$MLIR_ARCHIVE_PATH")"

if [[ ! -f "$ZSTD_ARCHIVE_PATH" ]]; then
  echo "Error: zstd archive not found at $ZSTD_ARCHIVE_PATH" >&2
  exit 1
fi
if [[ ! -f "$MOLD_ARCHIVE_PATH" ]]; then
  echo "Error: mold archive not found at $MOLD_ARCHIVE_PATH" >&2
  exit 1
fi

ensure_ninja "$NINJA_VERSION"

tmp_dir="$(mktemp -d)"
repo_dir="$tmp_dir/llvm-project"
build_dir="$tmp_dir/build-mlir"
install_dir="$tmp_dir/mlir-install"
zstd_dir="$tmp_dir/zstd-bin"

cleanup() {
  rm -rf "$tmp_dir"
}
trap cleanup EXIT

log_step "Extracting zstd executable"
extract_zstd_executable "$ZSTD_ARCHIVE_PATH" "$zstd_dir" >/dev/null
ZSTD_EXE_PATH="$zstd_dir/zstd"
log_done

# Link with the same mold installation that ships in the SDK.
decompress_archive_to_dir "$MOLD_ARCHIVE_PATH" "$install_dir" "$ZSTD_EXE_PATH"
[[ -x "$install_dir/bin/ld64.mold" ]] || { echo "Error: missing ld64.mold" >&2; exit 1; }
export PATH="$install_dir/bin:$PATH"

initialize_llvm_source_tree "$LLVM_PROJECT_REF" "$repo_dir"

log_step "CMake configure MLIR (${BUILD_TYPE})"
cmake -C "$SCRIPT_DIR/../distribution.cmake" -S "$repo_dir/llvm" -B "$build_dir" -G Ninja \
  -DCMAKE_C_COMPILER="$(xcrun --find clang)" \
  -DCMAKE_CXX_COMPILER="$(xcrun --find clang++)" \
  -DCMAKE_BUILD_TYPE="$BUILD_TYPE" \
  -DCMAKE_INSTALL_PREFIX="$install_dir" \
  -DCMAKE_OSX_DEPLOYMENT_TARGET="$MACOSX_DEPLOYMENT_TARGET" \
  -DLLVM_TARGETS_TO_BUILD=AArch64 \
  -DLLVM_ENABLE_PROJECTS=mlir \
  -DLLVM_BUILD_EXAMPLES=OFF \
  -DLLVM_INCLUDE_EXAMPLES=OFF \
  -DLLVM_BUILD_TESTS=OFF \
  -DLLVM_INCLUDE_TESTS=OFF \
  -DLLVM_INCLUDE_BENCHMARKS=OFF \
  -DLLVM_ENABLE_ASSERTIONS="${LLVM_ENABLE_ASSERTIONS:-ON}" \
  -DLLVM_ENABLE_EH=OFF \
  -DLLVM_ENABLE_RTTI=OFF \
  -DLLVM_ENABLE_LTO=OFF \
  -DLLVM_ENABLE_LIBXML2=OFF \
  -DLLVM_ENABLE_LIBEDIT=OFF \
  -DLLVM_ENABLE_LIBPFM=OFF \
  -DLLVM_INSTALL_UTILS=ON \
  -DLLVM_OPTIMIZED_TABLEGEN=ON \
  -DLLVM_ENABLE_WARNINGS=OFF \
  -DLLVM_ENABLE_ZSTD=OFF \
  -DLLVM_USE_LINKER=mold
log_done

log_step "Build and install MLIR (${BUILD_TYPE})"
cmake --build "$build_dir" --target install-distribution --config "$BUILD_TYPE"
log_done

log_step "Stripping release binaries"
if [[ "$BUILD_TYPE" == "Release" ]] && command -v strip >/dev/null 2>&1; then
  strip -x "$install_dir/bin/mold"
  find "$install_dir/bin" -type f -perm -111 ! -name mold -exec strip -S {} + 2>/dev/null || true
  find "$install_dir/lib" -name "*.a" -exec strip -S {} + 2>/dev/null || true
fi
log_done

compress_dir_to_archive "$install_dir" "$MLIR_ARCHIVE_PATH" "$ZSTD_EXE_PATH"
