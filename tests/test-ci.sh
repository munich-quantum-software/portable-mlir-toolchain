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

set -euo pipefail
cd "$(dirname "$0")/.."
check_paths() {
  local expected="$1"
  shift
  local actual
  actual=$(printf '%s\0' "$@" | bash scripts/ci/changed-platforms.sh)
  [[ "$actual" == "$expected" ]] || { echo "Wrong platform selection: $actual" >&2; exit 1; }
}
all=$'run-linux=true\nrun-macos=true\nwindows-build=mlir'
check_paths "$all" scripts/toolchain/distribution.cmake
check_paths "$all" tests/integration/main.cpp
check_paths "$all" .github/workflows/build-portable-mlir-toolchain.yml
for path in scripts/toolchain/common/{utils,mold,mlir,test-installation}.sh .github/workflows/build-mold.yml; do
  check_paths $'run-linux=true\nrun-macos=true\nwindows-build=none' "$path"
done
check_paths $'run-linux=true\nrun-macos=false\nwindows-build=none' .github/workflows/build-mlir-linux-runner.yml
check_paths $'run-linux=false\nrun-macos=true\nwindows-build=mlir' scripts/toolchain/macos/deleted.sh scripts/toolchain/windows/new.ps1 tests/test-windows.ps1
check_paths $'run-linux=false\nrun-macos=false\nwindows-build=none' README.md tests/test-ci.sh scripts/ci/changed-platforms.sh scripts/ci/check-release-tag.sh
check_paths $'run-linux=false\nrun-macos=false\nwindows-build=zstd' tests/test-windows.ps1

# Exercise deletion and rename enumeration with a real Git diff.
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
mkdir -p "$tmp/scripts/toolchain/linux"
touch "$tmp/scripts/toolchain/linux/old.sh"
git -C "$tmp" add .
# Compare index/tree objects without creating an unsigned test commit.
tree=$(git -C "$tmp" write-tree)
rm "$tmp/scripts/toolchain/linux/old.sh"
git -C "$tmp" add -u
[[ "$(git -C "$tmp" diff --cached --no-renames --name-only -z "$tree" | bash scripts/ci/changed-platforms.sh)" == $'run-linux=true\nrun-macos=false\nwindows-build=none' ]]

# Check the release tag against the same tag namespace as the workflow checkout.
check_tag="$PWD/scripts/ci/check-release-tag.sh"
(
  cd "$tmp"
  export RELEASE_TAG=2026.12.07
  bash "$check_tag"
  git update-ref "refs/tags/$RELEASE_TAG" "$tree"
  if bash "$check_tag"; then echo 'Accepted an existing tag' >&2; exit 1; fi
  if RELEASE_TAG=main bash "$check_tag"; then echo 'Accepted a non-date tag' >&2; exit 1; fi
)

# Stub GitHub for LLVM ref resolution.
mkdir "$tmp/bin"
cat > "$tmp/bin/gh" <<'STUB'
#!/bin/bash
[[ "$2" == repos/llvm/llvm-project/commits/* ]] || exit 1
echo "$LLVM_SHA"
STUB
chmod +x "$tmp/bin/gh"
export PATH="$tmp/bin:$PATH"
export LLVM_SHA=1234567890abcdef1234567890abcdef12345678
for ref in main 1234567 123.4.5 llvmorg-23.1.4-rc1; do
  [[ "$(bash scripts/ci/resolve-llvm-ref.sh "$ref")" == "$(printf 'sha=%s\narchive-ref=%s' "$LLVM_SHA" "$LLVM_SHA")" ]]
done
[[ "$(bash scripts/ci/resolve-llvm-ref.sh llvmorg-23.1.4)" == "$(printf 'sha=%s\narchive-ref=llvmorg-23.1.4' "$LLVM_SHA")" ]]

# Exercise the Linux wrapper without a Docker daemon, including a failed stage.
cat > "$tmp/bin/docker" <<'DOCKER'
#!/bin/bash
set -euo pipefail
[[ " $* " != *' --privileged '* && " $* " == *':/work:ro '* ]]
[[ "$*" == *'setpriv --reuid="$1" --regid="$2" --clear-groups'* ]]
[[ "${*: -3:2}" == "$(id -u) $(id -g)" ]]
for argument in "$@"; do
  case "$argument" in
    *:/build:rw) workspace=${argument%:/build:rw} ;;
    *:/io:rw) io=${argument%:/io:rw} ;;
  esac
done
printf '%s\n' "$workspace" >> "$WORKSPACE_LOG"
touch "$workspace/build-output"
[[ "${FAIL_STAGE:-0}" != 1 ]] || exit 7
touch "$io/zstd"
DOCKER
chmod +x "$tmp/bin/docker"
export HOST_BUILD_WORKSPACE="$tmp/builds" WORKSPACE_LOG="$tmp/workspaces"
bash scripts/toolchain/linux/build-zstd.sh -a "$tmp/one.tar.gz" &
one=$!
bash scripts/toolchain/linux/build-zstd.sh -a "$tmp/two.tar.gz" &
two=$!
wait "$one"
wait "$two"
[[ "$(sort -u "$WORKSPACE_LOG" | wc -l)" -eq 2 ]]
if FAIL_STAGE=1 bash scripts/toolchain/linux/build-zstd.sh -a "$tmp/failed.tar.gz"; then
  echo 'Failed build was accepted' >&2; exit 1
fi
[[ -z "$(ls -A "$HOST_BUILD_WORKSPACE")" ]]
# CI must use the runner work disk instead of a potentially quota-limited /tmp.
env -u HOST_BUILD_WORKSPACE RUNNER_TEMP="$tmp/runner" TMPDIR="$tmp" \
  bash scripts/toolchain/linux/build-zstd.sh -a "$tmp/runner.tar.gz"
[[ "$(tail -n 1 "$WORKSPACE_LOG")" == "$tmp/runner/"* ]]
[[ -z "$(ls -A "$tmp/runner")" ]]

# The SDK must supply the linker alias selected by the host compiler.
check_mold_alias() (
  local OSTYPE="$1" alias="$2" sdk="$tmp/$1"
  source scripts/toolchain/common/mlir.sh
  mkdir -p "$sdk/bin"
  touch "$sdk/bin/mold"
  chmod +x "$sdk/bin/mold"
  ln -s mold "$sdk/bin/$alias"
  use_sdk_mold "$sdk"
  [[ "$(command -v mold)" == "$sdk/bin/mold" ]]
  ln -sf other "$sdk/bin/$alias"
  if (use_sdk_mold "$sdk"); then
    echo "Accepted a broken $alias alias" >&2
    exit 1
  fi
)
check_mold_alias linux-gnu ld.mold
check_mold_alias darwin ld64.mold

# Tool versions nested under LC_BUILD_VERSION must not be read as OS versions.
checker=scripts/toolchain/macos/check-deployment-target.awk
printf 'cmd LC_BUILD_VERSION\nminos 13.3\nntools 1\ntool LD\nversion 1234.5\n' |
  awk -v target=13.3 -f "$checker"
printf 'cmd LC_VERSION_MIN_MACOSX\nversion 13.3.0\nsdk 26.5\n' |
  awk -v target=13.3 -f "$checker"
for metadata in $'cmd LC_BUILD_VERSION\nminos 14.0' $'cmd LC_VERSION_MIN_MACOSX\nversion 14.0' $'cmd LC_UUID\nversion 13.3'; do
  if printf '%s\n' "$metadata" | awk -v target=13.3 -f "$checker"; then
    echo 'Invalid deployment metadata was accepted' >&2; exit 1
  fi
done
echo 'CI helper tests passed'
