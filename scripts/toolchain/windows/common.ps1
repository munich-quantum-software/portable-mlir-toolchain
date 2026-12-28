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

#Requires -Version 7.4

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $true

$_step_sw = [Diagnostics.Stopwatch]::new()

function Remove-PathIfExists {
    param([string]$Path)

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return
    }

    if (-not (Test-Path $Path)) {
        return
    }

    Remove-Item -LiteralPath $Path -Recurse -Force
}

function Resolve-AbsolutePath {
    param([Parameter(Mandatory = $true)][string]$Path)

    if ([IO.Path]::IsPathRooted($Path)) {
        return [IO.Path]::GetFullPath($Path)
    }

    return [IO.Path]::GetFullPath((Join-Path (Get-Location) $Path))
}

function Resolve-ExistingPath {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Description
    )

    $resolved = Resolve-AbsolutePath -Path $Path
    if (-not (Test-Path $resolved)) {
        throw "$Description not found: $resolved"
    }
    return $resolved
}

function New-ScopedTempDir {
    param([Parameter(Mandatory = $true)][string]$RootPath)

    $resolvedRoot = Resolve-AbsolutePath -Path $RootPath
    New-Item -ItemType Directory -Path $resolvedRoot -Force | Out-Null

    $tempDir = Join-Path $resolvedRoot ([IO.Path]::GetRandomFileName())
    New-Item -ItemType Directory -Path $tempDir -Force | Out-Null
    return $tempDir
}

function Invoke-WithTempSession {
    param(
        [Parameter(Mandatory = $true)][scriptblock]$ScriptBlock
    )

    $preferredTempRoot = if ($env:PMT_TEMP_ROOT) { $env:PMT_TEMP_ROOT } else { [IO.Path]::GetTempPath() }

    $originalTemp = $env:TEMP
    $originalTmp = $env:TMP
    $originalPath = $env:PATH
    $sessionTempDir = New-ScopedTempDir -RootPath $preferredTempRoot
    $env:TEMP = $sessionTempDir
    $env:TMP = $sessionTempDir

    Write-Host "Temporary root: $preferredTempRoot"
    Write-Host "TEMP=$env:TEMP"
    Write-Host "TMP=$env:TMP"

    try {
        & $ScriptBlock $sessionTempDir
    } finally {
        $env:TEMP = $originalTemp
        $env:TMP = $originalTmp
        $env:PATH = $originalPath
        Remove-PathIfExists -Path $sessionTempDir
    }
}

function Invoke-InDirectory {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][scriptblock]$ScriptBlock
    )

    Push-Location $Path > $null
    try {
        & $ScriptBlock
    } finally {
        Pop-Location > $null
    }
}

function Write-Step([string]$Message) {
    $_step_sw.Restart()
    Write-Host ""
    Write-Host "════════════════════════════════════════════════════════════════"
    Write-Host "  ▶  $Message"
    Write-Host "     $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Write-Host "════════════════════════════════════════════════════════════════"
}

function Write-Done {
    $e = $_step_sw.Elapsed
    Write-Host "────────────────────────────────────────────────────────────────"
    Write-Host ("  ✔  Done  ({0}m {1:D2}s)" -f [int]$e.TotalMinutes, $e.Seconds)
    Write-Host "────────────────────────────────────────────────────────────────"
    Write-Host ""
}

function Get-ArchInfo {
    $arch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture
    switch ($arch.ToString()) {
        'X64' {
            return @{
                Arch = 'X64'
                HostTarget = 'X86'
                VsArch = 'amd64'
            }
        }
        'Arm64' {
            return @{
                Arch = 'Arm64'
                HostTarget = 'AArch64'
                VsArch = 'arm64'
            }
        }
        default {
            throw "Unsupported architecture on Windows: $arch. Only X64 and Arm64 are supported."
        }
    }
}

function Enter-VisualStudioDevShell {
    param([Parameter(Mandatory = $true)][string]$VsArch)

    $vsInstaller = if (Test-Path "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe") {
        "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
    } else {
        "C:\Program Files\Microsoft Visual Studio\Installer\vswhere.exe"
    }

    $vsPath = & $vsInstaller -latest -property installationPath 2>$null
    if (-not $vsPath) { throw 'Visual Studio installation not found' }

    $devShell = Join-Path $vsPath "Common7\Tools\Launch-VsDevShell.ps1"

    Write-Step "Setting up VS developer environment ($VsArch)"
    & $devShell -Arch $VsArch -SkipAutomaticLocation

    Write-Done
}

