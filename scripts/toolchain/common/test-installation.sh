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

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
# shellcheck source=./utils.sh
source "$SCRIPT_DIR/utils.sh"
# shellcheck source=./mlir.sh
source "$SCRIPT_DIR/mlir.sh"

ZSTD_ARCHIVE_PATH="$1"
MLIR_ARCHIVE_PATH="$2"
BUILD_TYPE="$3"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
TEST_MLIR_DIR="$tmp_dir/sdk"
TEST_BUILD_DIR="$tmp_dir/build"
ZSTD_EXE_PATH="$tmp_dir/zstd-bin/zstd"

mkdir -p "$TEST_BUILD_DIR"
extract_zstd_executable "$ZSTD_ARCHIVE_PATH" "$tmp_dir/zstd-bin" >/dev/null
decompress_archive_to_dir "$MLIR_ARCHIVE_PATH" "$TEST_MLIR_DIR" "$ZSTD_EXE_PATH"

log_step "Verifying key binaries"
use_sdk_mold "$TEST_MLIR_DIR"
mold_version="$("$TEST_MLIR_DIR/bin/mold" --version)"
echo "$mold_version"
mlir-opt --version
mlir-translate --version
log_done

check_mold_linked() {
  local binary="$1"
  if [[ "$OSTYPE" == darwin* ]]; then
    # mold records tool ID 54321 in the Mach-O LC_BUILD_VERSION command.
    xcrun otool -l "$binary" | grep -F 'tool 54321'
  else
    llvm-readelf -p .comment "$binary" | grep -F "$mold_version"
  fi || { echo "Error: $binary was not linked with mold" >&2; exit 1; }
}

if [[ "$OSTYPE" == darwin* ]]; then
  log_step "Checking macOS deployment metadata"
  # otool emits version/minos for both LC_VERSION_MIN_MACOSX and LC_BUILD_VERSION.
  for binary in "$ZSTD_EXE_PATH" "$TEST_MLIR_DIR/bin/mold" "$TEST_MLIR_DIR/bin/mlir-opt" "$TEST_MLIR_DIR/lib/libMLIRIR.a"; do
    echo "Checking deployment target: $binary"
    xcrun otool -l "$binary" | awk -v target="$MACOSX_DEPLOYMENT_TARGET" \
      -f "$SCRIPT_DIR/../macos/check-deployment-target.awk"
  done
  log_done
else
  log_step "Checking address-significance tables for safe identical code folding"
  # The Lk column must point to a symbol table. Stripping the archive resets it to zero.
  llvm-readelf -SW "$(llvm-config --libdir)/libLLVMSupport.a" |
    awk '/ LLVM_ADDRSIG / { found = 1; if ($(NF - 2) == 0) broken = 1 }
         END { exit !found || broken }'
  log_done

  log_step "Linking a C program through the mold wrapper"
  printf 'int main(void) { return 0; }\n' |
    "$TEST_MLIR_DIR/bin/mold" -run gcc -x c - -o "$TEST_BUILD_DIR/wrapper-smoke"
  check_mold_linked "$TEST_BUILD_DIR/wrapper-smoke"
  "$TEST_BUILD_DIR/wrapper-smoke"
  log_done

  log_step "Profiling LLVM bitcode with mold and compiler-rt"
  printf 'define i32 @main() { ret i32 0 }\n' |
    opt -mtriple="$(llvm-config --host-target)" -o "$TEST_BUILD_DIR/main.bc"
  opt -O2 -pgo-kind=pgo-instr-gen-pipeline -pgo-temporal-instrumentation -module-summary \
    "$TEST_BUILD_DIR/main.bc" -o "$TEST_BUILD_DIR/profile.bc"
  gcc -fno-use-linker-plugin -fuse-ld=mold "-Wl,-plugin,$(llvm-config --libdir)/LLVMgold.so" \
    -Wl,-u,__llvm_profile_runtime "$TEST_BUILD_DIR/profile.bc" "$TEST_MLIR_DIR"/lib/linux/libclang_rt.profile-*.a \
    -o "$TEST_BUILD_DIR/profile"
  check_mold_linked "$TEST_BUILD_DIR/profile"
  LLVM_PROFILE_FILE="$TEST_BUILD_DIR/main.profraw" "$TEST_BUILD_DIR/profile"
  profile="$TEST_BUILD_DIR/main.profdata"
  llvm-profdata merge "$TEST_BUILD_DIR/main.profraw" -o "$profile"
  log_done

  log_step "Using the profile for optimization and LLD startup ordering"
  "$TEST_MLIR_DIR/bin/ld.lld" --version
  opt -O2 -pgo-kind=pgo-instr-use-pipeline -profile-file="$profile" -module-summary \
    "$TEST_BUILD_DIR/main.bc" -o "$TEST_BUILD_DIR/optimized.bc"
  llvm-dis "$TEST_BUILD_DIR/optimized.bc" -o - | grep -F '!"function_entry_count", i64 1}'
  gcc -B"$TEST_MLIR_DIR/bin" -fno-use-linker-plugin -fuse-ld=lld \
    "-Wl,--irpgo-profile=$profile,--bp-startup-sort=function,--bp-compression-sort-section=.text*" \
    "$TEST_BUILD_DIR/optimized.bc" -o "$TEST_BUILD_DIR/optimized"
  "$TEST_BUILD_DIR/optimized"
  log_done
fi

INTEGRATION_SRC="$SCRIPT_DIR/../../../tests/integration"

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

log_step "Checking that mold linked mlir-opt and the integration test"
check_mold_linked "$TEST_MLIR_DIR/bin/mlir-opt"
check_mold_linked "$TEST_BUILD_DIR/hello_mlir"
log_done

log_step "Running integration test binary"
"$TEST_BUILD_DIR/hello_mlir"
log_done

echo "Integration test passed!"
