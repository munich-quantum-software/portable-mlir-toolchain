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
# shellcheck source=./common.sh
source "$SCRIPT_DIR/common.sh"
# shellcheck source=../common/mold.sh
source "$SCRIPT_DIR/../common/mold.sh"

parse_mold_args "$@"
io_dir="$(mktemp -d)"
trap 'rm -rf "$io_dir"' EXIT
echo "$MOLD_VERSION" > "$io_dir/mold.version"
extract_zstd_executable "$ZSTD_ARCHIVE_PATH" "$io_dir" >/dev/null
run_manylinux_stage "build-mold" "$io_dir"
cp "$io_dir/mold.tar.zst" "$MOLD_ARCHIVE_PATH"
