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

# Both entry points take SDK and zstd archives. Builds also take sources and mold.
parse_mlir_args() {
  local operation="$1" platform="$2" opt OPTIND=1
  shift 2
  local options=":z:a:b:" args="-z <zstd_archive_path> -a <mlir_archive_path>"
  if [[ "$operation" == build ]]; then
    options+="r:m:"
    args="-r <llvm_project_ref> -m <mold_archive_path> $args"
  fi
  if [[ "$platform" == macos ]]; then
    options+="n:"
    args+=" [-n <ninja_version>]"
    NINJA_VERSION="1.13.2"
  fi

  BUILD_TYPE="Release"
  while getopts "$options" opt; do
    case "$opt" in
      r) LLVM_PROJECT_REF="$OPTARG" ;;
      z) ZSTD_ARCHIVE_PATH="$OPTARG" ;;
      m) MOLD_ARCHIVE_PATH="$OPTARG" ;;
      a) MLIR_ARCHIVE_PATH="$OPTARG" ;;
      n) NINJA_VERSION="$OPTARG" ;;
      b) BUILD_TYPE="$OPTARG" ;;
      *) echo "Usage: $0 $args [-b <Release|Debug>]" >&2; exit 1 ;;
    esac
  done

  if [[ -z "${ZSTD_ARCHIVE_PATH:-}" || -z "${MLIR_ARCHIVE_PATH:-}" ]] ||
     [[ "$platform" == macos && -z "${NINJA_VERSION:-}" ]] ||
     [[ "$operation" == build && ( -z "${LLVM_PROJECT_REF:-}" || -z "${MOLD_ARCHIVE_PATH:-}" ) ]]; then
    echo "Usage: $0 $args [-b <Release|Debug>]" >&2
    exit 1
  fi
  if [[ "$BUILD_TYPE" != Release && "$BUILD_TYPE" != Debug ]]; then
    echo "Error: build type must be Release or Debug" >&2
    exit 1
  fi

  ZSTD_ARCHIVE_PATH="$(resolve_abs_path "$ZSTD_ARCHIVE_PATH")"
  MLIR_ARCHIVE_PATH="$(resolve_abs_path "$MLIR_ARCHIVE_PATH")"
  if [[ ! -f "$ZSTD_ARCHIVE_PATH" ]]; then
    echo "Error: zstd archive not found at $ZSTD_ARCHIVE_PATH" >&2
    exit 1
  fi
  if [[ "$operation" == build ]]; then
    MOLD_ARCHIVE_PATH="$(resolve_abs_path "$MOLD_ARCHIVE_PATH")"
    if [[ ! -f "$MOLD_ARCHIVE_PATH" ]]; then
      echo "Error: mold archive not found at $MOLD_ARCHIVE_PATH" >&2
      exit 1
    fi
    mkdir -p "$(dirname "$MLIR_ARCHIVE_PATH")"
  fi
}

# Keep a missing SDK linker from silently falling back to one on PATH.
use_sdk_mold() {
  local bin="$1/bin" linker=ld.mold
  if [[ "$OSTYPE" == darwin* ]]; then
    linker=ld64.mold
  fi
  if [[ ! -x "$bin/mold" || ! "$bin/$linker" -ef "$bin/mold" ]]; then
    echo "Error: missing $linker alias for $bin/mold" >&2
    exit 1
  fi
  export PATH="$bin:$PATH"
}

download_llvm_source() {
  local ref="$1" repo_dir="$2"
  local archive="$repo_dir.tar.gz"

  log_step "Downloading LLVM/MLIR source ($ref)"
  mkdir -p "$repo_dir"
  curl -fL --retry 5 --retry-delay 5 \
    "https://github.com/llvm/llvm-project/archive/$ref.tar.gz" -o "$archive"
  tar -xzf "$archive" --strip-components=1 -C "$repo_dir" \
    --exclude='clang' \
    --exclude='lldb' \
    --exclude='polly' \
    --exclude='flang' \
    --exclude='openmp' \
    --exclude='libclc' \
    --exclude='llvm/test' \
    --exclude='llvm/unittests' \
    --exclude='mlir/test' \
    --exclude='mlir/unittests'
  rm -f "$archive"
  log_done
}

