<# : VIctory NVIDIA Easy Setup - just double-click this file.
@echo off
setlocal
set "VSETUP_FILE=%~f0"
set "VSETUP_ARGS=%*"
powershell -NoProfile -ExecutionPolicy Bypass -Command "iex ([IO.File]::ReadAllText($env:VSETUP_FILE))"
exit /b %errorlevel%
#>

# =====================================================================
#  SETTINGS FOR WHOEVER SHARES THIS TOOL
# =====================================================================
$ReleaseRepo = 'trustno1-coder/VIctory-NVIDIA'   # GitHub repo whose latest release has victory.exe
$HelpChannel = '#gtavi-general'                  # where people should ask for help
# =====================================================================

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'
try { $Host.UI.RawUI.WindowTitle = 'VIctory NVIDIA Easy Setup' } catch {}
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

$SelfFile   = $env:VSETUP_FILE
$SetupHome  = Join-Path $env:LOCALAPPDATA 'victory-nvidia-setup'
$StateFile  = Join-Path $SetupHome 'settings.json'
$LogDir     = Join-Path $SetupHome 'logs'
$VictoryHome = Join-Path $env:LOCALAPPDATA 'victory'
$GameLogDir = Join-Path $VictoryHome 'logs'
$DlssFile   = Join-Path $VictoryHome 'nvidia-sdk\Streamline\bin\x64\sl.interposer.dll'
$GameExeName = 'game_scarlett_master.exe'
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
try { Start-Transcript -Path (Join-Path $LogDir ("setup_{0}.txt" -f (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'))) | Out-Null } catch {}

# ---------------------------------------------------------------- talking
function Say-Title($text) {
    Write-Host ''
    Write-Host ('=' * 64) -ForegroundColor Green
    Write-Host "  $text" -ForegroundColor Green
    Write-Host ('=' * 64) -ForegroundColor Green
}
function Say-Ok($text)   { Write-Host "  [ OK ]  $text" -ForegroundColor Green }
function Say-Warn($text) { Write-Host "  [ !! ]  $text" -ForegroundColor Yellow }
function Say-Bad($text)  { Write-Host "  [FAIL]  $text" -ForegroundColor Red }
function Say($text)      { Write-Host "          $text" }
function Wait-Enter($text = 'Press ENTER to continue...') { Write-Host ''; [void](Read-Host "  $text") }
function Ask-YesNo($question, [bool]$defaultYes = $true) {
    $hint = 'Y/n'; if (-not $defaultYes) { $hint = 'y/N' }
    while ($true) {
        $a = Read-Host "  $question [$hint]"
        if ([string]::IsNullOrWhiteSpace($a)) { return $defaultYes }
        switch -Regex ($a.Trim()) { '^(y|yes)$' { return $true } '^(n|no)$' { return $false } }
        Write-Host '  Please type Y for yes or N for no.' -ForegroundColor Yellow
    }
}
function Stop-WithHelp($text) {
    Say-Bad $text
    Say ''
    Say "Need help? Ask in $HelpChannel and use 'Get help' in this tool to copy your PC info."
    Wait-Enter 'Press ENTER to close...'
    try { Stop-Transcript | Out-Null } catch {}
    exit 1
}

# ---------------------------------------------------------------- saved settings
function Load-State {
    $s = @{ gameDir = ''; victoryExe = ''; tag = ''; seriesS = $false; setupDone = $false }
    if (Test-Path $StateFile) {
        try {
            $j = Get-Content -Raw $StateFile | ConvertFrom-Json
            foreach ($p in $j.PSObject.Properties) { $s[$p.Name] = $p.Value }
        } catch {}
    }
    return $s
}
function Save-State { $State | ConvertTo-Json | Set-Content -Path $StateFile -Encoding UTF8 }
$State = Load-State

# ---------------------------------------------------------------- PC check
function Get-PcInfo {
    $info = [ordered]@{}
    $os  = Get-CimInstance Win32_OperatingSystem
    $cs  = Get-CimInstance Win32_ComputerSystem
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $info.Windows = "$($os.Caption) (build $($os.BuildNumber))"
    $info.Is64    = [Environment]::Is64BitOperatingSystem
    $info.CPU     = ($cpu.Name -replace '\s+', ' ').Trim()
    $info.RamGB   = [math]::Round($cs.TotalPhysicalMemory / 1GB)
    try {
        if (-not ('VSetup.Cpu' -as [type])) {
            Add-Type -Namespace VSetup -Name Cpu -MemberDefinition '[DllImport("kernel32.dll")] public static extern bool IsProcessorFeaturePresent(uint f);'
        }
        $info.AVX2 = [VSetup.Cpu]::IsProcessorFeaturePresent(40)
    } catch { $info.AVX2 = $null }
    $gpus = @()
    $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    Get-ChildItem $key -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' } | ForEach-Object {
        $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        if (-not $p -or -not $p.DriverDesc) { return }
        if ($p.DriverDesc -match 'Microsoft|Remote|Virtual|Parsec|Meta') { return }
        $bytes = 0
        if ($p.'HardwareInformation.qwMemorySize') { $bytes = [double]$p.'HardwareInformation.qwMemorySize' }
        elseif ($p.'HardwareInformation.MemorySize') {
            $v = $p.'HardwareInformation.MemorySize'
            if ($v -is [byte[]]) { $bytes = [double][BitConverter]::ToUInt32($v, 0) } else { $bytes = [double][uint32]$v }
        }
        $driver = "$($p.DriverVersion)"
        if ($p.DriverDesc -match 'NVIDIA' -and $driver -match '\.(\d+)\.(\d+)$') {
            $d = ($Matches[1] + $Matches[2]); $d = $d.Substring([math]::Max(0, $d.Length - 5))
            $driver = $d.Substring(0, $d.Length - 2) + '.' + $d.Substring($d.Length - 2)
        }
        $gen = 0
        if ($p.DriverDesc -match 'RTX\s*(\d{2})\d{2}') { $gen = [int]$Matches[1] }
        $gpus += [pscustomobject]@{ Name = $p.DriverDesc; VramGB = [math]::Round($bytes / 1GB); Driver = $driver; RtxGen = $gen }
    }
    $info.GPUs = @($gpus | Sort-Object RtxGen, VramGB -Descending)
    $hags = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers' -ErrorAction SilentlyContinue).HwSchMode
    $info.HAGS = ($hags -ne 1)   # 2 = on, 1 = off, missing = Windows default (on for RTX)
    return $info
}

function Get-BestRtx($info) { $info.GPUs | Where-Object { $_.RtxGen -gt 0 } | Select-Object -First 1 }

function Format-PcInfo($info) {
    $lines = @("Windows: $($info.Windows)", "CPU: $($info.CPU) (AVX2: $($info.AVX2))", "RAM: $($info.RamGB) GB")
    foreach ($g in $info.GPUs) { $lines += "GPU: $($g.Name), $($g.VramGB) GB VRAM, driver $($g.Driver)" }
    $lines += "Hardware-accelerated GPU scheduling: $(if ($info.HAGS) { 'on or default' } else { 'off' })"
    return $lines
}

function Test-Pc([switch]$CheckOnly) {
    Say-Title 'Step 1: Checking your PC'
    $info = Get-PcInfo
    $stop = $false
    if ($info.Is64) { Say-Ok "Windows: $($info.Windows)" } else { Say-Bad 'Windows is 32-bit. VIctory needs 64-bit Windows.'; $stop = $true }

    if ($info.AVX2 -eq $true) { Say-Ok "Processor: $($info.CPU)" }
    elseif ($info.AVX2 -eq $false) { Say-Bad "Processor: $($info.CPU) is too old (it has no AVX2)."; $stop = $true }
    else { Say-Warn "Processor: $($info.CPU) (could not check AVX2)" }

    if ($info.RamGB -ge 32) { Say-Ok "Memory (RAM): $($info.RamGB) GB" }
    else { Say-Warn "Memory (RAM): $($info.RamGB) GB. 32 GB or more is needed. It may crash or run very slowly." }

    $rtx = Get-BestRtx $info
    if (-not $rtx) {
        foreach ($g in $info.GPUs) { Say-Bad "Graphics card: $($g.Name)" }
        Say-Bad 'This version needs an NVIDIA GeForce RTX graphics card.'
        Say 'It will most likely NOT work on this PC.'
    } else {
        Say-Ok "Graphics card: $($rtx.Name) ($($rtx.VramGB) GB, driver $($rtx.Driver))"
        if ($rtx.RtxGen -ge 50)     { Say-Ok 'Frame generation: up to 6x' }
        elseif ($rtx.RtxGen -ge 40) { Say-Ok 'Frame generation: 2x' }
        else                        { Say-Warn 'Frame generation: not available (needs an RTX 40 or newer). The game still runs.' }
        if ($rtx.VramGB -le 8) { Say-Warn 'Your card has 8 GB or less: the faster "Series S" mode will be used.' }
        if ($rtx.RtxGen -ge 40 -and -not $info.HAGS) {
            Say-Warn 'Frame generation needs "Hardware-accelerated GPU scheduling" turned ON in Windows.'
            if (Ask-YesNo 'Open that Windows setting now? (turn it On, then restart your PC later)' $true) {
                Start-Process 'ms-settings:display-advancedgraphics'
            }
        }
    }
    if ($stop) { Stop-WithHelp 'Sorry, this PC cannot run VIctory.' }
    if ($CheckOnly) { Wait-Enter; return }
    Say ''
    Say 'Yellow or red lines mean it may run badly or not at all.'
    if (-not (Ask-YesNo 'Continue?')) { exit 0 }
    if ($rtx -and $rtx.VramGB -le 8) { $State.seriesS = $true }
}

# ---------------------------------------------------------------- game folder
function Select-Folder($description) {
    Add-Type -AssemblyName System.Windows.Forms
    $owner = New-Object System.Windows.Forms.Form
    $owner.TopMost = $true
    $d = New-Object System.Windows.Forms.FolderBrowserDialog
    $d.Description = $description
    $d.ShowNewFolderButton = $false
    $r = $d.ShowDialog($owner)
    $owner.Dispose()
    if ($r -eq [System.Windows.Forms.DialogResult]::OK) { return $d.SelectedPath }
    return $null
}

function Set-GameFolder {
    Say-Title 'Step 2: Finding your game'
    Say "A window will open. Pick the folder that holds YOUR copy of the game"
    Say "(the folder with $GameExeName in it, Xbox Series version 1.0.2.1)."
    Wait-Enter 'Press ENTER to open the folder picker...'
    while ($true) {
        $pick = Select-Folder "Choose the folder that contains $GameExeName"
        if (-not $pick) {
            if (Ask-YesNo 'No folder was picked. Try again?') { continue } else { Stop-WithHelp 'The game folder is needed.' }
        }
        $found = Get-ChildItem -Path $pick -Filter $GameExeName -File -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $found) {
            Say-Bad "$GameExeName was not found in $pick"
            Say 'Pick the folder of your game dump (where that file is).'
            continue
        }
        $State.gameDir = $found.DirectoryName
        $State.victoryExe = Join-Path $State.gameDir 'victory.exe'
        Save-State
        Say-Ok "Game found: $($found.FullName)"
        return
    }
}

# ---------------------------------------------------------------- download
function Get-LatestRelease {
    try {
        return Invoke-RestMethod -UseBasicParsing -Uri "https://api.github.com/repos/$ReleaseRepo/releases/latest" -Headers @{ 'User-Agent' = 'victory-setup-tool' }
    } catch {
        Stop-WithHelp "Could not reach GitHub to find the newest version. Check your internet connection. ($($_.Exception.Message))"
    }
}

function Install-Victory([switch]$OnlyIfNewer) {
    Say-Title 'Downloading VIctory for NVIDIA'
    $rel = Get-LatestRelease
    $asset = $rel.assets | Where-Object { $_.name -eq 'victory.exe' } | Select-Object -First 1
    if (-not $asset) { Stop-WithHelp "The newest release ($($rel.tag_name)) has no victory.exe." }
    if ($OnlyIfNewer -and $State.tag -eq $rel.tag_name -and (Test-Path $State.victoryExe)) {
        Say-Ok "You already have the newest version ($($rel.tag_name))."
        return
    }
    Say "Version $($rel.tag_name) ($([math]::Round($asset.size / 1MB)) MB)..."
    $tmp = Join-Path $SetupHome 'victory.exe.download'
    try {
        Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $tmp -Headers @{ 'User-Agent' = 'victory-setup-tool' }
    } catch { Stop-WithHelp "The download failed. ($($_.Exception.Message))" }
    if ($asset.digest -match '^sha256:([0-9a-fA-F]{64})$') {
        $hash = (Get-FileHash -Algorithm SHA256 $tmp).Hash
        if ($hash -ne $Matches[1].ToUpper()) { Remove-Item $tmp -Force; Stop-WithHelp 'The downloaded file is damaged (its checksum does not match). Try again.' }
        Say-Ok 'Download checked: the file is complete and unchanged.'
    }
    try { Move-Item -Force $tmp $State.victoryExe -ErrorAction Stop }
    catch { Stop-WithHelp 'Could not replace victory.exe. Close the game first, then try again.' }
    $State.tag = $rel.tag_name
    Save-State
    Say-Ok "VIctory $($rel.tag_name) is installed next to your game."
}

function Install-Dlss {
    Say-Title "NVIDIA's DLSS and frame generation files"
    if (Test-Path $DlssFile) { Say-Ok 'Already downloaded.'; return }
    Say "These make the game sharper and faster. They are NVIDIA's own files (about 70 MB)"
    Say "and come straight from NVIDIA's GitHub. Without them the game still runs, but"
    Say 'without DLSS and frame generation.'
    if (-not (Ask-YesNo 'Download them now? (recommended)')) { return }
    & $State.victoryExe get-dlss
    if (Test-Path $DlssFile) { Say-Ok 'DLSS files downloaded.' } else { Say-Warn 'The DLSS files did not download. You can try again from the menu later.' }
}

# ---------------------------------------------------------------- shortcuts
function New-Shortcuts {
    Say-Title 'Making desktop shortcuts'
    $copy = Join-Path $SetupHome 'VIctory-NVIDIA-Setup.bat'
    if ($SelfFile -and ([IO.Path]::GetFullPath($SelfFile) -ne [IO.Path]::GetFullPath($copy))) { Copy-Item $SelfFile $copy -Force }
    $desk = [Environment]::GetFolderPath('Desktop')
    $ws = New-Object -ComObject WScript.Shell
    $s = $ws.CreateShortcut((Join-Path $desk 'Play VIctory NVIDIA.lnk'))
    $s.TargetPath = $copy; $s.Arguments = 'play'; $s.WorkingDirectory = $SetupHome
    $game = Join-Path $State.gameDir $GameExeName
    if (Test-Path $game) { $s.IconLocation = "$game,0" }
    $s.Save()
    $s = $ws.CreateShortcut((Join-Path $desk 'VIctory NVIDIA Setup and Help.lnk'))
    $s.TargetPath = $copy; $s.WorkingDirectory = $SetupHome
    $s.IconLocation = "$env:SystemRoot\System32\shell32.dll,21"
    $s.Save()
    Say-Ok "'Play VIctory NVIDIA' and 'VIctory NVIDIA Setup and Help' are on your desktop."
}

# ---------------------------------------------------------------- play
function Start-Game([string[]]$extra = @()) {
    if (-not $State.setupDone -or -not (Test-Path $State.victoryExe)) { Say-Bad 'VIctory is not set up yet. Choose "Set up" first.'; Wait-Enter; return }
    if (-not (Test-Path (Join-Path $State.gameDir $GameExeName))) { Say-Bad "The game is missing from $($State.gameDir)"; Say 'Use "Change game folder".'; Wait-Enter; return }
    Say-Title 'Starting the game'
    Say 'The game window will open soon. The first few minutes of the first start stutter;'
    Say 'that gets better. In the game: F1 = settings menu, F3 = stats.'
    Say 'Keep this black window open while you play.'
    $args2 = @('play')
    if ($State.seriesS) { $args2 += '--series-s' }
    $args2 += $extra
    Push-Location $State.gameDir
    try { & $State.victoryExe @args2 } finally { Pop-Location }
    Say ''
    if ($LASTEXITCODE -ne 0) { Say-Warn "The game stopped with an error (code $LASTEXITCODE). Use 'Get help' in the menu to ask for help." }
    else { Say 'The game closed.' }
}

# ---------------------------------------------------------------- help
function Show-HelpInfo {
    Say-Title 'Get help'
    $lines = @('**VIctory NVIDIA help request**') + (Format-PcInfo (Get-PcInfo))
    $lines += "VIctory version: $($State.tag); profile: $(if ($State.seriesS) { 'Series S' } else { 'Series X' }); DLSS files: $(Test-Path $DlssFile)"
    $last = Get-ChildItem $GameLogDir -Filter 'play-*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($last) { $lines += '```'; $lines += @(Get-Content $last.FullName -Tail 25); $lines += '```' }
    $lines += 'What happened: (write it here)'
    Set-Clipboard -Value ($lines -join "`r`n")
    Say-Ok 'Your PC info and the end of the last game log were COPIED.'
    Say "Go to $HelpChannel on Discord, press Ctrl+V to paste it,"
    Say 'then write what went wrong and send it.'
    if (Ask-YesNo 'Open the game logs folder too (to attach the full log)?' $false) {
        New-Item -ItemType Directory -Force $GameLogDir | Out-Null
        Start-Process explorer.exe $GameLogDir
    }
    Wait-Enter
}

# ---------------------------------------------------------------- full setup
function Invoke-Setup {
    Test-Pc
    Set-GameFolder
    Install-Victory
    Install-Dlss
    $State.setupDone = $true; Save-State
    New-Shortcuts
    Say-Title 'All done!'
    Say-Ok 'To play: double-click "Play VIctory NVIDIA" on your desktop.'
    Say 'For updates, settings or help: double-click "VIctory NVIDIA Setup and Help".'
    if (Ask-YesNo 'Start the game now?') { Start-Game }
}

# ---------------------------------------------------------------- menu
function Show-Menu {
    while ($true) {
        Clear-Host
        Say-Title 'VIctory NVIDIA Easy Setup'
        if (-not $State.setupDone) {
            Say 'VIctory is not set up yet on this PC.'
            Write-Host ''
            Write-Host '   [1]  Set up VIctory (first time)' -ForegroundColor Green
            Write-Host '   [2]  Check if my PC can run it'
            Write-Host '   [Q]  Quit'
            $a = Read-Host "`n  Type a number and press ENTER"
            switch ($a.Trim().ToUpper()) {
                '1' { Invoke-Setup; Wait-Enter }
                '2' { Test-Pc -CheckOnly }
                'Q' { return }
            }
            continue
        }
        $mode = 'Series X (sharper)'; if ($State.seriesS) { $mode = 'Series S (faster)' }
        Write-Host "   Version: $($State.tag)    Mode: $mode"
        Write-Host ''
        Write-Host '   [1]  Play' -ForegroundColor Green
        Write-Host "   [2]  Switch mode (now: $mode)"
        Write-Host '   [3]  Check for updates'
        Write-Host "   [4]  Download NVIDIA's DLSS files$(if (Test-Path $DlssFile) { ' (already have them)' })"
        Write-Host '   [5]  Reset in-game settings (F1 menu) to default'
        Write-Host '   [6]  Change game folder'
        Write-Host '   [7]  Get help (copies your PC info for Discord)'
        Write-Host '   [8]  Repair (run the full setup again)'
        Write-Host '   [Q]  Quit'
        $a = Read-Host "`n  Type a number and press ENTER"
        switch ($a.Trim().ToUpper()) {
            '1' { Start-Game; Wait-Enter }
            '2' { $State.seriesS = -not $State.seriesS; Save-State }
            '3' { Install-Victory -OnlyIfNewer; Wait-Enter }
            '4' { Install-Dlss; Wait-Enter }
            '5' {
                $f = Join-Path $VictoryHome 'victory-settings.txt'
                if ((Test-Path $f) -and (Ask-YesNo 'Reset the settings you saved in the F1 menu?' $false)) { Remove-Item $f -Force; Say-Ok 'Reset.' }
                elseif (-not (Test-Path $f)) { Say-Ok 'Nothing to reset: the defaults are in use.' }
                Wait-Enter
            }
            '6' { $old = $State.victoryExe; Set-GameFolder; if ((Test-Path $old) -and -not (Test-Path $State.victoryExe)) { Copy-Item $old $State.victoryExe }; if (-not (Test-Path $State.victoryExe)) { Install-Victory }; New-Shortcuts; Wait-Enter }
            '7' { Show-HelpInfo }
            '8' { Invoke-Setup; Wait-Enter }
            'Q' { return }
        }
    }
}

try {
    if ($env:VSETUP_ARGS -match '\bplay\b' -and $State.setupDone) { Start-Game; Wait-Enter 'Press ENTER to close...' }
    elseif ($env:VSETUP_ARGS -match '\bcheck\b') { Test-Pc -CheckOnly }
    else { Show-Menu }
} catch {
    Say-Bad "Something unexpected went wrong: $($_.Exception.Message)"
    Stop-WithHelp 'The setup stopped.'
} finally {
    try { Stop-Transcript | Out-Null } catch {}
}
