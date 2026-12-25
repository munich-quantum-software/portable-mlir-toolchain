#!/bin/bash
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

# ---------------------------------------------------------------------------
# Shared logging helpers
# ---------------------------------------------------------------------------
_STEP_START=0
log_step() {
  local msg="$*"
  _STEP_START=$(date +%s)
  echo ""
  echo "════════════════════════════════════════════════════════════════"
  echo "  ▶  ${msg}"
  echo "     $(date '+%Y-%m-%d %H:%M:%S %Z')"
  echo "════════════════════════════════════════════════════════════════"
}
log_done() {
  local elapsed=$(( $(date +%s) - _STEP_START ))
  echo "────────────────────────────────────────────────────────────────"
  echo "  ✔  Done  ($(printf '%dm %02ds' $((elapsed/60)) $((elapsed%60))))"
  echo "────────────────────────────────────────────────────────────────"
  echo ""
}

resolve_abs_path() {
  local p="$1"
  case "$p" in
    /*) printf '%s\n' "$p" ;;
    *) printf '%s\n' "$PWD/$p" ;;
  esac
}

extract_zstd_executable() {
  local zstd_archive_path="$1"
  local destination_dir="$2"
  mkdir -p "$destination_dir"
  tar -xzf "$zstd_archive_path" -C "$destination_dir"
  chmod +x "$destination_dir/zstd"
  printf '%s\n' "$destination_dir/zstd"
}
# ---------------------------------------------------------------------------

compress_dir_to_archive() {
  local source_dir="$1"
  local archive_path="$2"
  local zstd_exe="$3"

  mkdir -p "$(dirname "$archive_path")"
  rm -f "$archive_path"

  local level="${ZSTD_COMPRESSION_LEVEL:-19}"
  log_step "Compressing $source_dir to $archive_path (zstd level $level)"
  tar -C "$source_dir" -cf - . | "$zstd_exe" "-$level" --long=31 --threads=0 -f -o "$archive_path" -
  log_done
}

decompress_archive_to_dir() {
  local archive_path="$1"
  local destination_dir="$2"
  local zstd_exe="$3"

  rm -rf "$destination_dir"
  mkdir -p "$destination_dir"

  log_step "Decompressing $archive_path"
  "$zstd_exe" -d --long=31 "$archive_path" -c | tar -xf - -C "$destination_dir"
  log_done
}
