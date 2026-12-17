<#
.SYNOPSIS
    Packages LayerAnarchyGroups into a clean WoW Forever addon ZIP and/or deploys directly to a WoW AddOns folder.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\package.ps1 -Version 0.2.0

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File .\scripts\package.ps1 -Version 0.2.0 -DeployPath "D:\World of Warcraft\_forever_\Interface\AddOns"
#>
param(
    [string]$Version = "0.2.0",
    [string]$DeployPath = ""
)

$ErrorActionPreference = "Stop"

$AddonName = "LayerAnarchyGroups"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$DistDir = Join-Path $RepoRoot "dist"
$StageRoot = Join-Path $DistDir "_stage"
$StageAddonDir = Join-Path $StageRoot $AddonName
$ZipPath = Join-Path $DistDir ("{0}-{1}.zip" -f $AddonName, $Version)

$RootFiles = @(
    "LayerAnarchyGroups.toc",
    "Bindings.xml",
    "LICENSE",
    "Core.lua",
    "Layers.lua",
    "Stats.lua",
    "Host.lua",
    "GroupSwap.lua",
    "Swap.lua",
    "Net_LayerSwap.lua",
    "Net_AutoLayer.lua",
    "Net_VoidNet.lua",
    "Net_FLH.lua",
    "UI.lua",
    "Minimap.lua",
    "Options.lua"
)

$RuntimeDirs = @(
    "Locales",
    "Media",
    "Libs"
)

if (Test-Path $StageRoot) {
    Remove-Item -Recurse -Force $StageRoot
}
New-Item -ItemType Directory -Force -Path $StageAddonDir | Out-Null

foreach ($relPath in $RootFiles) {
    $src = Join-Path $RepoRoot $relPath
    if (-not (Test-Path $src)) {
        throw "Missing runtime file: $src"
    }
    Copy-Item -Path $src -Destination (Join-Path $StageAddonDir $relPath) -Force
}

foreach ($dirName in $RuntimeDirs) {
    $srcDir = Join-Path $RepoRoot $dirName
    if (-not (Test-Path $srcDir)) {
        throw "Missing runtime directory: $srcDir"
    }
    Copy-Item -Path $srcDir -Destination (Join-Path $StageAddonDir $dirName) -Recurse -Force
}

# Remove any bundled LibStub test directories from packaged output
Get-ChildItem -Path (Join-Path $StageAddonDir "Libs") -Directory -Recurse -Filter "tests" -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force

# Stamp version token in packaged TOC (leaves working tree TOC untouched)
$stagedToc = Join-Path $StageAddonDir "LayerAnarchyGroups.toc"
$tocContent = Get-Content -Path $stagedToc -Raw -Encoding UTF8
$tocContent = $tocContent -replace "@project-version@", $Version
[System.IO.File]::WriteAllText($stagedToc, $tocContent, (New-Object System.Text.UTF8Encoding($false)))

if (Test-Path $ZipPath) {
    Remove-Item -Force $ZipPath
}

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zipArchive = [System.IO.Compression.ZipFile]::Open($ZipPath, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    $allFiles = Get-ChildItem -Path $StageAddonDir -Recurse -File
    foreach ($file in $allFiles) {
        $rel = $file.FullName.Substring($StageAddonDir.Length + 1) -replace "\\", "/"
        $entryName = $AddonName + "/" + $rel
        [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
            $zipArchive,
            $file.FullName,
            $entryName,
            [System.IO.Compression.CompressionLevel]::Optimal
        ) | Out-Null
    }
} finally {
    $zipArchive.Dispose()
}

Write-Host "Built package: $ZipPath"

if ($DeployPath -ne "") {
    if (-not (Test-Path $DeployPath)) {
        throw "DeployPath does not exist: $DeployPath"
    }
    $targetAddonDir = Join-Path $DeployPath $AddonName
    if (Test-Path $targetAddonDir) {
        Remove-Item -Recurse -Force $targetAddonDir
    }
    Copy-Item -Path $StageAddonDir -Destination $targetAddonDir -Recurse -Force
    Write-Host "Deployed addon to: $targetAddonDir"
}

Remove-Item -Recurse -Force $StageRoot
