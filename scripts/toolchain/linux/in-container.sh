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

# Build one stage in an invocation-owned workspace; exchange artifacts through IO_DIR.

set -euo pipefail

: "${STAGE:?STAGE not set}"
: "${IO_DIR:?IO_DIR not set}"
: "${BUILD_WORKSPACE:=/build}"

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
# shellcheck source=../common/utils.sh
source "$SCRIPT_DIR/../common/utils.sh"
# shellcheck source=../common/mold.sh
source "$SCRIPT_DIR/../common/mold.sh"
# shellcheck source=../common/mlir.sh
source "$SCRIPT_DIR/../common/mlir.sh"

ZSTD_VERSION="${ZSTD_VERSION:-$(cat "$IO_DIR/zstd.version" 2>/dev/null || echo 1.6.0)}"
MOLD_VERSION="${MOLD_VERSION:-$(cat "$IO_DIR/mold.version" 2>/dev/null || echo "$DEFAULT_MOLD_VERSION")}"
BUILD_TYPE="${BUILD_TYPE:-Release}"

mkdir -p "$BUILD_WORKSPACE" "$IO_DIR"
cd "$BUILD_WORKSPACE"

if [[ "$STAGE" != build-mold ]]; then
  NINJA_VERSION="${NINJA_VERSION:-1.13.2}"
  log_step "Installing build tools (Ninja ${NINJA_VERSION})"
  uv tool install "ninja==${NINJA_VERSION}"
  export PATH="$HOME/.local/bin:$PATH"
  log_done
fi

UNAME_ARCH="$(uname -m)"
if [[ "$UNAME_ARCH" == "x86_64" ]]; then
  HOST_TARGET="X86"
elif [[ "$UNAME_ARCH" == "aarch64" || "$UNAME_ARCH" == "arm64" ]]; then
  HOST_TARGET="AArch64"
else
  echo "Error: Unsupported architecture: ${UNAME_ARCH}." >&2
  exit 1
fi

build_zstd() {
  local zstd_dir="zstd-${ZSTD_VERSION}"
  local zstd_tarball="zstd-${ZSTD_VERSION}.tar.gz"
  local zstd_checksum_file="${zstd_tarball}.sha256"

  log_step "Building zstd v${ZSTD_VERSION}"
  rm -rf "$zstd_dir" "$zstd_tarball" "$zstd_checksum_file"

  curl -fL --retry 5 --retry-delay 5 \
    "https://github.com/meta/zstd/releases/download/v${ZSTD_VERSION}/${zstd_tarball}" \
    -o "$zstd_tarball"
  curl -fL --retry 5 --retry-delay 5 \
    "https://github.com/meta/zstd/releases/download/v${ZSTD_VERSION}/${zstd_checksum_file}" \
    -o "$zstd_checksum_file"

  if ! sha256sum -c "$zstd_checksum_file" > /dev/null 2>&1; then
    echo "Error: zstd checksum verification failed" >&2
    exit 1
  fi

  tar -xzf "$zstd_tarball"

  local install_prefix="$BUILD_WORKSPACE/zstd-install"
  rm -rf "$install_prefix"

  cmake -S "$zstd_dir/build/cmake" -B "$zstd_dir/build_cmake" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX="$install_prefix" \
    -DZSTD_BUILD_STATIC=ON \
    -DZSTD_BUILD_SHARED=OFF

  cmake --build "$zstd_dir/build_cmake" --target install --config Release

  cp "$install_prefix/bin/zstd" "$IO_DIR/zstd"
  chmod +x "$IO_DIR/zstd"

  rm -rf "$zstd_dir" "$zstd_tarball" "$zstd_checksum_file" "$install_prefix"
  log_done
}

case "$STAGE" in
  test-installation)
    bash "$SCRIPT_DIR/../common/test-installation.sh" \
      "$IO_DIR/zstd.tar.gz" "$IO_DIR/mlir.tar.zst" "$BUILD_TYPE"
    ;;
  build-zstd)
    build_zstd
    ;;
  build-mold)
    # Bootstrap rustup inside manylinux to keep the SDK's glibc baseline.
    curl -fL --retry 5 --retry-delay 5 https://sh.rustup.rs -o "$BUILD_WORKSPACE/rustup.sh"
    bash "$BUILD_WORKSPACE/rustup.sh" -y --default-toolchain none --no-modify-path

    export PATH="$HOME/.cargo/bin:$PATH"
    export RUSTFLAGS="-C linker=$CC"

    build_mold "$MOLD_VERSION" "$BUILD_WORKSPACE" "$IO_DIR/zstd" "$IO_DIR/mold.tar.zst"
    ;;
  build-mlir)
    : "${LLVM_PROJECT_REF:?LLVM_PROJECT_REF not set}"

    build_mlir "$BUILD_WORKSPACE" "$IO_DIR/zstd" "$IO_DIR/mold.tar.zst" "$IO_DIR/mlir.tar.zst" \
      -DCMAKE_EXE_LINKER_FLAGS_RELEASE="-Wl,--icf=safe" \
      -DLLVM_TARGETS_TO_BUILD="$HOST_TARGET" \
      -DLLVM_BINUTILS_INCDIR="$DEVTOOLSET_ROOTPATH/usr/include"
    ;;
  *)
    echo "Error: unsupported STAGE '$STAGE'" >&2
    exit 1
    ;;
esac
