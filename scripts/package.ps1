[CmdletBinding()]
param(
  [string]$OutputPath = 'dist\ACRaceLights-v0.1.0.zip'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repositoryRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$appSource = Join-Path $repositoryRoot 'apps\lua\ACRaceLights'
if ([System.IO.Path]::IsPathRooted($OutputPath)) {
  $resolvedOutput = [System.IO.Path]::GetFullPath($OutputPath)
}
else {
  $resolvedOutput = [System.IO.Path]::GetFullPath((Join-Path $repositoryRoot $OutputPath))
}
$outputDirectory = Split-Path -Parent $resolvedOutput

if (-not (Test-Path -LiteralPath (Join-Path $appSource 'ACRaceLights.lua'))) {
  throw "CSP app source was not found beneath: $appSource"
}
if ([System.IO.Path]::GetExtension($resolvedOutput) -ne '.zip') {
  throw "Package output must be a .zip file: $resolvedOutput"
}

New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
if (Test-Path -LiteralPath $resolvedOutput) {
  Remove-Item -LiteralPath $resolvedOutput -Force
}

$stagingDirectory = Join-Path ([System.IO.Path]::GetTempPath()) ("ACRaceLights-" + [guid]::NewGuid())
try {
  $stagingLuaDirectory = Join-Path $stagingDirectory 'apps\lua'
  New-Item -ItemType Directory -Path $stagingLuaDirectory -Force | Out-Null
  Copy-Item -LiteralPath $appSource -Destination (Join-Path $stagingLuaDirectory 'ACRaceLights') -Recurse
  [System.IO.Compression.ZipFile]::CreateFromDirectory($stagingDirectory, $resolvedOutput)

  $archive = [System.IO.Compression.ZipFile]::OpenRead($resolvedOutput)
  try {
    $entries = @($archive.Entries | ForEach-Object { $_.FullName.Replace('\', '/') })
    $required = @(
      'apps/lua/ACRaceLights/ACRaceLights.lua',
      'apps/lua/ACRaceLights/manifest.ini'
    )
    foreach ($entry in $required) {
      if ($entries -notcontains $entry) { throw "Package is missing required entry: $entry" }
    }
    $unexpected = @($entries | Where-Object {
      $_ -and -not $_.StartsWith('apps/lua/ACRaceLights/')
    })
    if ($unexpected.Count -gt 0) {
      throw "Package contains unexpected entries: $($unexpected -join ', ')"
    }
  }
  finally {
    $archive.Dispose()
  }

  $hash = (Get-FileHash -LiteralPath $resolvedOutput -Algorithm SHA256).Hash.ToLowerInvariant()
  Write-Output "Created: $resolvedOutput"
  Write-Output "SHA256: $hash"
}
finally {
  if (Test-Path -LiteralPath $stagingDirectory) {
    Remove-Item -LiteralPath $stagingDirectory -Recurse -Force
  }
}
