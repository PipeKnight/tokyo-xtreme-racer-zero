[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Disc,
    [switch]$WithSetup,
    [switch]$MeasurePacing,
    [switch]$RecordGameAudio,
    [ValidateSet('Auto','On','Off')][string]$VSync = 'Auto',
    [ValidatePattern('^[0-9]{3,4}x[0-9]{3,4}$')][string]$WindowSize = '1280x720',
    [switch]$VirtualWheel,
    [switch]$Battle,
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
if ($Battle) {
    # Shiba Park on C1 Inner. Flash the headlights as the rival comes into range.
    $options.Press = @($options.Press | Where-Object { [int]($_.Split(':')[0]) -lt 8390 })
    $options.Press += ('8400:right:8 8450:right:8 8500:right:8 8580:cross:10 8740:cross:10 9100:cross:10 12480:cross:3600' -split ' ')
    for ($n = 12000; $n -lt 14800; $n += 24) { $options.Press += "${n}:r2:9" }
    # Return to the garage, choose System and save only on the fresh test card.
    $options.Press += ('16040:up:10 16150:cross:12 17350:cross:12 18560:left:10 18670:left:10 18870:cross:12 19740:left:10 19910:cross:12 20550:left:10 20660:cross:12 21210:left:10 21320:cross:12' -split ' ')
    $frames = @(8650,9660,13560,14400,15400,15640,16100,16800,18400,19300,20300,21100,21700,22900,23800)
    $options.FrameLimit = $frames[-1] + 30
    $options.CaptureFrame = $frames
}
if ($SetupDirectory) { $options.SetupDirectory = $SetupDirectory }
if ($ToolsDirectory) { $options.ToolsDirectory = $ToolsDirectory }
$options.DiscLanguage = $DiscLanguage
if ($WithSetup) {
    # Never label a live-compilation fallback as a warmed test.
    $options.WarningAction = 'Stop'
}
Write-Host "Fresh test profile: $session"
if ($RecordGameAudio -and !$MeasurePacing) { throw 'Use -RecordGameAudio with -MeasurePacing.' }
if ($MeasurePacing -and $VirtualWheel) { throw 'The virtual wheel test uses uncapped frame capture. Run pacing separately.' }
if ($MeasurePacing) {
    $options.Headless = $false
    $options.Remove('CaptureFrame')
    $options.MeasurePacing = $true
    $options.RecordGameAudio = $RecordGameAudio
    $options.WindowSize = $WindowSize
    $options.VSync = $VSync
}
if ($VirtualWheel) {
    if ($Battle) { throw 'Run the virtual wheel route separately.' }
    & (Join-Path $PSScriptRoot 'Test-VirtualWheel.ps1') -Options $options -Drive 10650 -Brake 11750 -End 12400
    return
}
& (Join-Path $PSScriptRoot 'Run-Windows.ps1') @options
$logs = @(Get-ChildItem -LiteralPath "$session/logs" -Filter '*.stderr.log' -File)
if ($logs.Count -ne 1 -or !(Select-String -LiteralPath $logs[0].FullName -SimpleMatch "stopped after $($options.FrameLimit) frames" -Quiet)) {
    throw 'The guest did not reach the requested frame limit.'
}
$waits = @(Select-String -LiteralPath $logs[0].FullName -Pattern '\[ee-live .*game waits')
$mode = if ($WithSetup) { 'setup requested' } else { 'cold profile' }
Write-Host "Blocking EE compilations during play ($mode): $($waits.Count)"
if ($MeasurePacing) {
    $timings = @((Get-ChildItem -LiteralPath "$session/logs" -Filter '*.frames.csv' -File))
    $sound = @(Select-String -LiteralPath $logs[0].FullName -Pattern '^\[audio\] the device got ')
    if ($timings.Count -ne 1 -or $timings[0].Length -lt 100 -or !$sound.Count -or
        (Select-String -LiteralPath $logs[0].FullName -Pattern 'PS2_NO_LIMIT is set|PS2_NO_LIMIT=1')) {
        throw 'Missing frame timing or audio summary, or speed limiter disabled.'
    }
    if ($RecordGameAudio) {
        $wav = @(Get-ChildItem -LiteralPath "$session/logs" -Filter '*.heard.wav' -File)
        if ($wav.Count -ne 1 -or $wav[0].Length -le 44) { throw 'Game audio was not captured.' }
        Write-Host "Local game audio: $($wav[0].FullName)"
    }
    Write-Host $sound[-1].Line
    Write-Output "Frame times: $($timings[0].FullName)"
    Write-Output 'Timing run only. Repeat without -MeasurePacing for images and save verification.'
    return
}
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
    $counterFrames = if ($Battle) { 9660 } else { 9360,9890,11360,12660 }
    foreach ($n in $counterFrames) {
        $frame = Join-Path "$session/frames" ('frame_{0:D5}.ppm' -f $n)
        & $python -B -I (Join-Path $PSScriptRoot 'Check-Counters.py') $frame
        if ($LASTEXITCODE) { throw "Review the counters at frame $n in $session/frames." }
    }
}
if ($Battle) {
    $cards = @(Get-ChildItem -LiteralPath $session -Filter 'txrz-*.ps2' -File)
    if ($cards.Count -ne 1 -or !(Select-String -LiteralPath $logs[0].FullName -SimpleMatch 'card file written' -Quiet)) {
        throw 'No card write was recorded. Review the result and save prompts.'
    }
    $reload = [IO.Directory]::CreateDirectory((Join-Path $session 'reload')).FullName
    Copy-Item -LiteralPath $cards[0].FullName -Destination $reload
    $options.DataDirectory = $reload
    $options.Direct = $true
    $options.FrameLimit = 5200
    # Continue on a new process and toggle User Information with R2.
    $options.Press = ('500:start:15 960:start:15 1360:cross:10 1770:start:12 2230:start:12 2700:start:12 3240:cross:12 3820:cross:12 4340:r2:85' -split ' ')
    $options.CaptureFrame = @(3710,4150,4460,4810,5170)
    & (Join-Path $PSScriptRoot 'Run-Windows.ps1') @options
    $reloadLogs = @(Get-ChildItem -LiteralPath "$reload/logs" -Filter '*.stderr.log' -File)
    if ($reloadLogs.Count -ne 1 -or
        !(Select-String -LiteralPath $reloadLogs[0].FullName -SimpleMatch 'stopped after 5200 frames' -Quiet) -or
        !(Select-String -LiteralPath $reloadLogs[0].FullName -Pattern '[1-9][0-9]* page reads, 0 page writes' -Quiet)) {
        throw 'Expected a separate boot reading the copied card without overwriting it.'
    }
    $copy = Join-Path $reload $cards[0].Name
    if ((Get-FileHash -LiteralPath $cards[0].FullName).Hash -ne (Get-FileHash -LiteralPath $copy).Hash) {
        throw 'Reload changed the copied card.'
    }
    foreach ($n in $options.CaptureFrame) {
        $path = Join-Path "$reload/frames" ('frame_{0:D5}.ppm' -f $n)
        if (!(Test-Path -LiteralPath $path -PathType Leaf) -or (Get-Item -LiteralPath $path).Length -lt 16) {
            throw "Missing or incomplete reload capture at frame $n"
        }
    }
    if ($DiscLanguage -eq 'English' -and $RenderScale -le 2) {
        & $python -B -I (Join-Path $PSScriptRoot 'Check-Counters.py') "$reload/frames/frame_04810.ppm" --battle-record
        if ($LASTEXITCODE) { throw "Review the restored record in $reload/frames." }
    }
    Write-Output "Compare the battle result and day summary in $session/frames with the restored garage and battle statistics in $reload/frames."
    return
}
Write-Output "Capture complete. Review Continue without saving, car shop, TYPE-ST205 plate entry and C1 in $session/frames."
