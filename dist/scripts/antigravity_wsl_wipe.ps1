# 1. Force kill any remaining WSL-related background tasks
taskkill /f /im wslhost.exe /t
taskkill /f /im vmmem.exe /t

# 2. Specifically kill Docker if it's lingering
taskkill /f /im "Docker Desktop.exe" /t

# 3. Kill the Antigravity Agent
taskkill /f /im antigravity-agent.exe /t

# Safe check for the Antigravity program folder
$ProgPath = "$env:LOCALAPPDATA\Programs\Antigravity"
if (Test-Path $ProgPath) {
	# This triggers the actual uninstaller for the local program
	Start-Process "$env:LOCALAPPDATA\Programs\Antigravity\unins000.exe" -Wait
}

# Navigate to your home directory
cd $HOME

# Remove folders
Remove-Item -Path .antigravity -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path .gemini -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item -Path "$env:APPDATA\Antigravity" -Recurse -Force -ErrorAction SilentlyContinue

# Delete the Antigravity server and config from your Linux home
wsl -d Ubuntu rm -rf ~/.antigravity-server
wsl -d Ubuntu rm -rf ~/.antigravity
wsl -d Ubuntu rm -rf ~/.gemini

wsl --set-default Debian


# 1. Full Shutdown to release locks
Write-Host "Releasing WSL file locks..." -ForegroundColor Cyan
wsl --set-default Debian
wsl --shutdown

# 2. Find the UBUNTU VHDX path automatically
$RegistryPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss\*"
$UbuntuGUID = Get-ItemProperty -Path $RegistryPath | Where-Object { $_.DistributionName -eq 'Ubuntu' }
$VHDXPath = Join-Path $UbuntuGUID.BasePath "ext4.vhdx"

# 3. Start DEBIAN as the repair host this time
Write-Host "Starting Debian as repair host..." -ForegroundColor Yellow
wsl -d Debian -- bash -c "echo 'Debian Host Active'"

# 4. Mount the Ubuntu VHDX as a bare disk
Write-Host "Mounting Ubuntu VHDX..." -ForegroundColor Yellow
wsl --mount $VHDXPath --vhd --bare

# 5. Manual Identification
Write-Host "`n--- CURRENT DISK MAP ---" -ForegroundColor White
wsl -u root lsblk -p -o NAME,SIZE,MOUNTPOINT
Write-Host "------------------------`n" -ForegroundColor White

$DriveLetter = Read-Host "Which device is the 1TB Ubuntu disk? (Look for the one with NO mount point)"

if ($DriveLetter -like "/dev/sd*") {
    Write-Host "Repairing $DriveLetter..." -ForegroundColor Magenta
    wsl -u root e2fsck -fyv $DriveLetter
} else {
    Write-Host "Invalid input. Exiting." -ForegroundColor Red
}

# 6. Cleanup
wsl --unmount $VHDXPath
wsl --shutdown
Write-Host "Ubuntu Repair Sequence Finished." -ForegroundColor Green

wsl --set-default Ubuntu

# Schedules a fix (/f) and bad sector scan (/r) then restarts immediately (/t 0)
Write-Host "Running chkdsk c: /f /r and reseting NOW" -ForegroundColor Magenta
Start-Process powershell -Verb RunAs -ArgumentList "cmd /c 'echo y | chkdsk C: /f /r'; shutdown.exe /r /t 5 /f"
