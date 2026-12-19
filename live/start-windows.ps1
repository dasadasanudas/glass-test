$ErrorActionPreference = 'Stop'

$minutes = 60
if ($env:MINUTES -match '^\d+$') {
    $minutes = [Math]::Min([Math]::Max([int]$env:MINUTES, 1), 340)
}

$password = $env:LIVE_PASSWORD
if ($password -notmatch '^[A-Za-z0-9]{8}$') {
    throw 'Set LIVE_WINDOWS_PASSWORD to exactly 8 letters or digits in repository Actions secrets.'
}
Write-Output "::add-mask::$password"

$work = Join-Path $env:RUNNER_TEMP 'live-windows'
$noVnc = Join-Path $work 'noVNC'
$websockify = Join-Path $work 'websockify'
$vncMsi = Join-Path $work 'tightvnc.msi'
$webLog = Join-Path $work 'websockify.log'
$webErrorLog = Join-Path $work 'websockify-error.log'
$tunnelLog = Join-Path $work 'cloudflared.log'
$tunnelErrorLog = Join-Path $work 'cloudflared-error.log'
$cloudflared = Join-Path $work 'cloudflared.exe'
$webProcess = $null
$tunnelProcess = $null

New-Item -ItemType Directory -Force -Path $work | Out-Null

try {
    $vncUri = 'https://www.tightvnc.com/download/2.8.90/tightvnc-2.8.90-gpl-setup-64bit.msi'
    Invoke-WebRequest -Uri $vncUri -OutFile $vncMsi
    $msiArgs = @(
        '/i', $vncMsi, '/qn', '/norestart',
        'ADDLOCAL=Server',
        'SERVER_REGISTER_AS_SERVICE=1',
        'SERVER_ADD_FIREWALL_EXCEPTION=0',
        'SET_USEVNCAUTHENTICATION=1',
        'VALUE_OF_USEVNCAUTHENTICATION=1',
        'SET_PASSWORD=1',
        "VALUE_OF_PASSWORD=$password"
    )
    $install = Start-Process msiexec.exe -ArgumentList $msiArgs -Wait -PassThru -NoNewWindow
    if ($install.ExitCode -notin @(0, 3010)) {
        throw "TightVNC installation failed with exit code $($install.ExitCode)."
    }

    $vncService = Get-Service -Name tvnserver -ErrorAction Stop
    if ($vncService.Status -ne 'Running') {
        Start-Service -Name tvnserver
    }
    $vncReady = $false
    for ($i = 0; $i -lt 30; $i++) {
        if (Test-NetConnection -ComputerName 127.0.0.1 -Port 5900 -InformationLevel Quiet) {
            $vncReady = $true
            break
        }
        Start-Sleep -Seconds 1
    }
    if (-not $vncReady) {
        throw 'TightVNC server did not start listening on port 5900.'
    }

    git clone --quiet --depth 1 --branch v1.7.0 https://github.com/novnc/noVNC.git $noVnc
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not download noVNC.'
    }
    git clone --quiet --depth 1 --branch v0.13.0 https://github.com/novnc/websockify.git $websockify
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not download websockify.'
    }
    Push-Location $websockify
    try {
        python -m pip install --quiet .
        if ($LASTEXITCODE -ne 0) {
            throw 'Could not install websockify.'
        }
    }
    finally {
        Pop-Location
    }

    $webProcess = Start-Process python.exe -ArgumentList @(
        '-m', 'websockify', '--web', $noVnc, '127.0.0.1:6080', '127.0.0.1:5900'
    ) -PassThru -RedirectStandardOutput $webLog -RedirectStandardError $webErrorLog

    $webReady = $false
    for ($i = 0; $i -lt 30; $i++) {
        if ($webProcess.HasExited) {
            throw "noVNC proxy exited unexpectedly; see $webLog."
        }
        try {
            $null = Invoke-WebRequest -Uri 'http://127.0.0.1:6080/vnc.html' -TimeoutSec 3
            $webReady = $true
            break
        }
        catch {
            Start-Sleep -Seconds 2
        }
    }
    if (-not $webReady) {
        throw "noVNC proxy did not become ready; see $webLog."
    }

    Invoke-WebRequest `
        -Uri 'https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-windows-amd64.exe' `
        -OutFile $cloudflared
    $tunnelProcess = Start-Process $cloudflared -ArgumentList @(
        'tunnel', '--no-autoupdate', '--url', 'http://127.0.0.1:6080'
    ) -PassThru -RedirectStandardOutput $tunnelLog -RedirectStandardError $tunnelErrorLog

    $url = $null
    for ($i = 0; $i -lt 60; $i++) {
        if ($tunnelProcess.HasExited) {
            throw "Cloudflare tunnel exited unexpectedly; see $tunnelLog."
        }
        if ((Test-Path $tunnelLog) -or (Test-Path $tunnelErrorLog)) {
            $tunnelOutput = ''
            if (Test-Path $tunnelLog) {
                $tunnelOutput += Get-Content $tunnelLog -Raw
            }
            if (Test-Path $tunnelErrorLog) {
                $tunnelOutput += Get-Content $tunnelErrorLog -Raw
            }
            $match = [regex]::Match($tunnelOutput, 'https://[a-z0-9-]+\.trycloudflare\.com')
            if ($match.Success) {
                $url = $match.Value
                break
            }
        }
        Start-Sleep -Seconds 2
    }
    if (-not $url) {
        throw "Cloudflare tunnel did not provide a URL; see $tunnelLog."
    }

    Write-Output "Live Windows link: $url/vnc.html?autoconnect=1&resize=scale"
    Write-Output "VNC password: LIVE_WINDOWS_PASSWORD secret (8 characters)"
    Write-Output "This public tunnel will be available for up to $minutes minutes. Cancel the run to stop it."

    $until = [DateTimeOffset]::UtcNow.AddMinutes($minutes)
    while ([DateTimeOffset]::UtcNow -lt $until) {
        if ($webProcess.HasExited -or $tunnelProcess.HasExited) {
            throw 'The desktop proxy or tunnel stopped unexpectedly.'
        }
        Start-Sleep -Seconds 10
    }
}
finally {
    if ($tunnelProcess -and -not $tunnelProcess.HasExited) {
        Stop-Process -Id $tunnelProcess.Id -Force -ErrorAction SilentlyContinue
    }
    if ($webProcess -and -not $webProcess.HasExited) {
        Stop-Process -Id $webProcess.Id -Force -ErrorAction SilentlyContinue
    }
    Stop-Service -Name tvnserver -Force -ErrorAction SilentlyContinue
}
