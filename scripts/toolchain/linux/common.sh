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

manylinux_image_for_host() {
  local arch
  arch="$(uname -m)"
  if [[ "$arch" == "aarch64" || "$arch" == "arm64" ]]; then
    echo "quay.io/pypa/manylinux_2_28_aarch64:2026.11.21-1"
  else
    echo "quay.io/pypa/manylinux_2_28_x86_64:2026.11.21-1"
  fi
}

repo_root_from_script_dir() {
  local script_dir="$1"
  (cd "$script_dir/../../.." && pwd)
}

run_manylinux_stage() (
  local stage="$1"
  local tmp_dir="$2"
  local llvm_project_ref="${3:-}"
  local build_type="${4:-Release}"

  local script_dir root_dir in_container_script base_image
  script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[1]}")" &>/dev/null && pwd)"
  root_dir="$(repo_root_from_script_dir "$script_dir")"
  in_container_script="/work${script_dir#"${root_dir}"}/in-container.sh"
  base_image="$(manylinux_image_for_host)"

  mkdir -p "$tmp_dir"

  local env_args=(
    -e STAGE="$stage"
    -e IO_DIR=/io
    -e BUILD_WORKSPACE=/build
    -e CMAKE_BUILD_PARALLEL_LEVEL="${CMAKE_BUILD_PARALLEL_LEVEL:-4}"
    -e BUILD_TYPE="$build_type"
    -e LLVM_ENABLE_ASSERTIONS="${LLVM_ENABLE_ASSERTIONS:-ON}"
    -e ZSTD_COMPRESSION_LEVEL="${ZSTD_COMPRESSION_LEVEL:-19}"
  )

  if [[ -n "$llvm_project_ref" ]]; then
    env_args+=( -e LLVM_PROJECT_REF="$llvm_project_ref" )
  fi

  # Hosted runners may quota /tmp; keep large builds on their designated work disk.
  local workspace_parent="${HOST_BUILD_WORKSPACE:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}}"
  mkdir -p "$workspace_parent"
  local host_build_workspace
  host_build_workspace="$(mktemp -d "$workspace_parent/pmt.XXXXXX")"
  trap 'rm -rf "$host_build_workspace"' EXIT

  docker run --rm \
    -v "$root_dir":/work:ro \
    -v "$tmp_dir":/io:rw \
    -v "$host_build_workspace":/build:rw \
    "${env_args[@]}" \
    "$base_image" \
    bash -euc '
      if [[ "$STAGE" == build-* ]]; then
        manylinux-install-clang -v 23.1.6.0 -c f2f15b723880761ec9c852dc8a46f0de6244b99e59fc632ae998a88fb5ddfeed
        export CC=/opt/clang/bin/clang CXX=/opt/clang/bin/clang++
      fi
      if [[ "$STAGE" == build-mlir ]]; then
        dnf -y install gcc-toolset-14-binutils-devel
      fi
      export HOME=/build/home
      exec setpriv --reuid="$1" --regid="$2" --clear-groups bash "$3"
    ' -- "$(id -u)" "$(id -g)" "$in_container_script"
)