function Ensure-Ninja {
    param([string]$Version = '1.13.2')

    # Ensure uv-installed tools are reachable in this session.
    $env:PATH = "$env:USERPROFILE\.local\bin;$env:PATH"

    $ninja = Get-Command ninja -ErrorAction SilentlyContinue
    if ($ninja) {
        $currentVersion = ''
        try {
            $currentVersion = (& $ninja.Source --version 2>$null | Select-Object -First 1).Trim()
        } catch {
            $currentVersion = ''
        }

        if ($currentVersion -eq $Version) {
            return
        }
    }

    Write-Step "Installing build tools (Ninja $Version)"
    uv 'tool' 'install' "ninja==$Version"
    Write-Done
}

function Get-RepoRootFromScript([string]$ScriptPath) {
    return (Resolve-Path (Join-Path (Split-Path -Parent $ScriptPath) '..\..\..')).Path
}

function Compress-DirectoryToArchive {
    param(
        [Parameter(Mandatory = $true)][string]$SourceDir,
        [Parameter(Mandatory = $true)][string]$ArchivePath,
        [Parameter(Mandatory = $true)][string]$ZstdExePath
    )

    if (-not (Test-Path $ZstdExePath)) {
        throw "zstd executable not found: $ZstdExePath"
    }
    if (-not (Test-Path $SourceDir)) {
        throw "source directory not found: $SourceDir"
    }

    $ArchivePath = Resolve-AbsolutePath -Path $ArchivePath
    $sourceFullPath = Resolve-AbsolutePath -Path $SourceDir
    $archiveParent = Split-Path -Parent $ArchivePath
    if ($archiveParent -and -not (Test-Path $archiveParent)) {
        New-Item -ItemType Directory -Path $archiveParent -Force | Out-Null
    }

    Remove-Item -Path $ArchivePath -Force -ErrorAction SilentlyContinue

    $level = $env:ZSTD_COMPRESSION_LEVEL ?? '19'
    Write-Step "Compressing directory $SourceDir to archive $ArchivePath (zstd level $level)"
    Push-Location $sourceFullPath > $null
    try {
        tar -cf - . |
            & $ZstdExePath "-$level" '--long=30' '--zstd=ldmMinMatch=32' '--threads=0' '-f' '-o' $ArchivePath '-'
    } finally {
        Pop-Location > $null
    }
    Write-Done
}

function Decompress-ArchiveToDirectory {
    param(
        [Parameter(Mandatory = $true)][string]$ArchivePath,
        [Parameter(Mandatory = $true)][string]$DestinationDir,
        [Parameter(Mandatory = $true)][string]$ZstdExePath
    )

    if (-not (Test-Path $ArchivePath)) {
        throw "archive not found: $ArchivePath"
    }
    if (-not (Test-Path $ZstdExePath)) {
        throw "zstd executable not found: $ZstdExePath"
    }

    if (Test-Path $DestinationDir) {
        Remove-Item -Path $DestinationDir -Recurse -Force
    }
    New-Item -ItemType Directory -Path $DestinationDir -Force | Out-Null

    Write-Step "Decompressing tar.zst archive $ArchivePath to directory $DestinationDir"
    # Stream: zstd decompression -> tar extraction.
    & $ZstdExePath '-d' '--long=31' $ArchivePath '-c' | tar '-xf' '-' '-C' $DestinationDir
    Write-Done
}

function Expand-ZstdExecutableFromTarGz {
    param(
        [Parameter(Mandatory = $true)][string]$ArchivePath,
        [Parameter(Mandatory = $true)][string]$DestinationDir
    )

    $resolvedArchivePath = Resolve-ExistingPath -Path $ArchivePath -Description 'zstd archive'
    $resolvedDestinationDir = Resolve-AbsolutePath -Path $DestinationDir

    Remove-PathIfExists -Path $resolvedDestinationDir
    New-Item -ItemType Directory -Path $resolvedDestinationDir -Force | Out-Null

    tar '-xzf' $resolvedArchivePath '-C' $resolvedDestinationDir

    $zstdExePath = Join-Path $resolvedDestinationDir 'zstd.exe'
    return (Resolve-ExistingPath -Path $zstdExePath -Description 'zstd executable')
}

