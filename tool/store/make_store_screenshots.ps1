<#
.SYNOPSIS
  Builds and captures Orthodox Tradition's store screenshots for every store and language.

.DESCRIPTION
  App-specific orchestration around Vandengrid's shared capture_screenshots.ps1. For every
  language (ru, en) and shot (day, icon, month, prayers) it builds a release Windows build with the
  demo dart-defines (lib/util/demo.dart), runs the capture tool against it for every preset in
  screenshot_specs.json, and files the result as

    store-screenshots/<platform>/<lang>/<n>-<shot>.png

  The demo applies its language and theme in memory only, so the machine's real settings are left
  alone. Keep the session unlocked and the capture window uncovered while it runs; the capture tool
  skips (rather than saves) a preset anything covers, and this script then fails.

.PARAMETER ScreenshotToolDir
  Folder holding the shared capture_screenshots.ps1. Defaults to $env:VANDENGRID_SCREENSHOT_TOOLS.

.PARAMETER Date
  The day the calendar shots show (yyyy-mm-dd).

.PARAMETER Languages
  Which languages to capture.

.PARAMETER Shots
  Which shots to capture.

.EXAMPLE
  .\tool\store\make_store_screenshots.ps1 -ScreenshotToolDir <path to screenshot_maker>
#>
param(
    [string]$ScreenshotToolDir = $env:VANDENGRID_SCREENSHOT_TOOLS,
    [string]$Date = '2026-11-04',
    [string]$Theme = 'dark',
    [string[]]$Languages = @('ru', 'en'),
    [string[]]$Shots = @('day', 'icon', 'month', 'prayers')
)

$ErrorActionPreference = 'Stop'
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$exePath = Join-Path $repoRoot 'build\windows\x64\runner\Release\orthodox_way.exe'
$specFile = Join-Path $PSScriptRoot 'screenshot_specs.json'
if (-not $ScreenshotToolDir) {
    throw 'Pass -ScreenshotToolDir (or set VANDENGRID_SCREENSHOT_TOOLS) to the folder holding capture_screenshots.ps1.'
}
$captureScript = Join-Path $ScreenshotToolDir 'capture_screenshots.ps1'
if (-not (Test-Path $captureScript)) { throw "Can't find capture_screenshots.ps1 in '$ScreenshotToolDir'." }

$order = @{ day = 1; icon = 2; month = 3; prayers = 4 }
$outRoot = Join-Path $repoRoot 'store-screenshots'
$staging = Join-Path $env:TEMP 'orthodox-tradition-store-shots'
$failed = @()

foreach ($lang in $Languages) {
    foreach ($shot in $Shots) {
        Get-Process -Name orthodox_way -ErrorAction SilentlyContinue | Stop-Process -Force
        Start-Sleep -Milliseconds 500
        Push-Location $repoRoot
        try {
            flutter build windows --release `
                --dart-define=DEMO_SCREEN=$shot `
                --dart-define=DEMO_DATE=$Date `
                --dart-define=DEMO_LANG=$lang `
                --dart-define=DEMO_THEME=$Theme
            if ($LASTEXITCODE -ne 0) { throw "flutter build failed ($lang/$shot)" }
        } finally {
            Pop-Location
        }

        if (Test-Path $staging) { Remove-Item -Recurse -Force $staging }
        # Long enough for the first-launch database inflate, the day's data and any dialog/route.
        & $captureScript -ExePath $exePath -SpecFile $specFile -OutputDir $staging -StartupWaitSeconds 12
        Get-Process -Name orthodox_way -ErrorAction SilentlyContinue | Stop-Process -Force

        foreach ($platform in ((Get-Content $specFile -Raw | ConvertFrom-Json).presets.platform)) {
            $src = Join-Path $staging (Join-Path $platform 'shot.png')
            if (-not (Test-Path $src)) { $failed += "$platform/$lang/$shot"; continue }
            $dest = Join-Path $outRoot (Join-Path $platform $lang)
            New-Item -ItemType Directory -Force -Path $dest | Out-Null
            Copy-Item $src (Join-Path $dest ("{0}-{1}.png" -f $order[$shot], $shot)) -Force
        }
    }
}

if ($failed.Count -gt 0) { throw "Missing captures: $($failed -join ', ')" }
Write-Output "Done. Screenshots in $outRoot"
