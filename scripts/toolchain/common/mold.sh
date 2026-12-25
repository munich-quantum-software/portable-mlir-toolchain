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

DEFAULT_MOLD_VERSION="3.1.0"
DEFAULT_MOLD_SHA256="316190e9f5cb3d022f530fd745da2f969d6fcbdc922c7fbd25416f0e608fb399"

mold_usage() {
  echo "Usage: $0 -z <zstd_archive_path> -a <mold_archive_path> [-v <mold_version>]" >&2
  exit 1
}

parse_mold_args() {
  local opt OPTIND=1
  MOLD_VERSION="$DEFAULT_MOLD_VERSION"
  while getopts ":z:a:v:" opt; do
    case "$opt" in
      z) ZSTD_ARCHIVE_PATH="$OPTARG" ;;
      a) MOLD_ARCHIVE_PATH="$OPTARG" ;;
      v) MOLD_VERSION="$OPTARG" ;;
      *) mold_usage ;;
    esac
  done

  [[ -z "$MOLD_VERSION" || -z "${ZSTD_ARCHIVE_PATH:-}" || -z "${MOLD_ARCHIVE_PATH:-}" ]] && mold_usage
  ZSTD_ARCHIVE_PATH="$(resolve_abs_path "$ZSTD_ARCHIVE_PATH")"
  MOLD_ARCHIVE_PATH="$(resolve_abs_path "$MOLD_ARCHIVE_PATH")"
  mkdir -p "$(dirname "$MOLD_ARCHIVE_PATH")"
}

build_mold() {
  local version="$1" workspace="$2" zstd_exe="$3" archive="$4"
  local tarball="$workspace/mold.tar.gz" install_dir="$workspace/mold-install"
  local rust_version="1.100.0"

  [[ -x "$zstd_exe" ]] || { echo "Error: missing zstd executable artifact" >&2; exit 1; }
  log_step "Building mold v${version}"
  curl -fL --retry 5 --retry-delay 5 \
    "https://github.com/rui314/mold/archive/refs/tags/v${version}.tar.gz" -o "$tarball"
  if [[ "$version" == "$DEFAULT_MOLD_VERSION" ]]; then
    local checksum=(sha256sum)
    if ! command -v sha256sum >/dev/null 2>&1; then
      checksum=(shasum -a 256)
    fi
    printf '%s  %s\n' "$DEFAULT_MOLD_SHA256" "$tarball" | "${checksum[@]}" -c -
  fi
  tar -xzf "$tarball" -C "$workspace"

  rustup toolchain install "$rust_version" --profile minimal --no-self-update
  (
    cd "$workspace/mold-$version" || exit 1
    rustup run "$rust_version" cargo build --release --locked --bin mold -j "${CMAKE_BUILD_PARALLEL_LEVEL:-4}"
    PREFIX="$install_dir" ./install-mold.sh
  )
  log_done

  compress_dir_to_archive "$install_dir" "$archive" "$zstd_exe"
}