function Initialize-LlvmSourceTree {
    param(
        [Parameter(Mandatory = $true)][string]$LlvmProjectRef,
        [Parameter(Mandatory = $true)][string]$RepoDir
    )

    $archiveUrl = "https://github.com/llvm/llvm-project/archive/$LlvmProjectRef.tar.gz"
    $tempArchive = "$RepoDir.tar.gz"

    Write-Step "Downloading LLVM/MLIR source ($LlvmProjectRef)"
    Remove-PathIfExists -Path $RepoDir
    New-Item -ItemType Directory -Path $RepoDir -Force | Out-Null

    try {
        Invoke-WebRequest -Uri $archiveUrl -OutFile $tempArchive -MaximumRetryCount 2 -RetryIntervalSec 5

        $excludeArgs = @(
            '-xzf', $tempArchive,
            '--strip-components=1',
            '-C', $RepoDir,
            '--exclude=clang',
            '--exclude=lldb',
            '--exclude=polly',
            '--exclude=flang',
            '--exclude=openmp',
            '--exclude=libclc',
            '--exclude=llvm/test',
            '--exclude=llvm/unittests',
            '--exclude=mlir/test',
            '--exclude=mlir/unittests'
        )
        & tar @excludeArgs
    } finally {
        Remove-Item -Path $tempArchive -Force -ErrorAction SilentlyContinue
    }

    Write-Done
    return $RepoDir
}

function Get-ClangCl {
    if ($env:VCINSTALLDIR -and $env:VSCMD_ARG_TGT_ARCH) {
        # Visual Studio's bundled Clang matches its MSVC standard library.
        $bundledClangCl = Join-Path $env:VCINSTALLDIR "Tools\Llvm\$env:VSCMD_ARG_TGT_ARCH\bin\clang-cl.exe"
        if (Test-Path -LiteralPath $bundledClangCl -PathType Leaf) {
            return $bundledClangCl
        }
    }

    return 'clang-cl'
}

function Get-LlvmCommonCMakeArgs {
    param(
        [Parameter(Mandatory = $true)][string]$BuildDir,
        [Parameter(Mandatory = $true)][string]$InstallPrefix,
        [Parameter(Mandatory = $true)][string]$HostTarget,
        [Parameter(Mandatory = $true)][string]$Projects,
        [switch]$EnableLld
    )

    $clangCl = Get-ClangCl

    $cmakeArgs = @(
        '-S', 'llvm',
        '-B', $BuildDir,
        '-G', 'Ninja',
        '-DCMAKE_BUILD_TYPE=Release',
        "-DCMAKE_C_COMPILER=$clangCl",
        "-DCMAKE_CXX_COMPILER=$clangCl",
        "-DCMAKE_INSTALL_PREFIX=$InstallPrefix",
        "-DLLVM_TARGETS_TO_BUILD=$HostTarget",
        "-DLLVM_ENABLE_PROJECTS=$Projects",
        '-DLLVM_BUILD_EXAMPLES=OFF',
        '-DLLVM_INCLUDE_EXAMPLES=OFF',
        '-DLLVM_BUILD_TESTS=OFF',
        '-DLLVM_INCLUDE_TESTS=OFF',
        '-DLLVM_INCLUDE_BENCHMARKS=OFF',
        "-DLLVM_ENABLE_ASSERTIONS=$(if ($env:LLVM_ENABLE_ASSERTIONS) { $env:LLVM_ENABLE_ASSERTIONS } else { 'ON' })",
        '-DLLVM_ENABLE_EH=OFF',
        '-DLLVM_ENABLE_RTTI=OFF',
        '-DLLVM_ENABLE_LTO=OFF',
        '-DLLVM_ENABLE_LIBXML2=OFF',
        '-DLLVM_ENABLE_LIBEDIT=OFF',
        '-DLLVM_ENABLE_LIBPFM=OFF',
        '-DLLVM_INSTALL_UTILS=ON',
        '-DLLVM_OPTIMIZED_TABLEGEN=ON',
        '-DLLVM_ENABLE_WARNINGS=OFF',
        '-DLLVM_ENABLE_ZSTD=OFF',
        # DIA SDK creates compatibility issues on Windows
        # See https://github.com/llvm/llvm-project/issues/86250
        '-DLLVM_ENABLE_DIA_SDK=OFF'
    )

    if ($EnableLld) {
        $cmakeArgs += '-DLLVM_ENABLE_LLD=ON'
    }

    return $cmakeArgs
}
