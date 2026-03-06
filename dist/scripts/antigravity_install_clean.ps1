# Summarize last CHKDSK report for Charlie
$log = Get-EventLog -LogName Application -Source "Wininit" -Newest 1 | Select-Object -ExpandProperty Message

$badSectors = ($log | Select-String "0 KB in bad sectors").Matches.Value
$indexClean = ($log | Select-String "Cleaning up \d+ unused index entries").Count
$duration = ($log | Select-String "Total duration: (.+)").Matches.Groups[1].Value

Write-Host "--- Last CHKDSK Key Elements ---" -ForegroundColor Cyan
Write-Host "1. Physical Health: $($badSectors -replace '0 KB in bad sectors', 'Healthy (No Bad Sectors)')"
Write-Host "2. Metadata Repair: $($indexClean) index entries/descriptors cleaned (Indicates post-crash cleanup)."
Write-Host "3. Total Scan Time: $duration (Longer times suggest high fragmentation or large .dmp files)."


# Summarize and Remove crashes
# Define the crash directory
$crashPath = "$env:LOCALAPPDATA\Temp\wsl-crashes"

# Get the dump files
$dumps = Get-ChildItem -Path $crashPath -Filter "*.dmp" -ErrorAction SilentlyContinue

if ($dumps.Count -eq 0) {
    Write-Host "No crash dumps found in $crashPath." -ForegroundColor Yellow
} else {
    $report = $dumps | ForEach-Object {
        # Extract process name from file naming convention (e.g., node, openclaw-gateway)
        # WSL dumps often follow: wsl-crash-[timestamp]-[pid]-[processname].dmp
        $processName = "Unknown"
        if ($_.Name -match "-(?<proc>[^-_]+)-[0-9]+\.dmp$") {
            $processName = $Matches['proc']
        } elseif ($_.Name -match "node") {
            $processName = "node"
        }

        [PSCustomObject]@{
            FileName    = $_.Name
            Process     = $processName
            DateCreated = $_.CreationTime.ToString("yyyy-MM-dd HH:mm:ss")
            Size_MB     = [math]::Round($_.Length / 1MB, 2)
        }
    }

    $report | Sort-Object DateCreated -Descending | Format-Table -AutoSize
}

Remove-Item -Path "$env:LOCALAPPDATA\Temp\wsl-crashes\*.dmp" -Force -ErrorAction SilentlyContinue

# Compress wsl, this shutsdown WSL and compresses the drive
Write-Host "🗜️ Starting WSL VHDX compression..." -ForegroundColor Cyan
& ".\compress_wsl_ext4.ps1"

Write-Host "✅ Compression complete." -ForegroundColor Green



# This dynamically finds your Downloads folder and runs the installer
$InstallerPath = "$env:USERPROFILE\Downloads\Antigravity.exe"

if (Test-Path $InstallerPath) {
    Write-Host "Launching Antigravity Installer..." -ForegroundColor Cyan
    Start-Process -FilePath $InstallerPath
} else {
    Write-Host "Installer not found in Downloads. Please check the filename." -ForegroundColor Red
}


