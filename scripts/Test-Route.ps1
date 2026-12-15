[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Disc,
    [switch]$WithSetup,
    [string]$SetupDirectory,
    [string]$ToolsDirectory,
    [ValidateRange(1,4)][int]$RenderScale = 1,
    [ValidateSet('classic','racing-triggers','wheel')][string]$ControllerLayout = 'classic',
    [ValidateSet('English','Russian')][string]$DiscLanguage = 'English'
)

$ErrorActionPreference = 'Stop'
# Fixed guest button events do not exercise host controller hardware.
$root = Split-Path -Parent $PSScriptRoot
$session = Join-Path $root ('local/qa/' + [guid]::NewGuid().ToString('N'))
$frames = @(2270,2700,4180,4950,5480,5930,7670,8610,9360,9890,11360,12660)
$options = @{
    Disc = $Disc
    DataDirectory = $session
    Mode = 'Play'
    Headless = $true
    Direct = !$WithSetup
    TestClock = 1700000000
    FrameLimit = ($frames[-1] + 30)
    CaptureFrame = $frames
    RenderScale = $RenderScale
    ControllerLayout = $ControllerLayout
    Press = ('500:start:15 960:start:15 1360:cross:10 1770:start:12 2200:left:12 2330:cross:12 2790:start:12 3250:start:12 3850:cross:12 4290:cross:12 4680:start:10 5150:cross:10 5600:cross:10 6100:cross:10 7170:start:12 7420:cross:12 7730:cross:12 8080:cross:12 8390:cross:12 8700:cross:10 9010:cross:10 9400:cross:10 9750:cross:12 10100:cross:10 10650:cross:1500 12200:square:500' -split ' ')
}
if ($SetupDirectory) { $options.SetupDirectory = $SetupDirectory }
if ($ToolsDirectory) { $options.ToolsDirectory = $ToolsDirectory }
$options.DiscLanguage = $DiscLanguage
if ($WithSetup) {
    # Never label a live-compilation fallback as a warmed test.
    $options.WarningAction = 'Stop'
}
Write-Host "Fresh test profile: $session"
& (Join-Path $PSScriptRoot 'Run-Windows.ps1') @options
$logs = @(Get-ChildItem -LiteralPath "$session/logs" -Filter '*.stderr.log' -File)
if ($logs.Count -ne 1 -or !(Select-String -LiteralPath $logs[0].FullName -SimpleMatch "stopped after $($options.FrameLimit) frames" -Quiet)) {
    throw 'The guest did not reach the requested frame limit.'
}
$waits = @(Select-String -LiteralPath $logs[0].FullName -Pattern '\[ee-live .*game waits')
$mode = if ($WithSetup) { 'setup requested' } else { 'cold profile' }
Write-Host "Blocking EE compilations during play ($mode): $($waits.Count)"
foreach ($n in $frames) {
    $file = Join-Path "$session/frames" ('frame_{0:D5}.ppm' -f $n)
    if (!(Test-Path -LiteralPath $file -PathType Leaf) -or (Get-Item -LiteralPath $file).Length -lt 16) {
        throw "Missing or incomplete capture at frame $n"
    }
}
if ($RenderScale -le 2) {
    $location = if ($SetupDirectory) { $SetupDirectory } else { Join-Path $root 'local/setup' }
    $tools = if ($ToolsDirectory) { $ToolsDirectory } else { Join-Path $location 'portable' }
    $python = Join-Path $tools 'python/python.exe'
    if ($PSVersionTable.PSVersion.Major -le 5) { $python = [Management.Automation.WildcardPattern]::Escape($python) }
    foreach ($n in 9360,9890,11360,12660) {
        $frame = Join-Path "$session/frames" ('frame_{0:D5}.ppm' -f $n)
        & $python -B -I (Join-Path $PSScriptRoot 'Check-Counters.py') $frame
        if ($LASTEXITCODE) { throw "Review the counters at frame $n in $session/frames." }
    }
}
Write-Output "Capture complete. Review Continue without saving, car shop, TYPE-ST205 plate entry and C1 in $session/frames."
