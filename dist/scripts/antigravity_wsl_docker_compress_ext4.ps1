# ==========================================
# Compact-WSL-All.ps1
# Compacts BOTH:
#  1) Ubuntu WSL2 ext4.vhdx
#  2) Docker Desktop WSL2 ext4.vhdx
#
# Requires: PowerShell run as Administrator
# ==========================================

# -------------------------------
# Auto-Elevate if not Administrator
# -------------------------------

$currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($currentIdentity)

if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Not running as Administrator. Relaunching elevated..."
    
    Start-Process powershell `
        -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" `
        -Verb RunAs

    exit
}

if ((wsl -l -v) -match "Running") {
    Write-Host "Warning: Some WSL distros are still running."
}

# -------------------------------
# Clean up Docker
# -------------------------------

function Test-DockerAvailable {
    try {
        docker info *> $null
        return $true
    }
    catch {
        return $false
    }
}

if (Test-DockerAvailable) {
    Write-Host "[STATUS] Gathering Docker Disk Usage..." -ForegroundColor Cyan
    docker system df

    Write-Host "[ACTION] Pruning Docker Desktop resources..." -ForegroundColor Cyan
    $pruneOutput = docker system prune --all --force 2>&1 | Out-String
    $buildOutput = docker builder prune --all --force 2>&1 | Out-String

    Write-Host "[STATUS] Cleanup Results:" -ForegroundColor Green
    if ($pruneOutput -match "Total reclaimed space:\s*(.*)") {
        Write-Host "  Reclaimed from System: $($Matches[1])" -ForegroundColor White
    } else {
        Write-Host "  Reclaimed from System: unable to parse output" -ForegroundColor Yellow
    }

    if ($buildOutput -match "Total reclaimed space:\s*(.*)") {
        Write-Host "  Reclaimed from Builder: $($Matches[1])" -ForegroundColor White
    } else {
        Write-Host "  Reclaimed from Builder: unable to parse output" -ForegroundColor Yellow
    }
}
else {
    Write-Host "[WARN] Docker Desktop Linux engine is not available. Skipping Docker cleanup." -ForegroundColor Yellow
}

# --- Linux File System Trim ---
# This tells the virtual disk which blocks are actually empty before we compact
Write-Host "[STATUS] Trimming Linux file system (fstrim)..." -ForegroundColor Cyan
try {
    # Running fstrim -av via wsl command
    # -a = all mounted filesystems, -v = verbose output
    wsl --exec sudo fstrim -av | Out-Host
    Write-Host "[STATUS] Trim complete." -ForegroundColor Green
}
catch {
    Write-Host "[WARN] Could not run fstrim. Compaction may be less effective." -ForegroundColor Yellow
}

# --- Swap Health Check ---
#Write-Host "`n[VERIFY] Swap Configuration..." -ForegroundColor Cyan
#$wslConfig = Get-Content "$HOME\.wslconfig" -ErrorAction SilentlyContinue
#if ($wslConfig -match "swap=10GB") {
#    Write-Host "  WSL Config: 10GB Swap is properly defined." -ForegroundColor White
#} else {
#    Write-Host "  [WARN] 10GB Swap not found in .wslconfig!" -ForegroundColor Yellow
#}
#
#$activeSwap = wsl -- free -h | Select-String "Swap:"
#Write-Host "  Active Swap Status: $activeSwap" -ForegroundColor White

# --- WSL Shutdown ---
Write-Host "Shutting down WSL to unlock .vhdx files..." -ForegroundColor Yellow
wsl --shutdown
Write-Host "  WSL is now offline. Proceeding to disk compression..." -ForegroundColor White

# -------------------------------
# Start Compression
# -------------------------------

$ErrorActionPreference = "Stop"

# ---- Hard-coded paths (edit if your username/distro differs) ----
$UbuntuVhd = "C:\Users\charl\AppData\Local\Packages\CanonicalGroupLimited.Ubuntu_79rhkp1fndgsc\LocalState\ext4.vhdx"
$DockerVhd = "C:\Users\charl\AppData\Local\Docker\wsl\data\ext4.vhdx"

