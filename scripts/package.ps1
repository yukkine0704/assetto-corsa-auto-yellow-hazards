[CmdletBinding()]
param(
  [string]$OutputPath = 'dist\AutoYellowHazards-v0.1.0.zip'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$appSource = Join-Path $repositoryRoot 'apps'
if ([System.IO.Path]::IsPathRooted($OutputPath)) {
  $resolvedOutput = [System.IO.Path]::GetFullPath($OutputPath)
}
else {
  $resolvedOutput = [System.IO.Path]::GetFullPath((Join-Path $repositoryRoot $OutputPath))
}
$outputDirectory = Split-Path -Parent $resolvedOutput

if (-not (Test-Path -LiteralPath (Join-Path $appSource 'lua\AutoYellowHazards\AutoYellowHazards.lua'))) {
  throw "CSP app source was not found beneath: $appSource"
}

New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
if (Test-Path -LiteralPath $resolvedOutput) {
  Remove-Item -LiteralPath $resolvedOutput -Force
}

$stagingDirectory = Join-Path ([System.IO.Path]::GetTempPath()) ("AutoYellowHazards-" + [guid]::NewGuid())
try {
  New-Item -ItemType Directory -Path $stagingDirectory | Out-Null
  Copy-Item -LiteralPath $appSource -Destination (Join-Path $stagingDirectory 'apps') -Recurse
  [System.IO.Compression.ZipFile]::CreateFromDirectory($stagingDirectory, $resolvedOutput)
  Write-Output "Created: $resolvedOutput"
}
finally {
  if (Test-Path -LiteralPath $stagingDirectory) {
    Remove-Item -LiteralPath $stagingDirectory -Recurse -Force
  }
}
