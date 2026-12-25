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

# shellcheck source=../common/utils.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/../common/utils.sh"

export MACOSX_DEPLOYMENT_TARGET=13.3

case "$(uname -m)" in
  arm64|aarch64) ;;
  *)
    echo "Error: macOS requires Apple Silicon (arm64)." >&2
    exit 1
    ;;
esac

ensure_ninja() {
  local version="${1:-1.13.2}"
  export PATH="$HOME/.local/bin:$PATH"

  if command -v ninja >/dev/null 2>&1; then
    local current
    current="$(ninja --version 2>/dev/null || true)"
    if [[ "$current" == "$version" ]]; then
      return
    fi
  fi

  log_step "Installing build tools (Ninja ${version})"
  uv tool install "ninja==${version}"
  log_done
}
