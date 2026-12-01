param(
    [Parameter(Mandatory = $false)]
    [string]$ServerHost = "181.214.99.18",

    [Parameter(Mandatory = $false)]
    [string]$PrivateKeyBase64 = "",

    [Parameter(Mandatory = $false)]
    [string]$InstallDir = "C:\ProgramData\OU-LINK-Server",

    [Parameter(Mandatory = $false)]
    [string]$ServerVersion = "1.1.16"
)

$ErrorActionPreference = "Stop"

Write-Host "=== OU LINK Server Installer (Windows) ===" -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null

# 1. Provision Ed25519 keypair if provided
if (-not [string]::IsNullOrWhiteSpace($PrivateKeyBase64)) {
    $skPath = Join-Path $InstallDir "id_ed25519"
    Set-Content -Path $skPath -Value $PrivateKeyBase64.Trim() -NoNewline -Encoding ASCII
    Write-Host "[1/4] Private key provisioned at $skPath" -ForegroundColor Green
} else {
    Write-Host "[1/4] No PrivateKeyBase64 passed; hbbs will reuse or generate id_ed25519 automatically." -ForegroundColor Yellow
}

# 2. Download official rustdesk-server Windows release
$zipUrl = "https://github.com/rustdesk/rustdesk-server/releases/download/$ServerVersion/rustdesk-server-windows-x86_64-unsigned.zip"
$zipPath = Join-Path $env:TEMP "oulink-server-$ServerVersion.zip"
$extractDir = Join-Path $env:TEMP "oulink-server-extract-$ServerVersion"

if (-not (Test-Path (Join-Path $InstallDir "hbbs.exe"))) {
    Write-Host "[2/4] Downloading rustdesk-server v$ServerVersion ..." -ForegroundColor Cyan
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing
    if (Test-Path $extractDir) { Remove-Item -Recurse -Force $extractDir }
    Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force

    $hbbsExe = Get-ChildItem -Path $extractDir -Recurse -Filter "hbbs.exe" | Select-Object -First 1
    $hbbrExe = Get-ChildItem -Path $extractDir -Recurse -Filter "hbbr.exe" | Select-Object -First 1
    if (-not $hbbsExe -or -not $hbbrExe) {
        throw "Could not find hbbs.exe / hbbr.exe inside downloaded archive."
    }
    Copy-Item $hbbsExe.FullName -Destination (Join-Path $InstallDir "hbbs.exe") -Force
    Copy-Item $hbbrExe.FullName -Destination (Join-Path $InstallDir "hbbr.exe") -Force
    Write-Host "[2/4] Installed hbbs.exe and hbbr.exe to $InstallDir" -ForegroundColor Green
} else {
    Write-Host "[2/4] Existing hbbs.exe / hbbr.exe found in $InstallDir" -ForegroundColor Green
}

# 3. Configure Windows Firewall rules (TCP 21115-21119, UDP 21116)
Write-Host "[3/4] Configuring Windows Firewall rules ..." -ForegroundColor Cyan
Remove-NetFirewallRule -DisplayName "OU-LINK Server TCP" -ErrorAction SilentlyContinue
Remove-NetFirewallRule -DisplayName "OU-LINK Server UDP" -ErrorAction SilentlyContinue
New-NetFirewallRule -DisplayName "OU-LINK Server TCP" -Direction Inbound -Protocol TCP -LocalPort 21115-21119 -Action Allow | Out-Null
New-NetFirewallRule -DisplayName "OU-LINK Server UDP" -Direction Inbound -Protocol UDP -LocalPort 21116 -Action Allow | Out-Null

# 4. Register SYSTEM startup Scheduled Tasks with auto-restart
Write-Host "[4/4] Registering and starting background services ..." -ForegroundColor Cyan
Get-Process hbbs, hbbr -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1)
$principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
$trigger = New-ScheduledTaskTrigger -AtStartup

$actionHbbs = New-ScheduledTaskAction -Execute (Join-Path $InstallDir "hbbs.exe") -Argument "-r $ServerHost -k _" -WorkingDirectory $InstallDir
$actionHbbr = New-ScheduledTaskAction -Execute (Join-Path $InstallDir "hbbr.exe") -Argument "-k _" -WorkingDirectory $InstallDir

Register-ScheduledTask -TaskName "OULink-HBBS" -Action $actionHbbs -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null
Register-ScheduledTask -TaskName "OULink-HBBR" -Action $actionHbbr -Trigger $trigger -Settings $settings -Principal $principal -Force | Out-Null

Start-ScheduledTask -TaskName "OULink-HBBS"
Start-ScheduledTask -TaskName "OULink-HBBR"
Start-Sleep -Seconds 2

$pubPath = Join-Path $InstallDir "id_ed25519.pub"
if (Test-Path $pubPath) {
    $pubKey = (Get-Content $pubPath -Raw).Trim()
    Write-Host "`nOU LINK Server is RUNNING!" -ForegroundColor Green
    Write-Host "Server Host : $ServerHost" -ForegroundColor White
    Write-Host "Public Key  : $pubKey" -ForegroundColor Cyan
} else {
    Write-Host "`nTasks started. Check $InstallDir for logs and id_ed25519.pub." -ForegroundColor Yellow
}