# The caller owns a fresh workspace and supplies the platform CMake options.
build_mlir() {
  local workspace="$1" zstd_exe="$2" mold_archive="$3" mlir_archive="$4"
  shift 4
  local install_dir="$workspace/mlir-install" build_dir="$workspace/build-mlir"
  local repo_dir="$workspace/llvm-project" script_dir
  script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

  decompress_archive_to_dir "$mold_archive" "$install_dir" "$zstd_exe"
  use_sdk_mold "$install_dir"
  download_llvm_source "$LLVM_PROJECT_REF" "$repo_dir"

  # Release already builds optimized generators. Avoid a second host build with assertions enabled.
  if [[ "$BUILD_TYPE" == Debug ]]; then
    set -- "$@" -DLLVM_OPTIMIZED_TABLEGEN=ON
  fi
  log_step "CMake configure MLIR ($BUILD_TYPE)"
  cmake -C "$script_dir/../distribution.cmake" -S "$repo_dir/llvm" -B "$build_dir" -G Ninja \
    "$@" \
    -DCMAKE_BUILD_TYPE="$BUILD_TYPE" \
    -DCMAKE_INSTALL_PREFIX="$install_dir" \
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
    -DLLVM_ENABLE_WARNINGS=OFF \
    -DLLVM_ENABLE_ZSTD=OFF \
    -DLLVM_USE_LINKER=mold
  log_done

  log_step "Build and install MLIR (${BUILD_TYPE})"
  cmake --build "$build_dir" --target install-distribution --config "$BUILD_TYPE"
  log_done

  if [[ "$OSTYPE" == linux* ]]; then
    log_step "Installing the compiler-rt profile runtime"
    cmake -S "$repo_dir/runtimes" -B "$build_dir/profile" -G Ninja \
      -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$install_dir" \
      -DCMAKE_C_COMPILER_TARGET="$("$CC" -print-target-triple)" \
      -DLLVM_DIR="$build_dir/lib/cmake/llvm" -DLLVM_INCLUDE_TESTS=OFF \
      -DLLVM_ENABLE_RUNTIMES=compiler-rt -DCOMPILER_RT_DEFAULT_TARGET_ONLY=ON \
      -DCOMPILER_RT_BUILD_PROFILE_ROCM=OFF
    cmake --build "$build_dir/profile" --target install-profile
    log_done
  fi

  # Check disk headroom while the source, build and install trees still coexist.
  df -m "$workspace"
  rm -rf "$repo_dir" "$build_dir"

  if [[ "$BUILD_TYPE" == Release ]] && command -v strip >/dev/null 2>&1; then
    log_step "Stripping release binaries"
    if [[ "$OSTYPE" == darwin* ]]; then
      strip -x "$install_dir/bin/mold"
      local lib_dir="$install_dir/lib"
      if [[ -x "$install_dir/bin/llvm-config" ]]; then
        lib_dir="$("$install_dir/bin/llvm-config" --libdir)"
      elif [[ -d "$install_dir/lib64" && ! -d "$lib_dir" ]]; then
        lib_dir="$install_dir/lib64"
      fi
      find "$lib_dir" -name "*.a" -exec strip -S {} + 2>/dev/null || true
    else
      # Stripping ELF archives invalidates the .llvm_addrsig symbol references used by safe ICF.
      strip --strip-unneeded "$install_dir/bin/mold"
    fi
    find "$install_dir/bin" -type f -perm -111 ! -name mold -exec strip -S {} + 2>/dev/null || true
    log_done
  fi

  compress_dir_to_archive "$install_dir" "$mlir_archive" "$zstd_exe"
}
