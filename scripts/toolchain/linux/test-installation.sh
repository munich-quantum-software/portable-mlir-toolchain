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
  echo "Usage: $0 -z <zstd_archive_path> -a <mlir_archive_path> [-b <Release|Debug>]"
  exit 1
}

BUILD_TYPE="Release"
while getopts "z:a:b:" opt; do
  case "$opt" in
    z) ZSTD_ARCHIVE_PATH="$OPTARG" ;;
    a) MLIR_ARCHIVE_PATH="$OPTARG" ;;
    b) BUILD_TYPE="$OPTARG" ;;
    *) usage ;;
  esac
done

[[ -z "${ZSTD_ARCHIVE_PATH:-}" || -z "${MLIR_ARCHIVE_PATH:-}" ]] && usage
[[ "$BUILD_TYPE" != "Release" && "$BUILD_TYPE" != "Debug" ]] && { echo "Error: build type must be Release or Debug" >&2; exit 1; }

# shellcheck source=./common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"

if [[ "${PMT_IN_CONTAINER:-0}" != 1 ]]; then
  io_dir=$(mktemp -d)
  trap 'rm -rf "$io_dir"' EXIT
  cp "$ZSTD_ARCHIVE_PATH" "$io_dir/zstd.tar.gz"
  cp "$MLIR_ARCHIVE_PATH" "$io_dir/mlir.tar.zst"
  run_manylinux_stage test-installation "$io_dir" "" "$BUILD_TYPE"
  exit
fi

echo "Testing installation from ${MLIR_ARCHIVE_PATH}..."

TEST_ZSTD_DIR=$(mktemp -d)
TEST_MLIR_DIR=$(mktemp -d)
TEST_BUILD_DIR=$(mktemp -d)
trap 'rm -rf "$TEST_ZSTD_DIR" "$TEST_MLIR_DIR" "$TEST_BUILD_DIR"' EXIT

extract_zstd_executable "$ZSTD_ARCHIVE_PATH" "$TEST_ZSTD_DIR" >/dev/null
ZSTD_EXE_PATH="$TEST_ZSTD_DIR/zstd"

log_step "Extracting MLIR archive"
"$ZSTD_EXE_PATH" -d --long=31 "$MLIR_ARCHIVE_PATH" -c | tar -xf - -C "$TEST_MLIR_DIR"
log_done

log_step "Verifying key binaries"
export PATH="$TEST_MLIR_DIR/bin:$PATH"
mlir-opt --version
mlir-translate --version
log_done

log_step "Linking a C program through the mold wrapper"
mold_version="$("$TEST_MLIR_DIR/bin/mold" --version)"
printf 'int main(void) { return 0; }\n' |
  "$TEST_MLIR_DIR/bin/mold" -run gcc -x c - -o "$TEST_BUILD_DIR/wrapper-smoke"
llvm-readelf -p .comment "$TEST_BUILD_DIR/wrapper-smoke" | grep -F "$mold_version"
"$TEST_BUILD_DIR/wrapper-smoke"
log_done

log_step "Linking LLVM bitcode with the installed mold plugin"
printf 'define i32 @main() { ret i32 0 }\n' |
  opt -mtriple="$(llvm-config --host-target)" -module-summary -o "$TEST_BUILD_DIR/main.bc"
gcc -fno-use-linker-plugin -fuse-ld=mold "-Wl,-plugin,$(llvm-config --libdir)/LLVMgold.so" \
  "$TEST_BUILD_DIR/main.bc" -o "$TEST_BUILD_DIR/lto-smoke"
"$TEST_BUILD_DIR/lto-smoke"
log_done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../../.." && pwd)"
INTEGRATION_SRC="$REPO_ROOT/tests/integration"

if [[ ! -d "$INTEGRATION_SRC" ]]; then
  echo "Error: integration test sources not found at $INTEGRATION_SRC" >&2
  exit 1
fi

log_step "CMake configure - integration test"
cmake -G Ninja \
  -S "$INTEGRATION_SRC" \
  -B "$TEST_BUILD_DIR" \
  -DCMAKE_BUILD_TYPE="$BUILD_TYPE" \
  -DEXPECTED_LLVM_ASSERTIONS="${LLVM_ENABLE_ASSERTIONS:-ON}" \
  "-DCMAKE_PREFIX_PATH=$TEST_MLIR_DIR" \
  -DLLVM_USE_LINKER=mold
log_done

log_step "CMake build - integration test"
cmake --build "$TEST_BUILD_DIR"
log_done

log_step "Running integration test binary"
"$TEST_BUILD_DIR/hello_mlir"
log_done

echo "Integration test passed!"