$Vhds = @(
    @{ Name = "Ubuntu"; Path = $UbuntuVhd },
    @{ Name = "Docker Desktop"; Path = $DockerVhd }
)

function Get-SizeGB([string]$Path) {
    return (Get-Item $Path).Length / 1GB
}

function Compact-VhdWithDiskPart([string]$Path) {
    $diskpartScript = @"
select vdisk file="$Path"
attach vdisk readonly
compact vdisk
detach vdisk
exit
"@
    # We pipe the output to 'ForEach-Object' to catch the progress lines
    $diskpartScript | diskpart | ForEach-Object {
        if ($_ -match "percent completed") {
            # Clean the string and use `r to overwrite the line
            $cleanMsg = $_.Trim()
            Write-Host -NoNewline "`r[PROGRESS] $cleanMsg           " 
        }
        elseif ($_ -match "successfully compacted") {
            Write-Host "`n[SUCCESS] Compaction complete." -ForegroundColor Green
        }
    }
}

#function Compact-VhdWithDiskPart([string]$Path) {
#    $diskpartScript = @"
#select vdisk file="$Path"
#attach vdisk readonly
#compact vdisk
#detach vdisk
#exit
#"@
#    $diskpartScript | diskpart | Out-Host
#}

Write-Host "=== WSL VHDX Compaction Utility ==="
Write-Host ""

# Verify paths
foreach ($v in $Vhds) {
    $name = $v.Name
    $path = $v.Path
    if (!(Test-Path $path)) {
        Write-Host "WARNING: ${name} VHD not found:"
        Write-Host "  $path"
        Write-Host ""
    } else {
        $sz = Get-SizeGB $path
        Write-Host ("Found: {0} VHD" -f $name)
        Write-Host ("  Path: {0}" -f $path)
        Write-Host ("  Size: {0:N2} GB" -f $sz)
        Write-Host ""
    }
}

# Shutdown WSL once (and make sure Docker Desktop is closed before running this)
Write-Host "Shutting down WSL..."
wsl --shutdown
Start-Sleep -Seconds 2
Write-Host "WSL shutdown requested."
Write-Host ""

# Compact each VHD that exists
$results = @()

foreach ($v in $Vhds) {
    $name = $v.Name
    $path = $v.Path

    if (!(Test-Path $path)) {
        $results += [pscustomobject]@{
            Name = $name
            Path = $path
            BeforeGB = $null
            AfterGB  = $null
            ReclaimedGB = $null
            Status = "SKIPPED (not found)"
        }
        continue
    }

    $before = Get-SizeGB $path
    Write-Host "---- Compacting: $name ----"
    Write-Host ("Before: {0:N2} GB" -f $before)
    Write-Host ""

    try {
        Compact-VhdWithDiskPart $path
        Write-Host ""
        $after = Get-SizeGB $path
        $reclaimed = $before - $after
        Write-Host ("After:  {0:N2} GB" -f $after)
        Write-Host ("Freed:  {0:N2} GB" -f $reclaimed)
        Write-Host "------------------------------"
        Write-Host ""

        $results += [pscustomobject]@{
            Name = $name
            Path = $path
            BeforeGB = [math]::Round($before, 2)
            AfterGB  = [math]::Round($after, 2)
            ReclaimedGB = [math]::Round($reclaimed, 2)
            Status = "OK"
        }
    }
    catch {
        Write-Host ""
        Write-Host "ERROR compacting {$name}:"
        Write-Host $_.Exception.Message
        Write-Host ""

        $results += [pscustomobject]@{
            Name = $name
            Path = $path
            BeforeGB = [math]::Round($before, 2)
            AfterGB  = $null
            ReclaimedGB = $null
            Status = "ERROR"
        }
    }
}

Write-Host "=== Summary ==="
$results | Format-Table -AutoSize

Write-Host ""
Write-Host "Done."

# Add this line at the very bottom:
Read-Host -Prompt "Press Enter to exit"
