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

.PARAMETER Platforms
  Which presets of screenshot_specs.json to capture (all by default), e.g. -Platforms windows.

  Each preset's "logical_width" (a real device's width in dp/pt, or the desktop window's) and its
  optional "inset_top"/"inset_bottom" (status bar, gesture bar) go to the build as DEMO_WIDTHS, so
  that capture is laid out exactly as on that device (lib/widgets/demo_zoom.dart) instead of at
  the capturing monitor's scale. Presets taller than the monitor fail (-NoUpscale): rotate the 4K
  monitor to portrait for the phone and tablet presets.

.EXAMPLE
  .\tool\store\make_store_screenshots.ps1 -ScreenshotToolDir <path to screenshot_maker>
#>
param(
    [string]$ScreenshotToolDir = $env:VANDENGRID_SCREENSHOT_TOOLS,
    [string]$Date = '2027-02-06',
    [string]$Theme = 'dark',
    [string[]]$Languages = @('ru', 'en'),
    [string[]]$Shots = @('day', 'icon', 'month', 'prayers'),
    [string[]]$Platforms = @()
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

if ($Platforms.Count -gt 0) {
    # A filtered copy of the spec, so only the requested presets are captured and filed.
    $spec = Get-Content $specFile -Raw | ConvertFrom-Json
    $spec.presets = @($spec.presets | Where-Object { $Platforms -contains $_.platform })
    if ($spec.presets.Count -eq 0) { throw "No presets match: $($Platforms -join ', ')" }
    $specFile = Join-Path $env:TEMP 'orthodox-tradition-screenshot-specs.json'
    $spec | ConvertTo-Json -Depth 5 | Set-Content -Encoding UTF8 $specFile
}

# "<w>x<h>:<logical width>[:<top>:<bottom>],..." for every preset that names its device's
# logical width (invariant culture: the decimals must use '.').
$inv = [System.Globalization.CultureInfo]::InvariantCulture
$demoWidths = ((Get-Content $specFile -Raw | ConvertFrom-Json).presets |
    Where-Object { $_.logical_width } |
    ForEach-Object {
        $entry = [string]::Format($inv, '{0}x{1}:{2}', $_.width, $_.height, $_.logical_width)
        if ($null -ne $_.inset_top -or $null -ne $_.inset_bottom) {
            $entry += [string]::Format($inv, ':{0}:{1}', [double]$_.inset_top, [double]$_.inset_bottom)
        }
        $entry
    }) -join ','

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
                --dart-define=DEMO_THEME=$Theme `
                --dart-define=DEMO_WIDTHS=$demoWidths
            if ($LASTEXITCODE -ne 0) { throw "flutter build failed ($lang/$shot)" }
        } finally {
            Pop-Location
        }

        if (Test-Path $staging) { Remove-Item -Recurse -Force $staging }
        # Long enough for the first-launch database inflate, the day's data and any dialog/route.
        # -NoUpscale: a shrunk window would be laid out at the wrong size (DEMO_WIDTHS matches the
        # exact pixel size) and then blurred by the upscale; such a preset fails below instead.
        # Tall phone/tablet presets need the 4K monitor rotated to portrait.
        & $captureScript -ExePath $exePath -SpecFile $specFile -OutputDir $staging -StartupWaitSeconds 12 -NoUpscale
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
