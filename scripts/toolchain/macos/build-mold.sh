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
  echo "Usage: $0 -z <zstd_archive_path> -a <mold_archive_path> [-v <mold_version>]"
  exit 1
}

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" &>/dev/null && pwd)"
# shellcheck source=./common.sh
source "$SCRIPT_DIR/common.sh"

DEFAULT_MOLD_VERSION="3.1.0"
DEFAULT_MOLD_SHA256="316190e9f5cb3d022f530fd745da2f969d6fcbdc922c7fbd25416f0e608fb399"
MOLD_VERSION="$DEFAULT_MOLD_VERSION"
RUST_VERSION="1.100.0"
while getopts ":z:a:v:" opt; do
  case "$opt" in
    z) ZSTD_ARCHIVE_PATH="$OPTARG" ;;
    a) MOLD_ARCHIVE_PATH="$OPTARG" ;;
    v) MOLD_VERSION="$OPTARG" ;;
    *) usage ;;
  esac
done

[[ -z "${ZSTD_ARCHIVE_PATH:-}" || -z "${MOLD_ARCHIVE_PATH:-}" ]] && usage

ZSTD_ARCHIVE_PATH="$(resolve_abs_path "$ZSTD_ARCHIVE_PATH")"
MOLD_ARCHIVE_PATH="$(resolve_abs_path "$MOLD_ARCHIVE_PATH")"

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
install_dir="$tmp_dir/install"
mold_tarball="$tmp_dir/mold.tar.gz"
extract_zstd_executable "$ZSTD_ARCHIVE_PATH" "$tmp_dir/zstd-bin" >/dev/null

log_step "Building mold v${MOLD_VERSION}"
curl -fL --retry 5 --retry-delay 5 \
  "https://github.com/rui314/mold/archive/refs/tags/v${MOLD_VERSION}.tar.gz" -o "$mold_tarball"
if [[ "$MOLD_VERSION" == "$DEFAULT_MOLD_VERSION" ]]; then
  printf '%s  %s\n' "$DEFAULT_MOLD_SHA256" "$mold_tarball" | shasum -a 256 -c -
fi
tar -xzf "$mold_tarball" -C "$tmp_dir"

rustup toolchain install "$RUST_VERSION" --profile minimal --no-self-update
(
  cd "$tmp_dir/mold-$MOLD_VERSION"
  rustup run "$RUST_VERSION" cargo build --release --locked --bin mold -j "${CMAKE_BUILD_PARALLEL_LEVEL:-4}"
  PREFIX="$install_dir" ./install-mold.sh
)
log_done

compress_dir_to_archive "$install_dir" "$MOLD_ARCHIVE_PATH" "$tmp_dir/zstd-bin/zstd"
