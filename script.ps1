# cleanup.ps1
# Windows 11 Bloat Cleanup Script
# Run as Administrator

$ErrorActionPreference = "SilentlyContinue"
$SkippedFiles = [System.Collections.Generic.List[string]]::new()

function Remove-Safely {
    param([string]$Path, [string]$Label)
    if (Test-Path $Path) {
        Write-Host "Deleting: $Label" -ForegroundColor Yellow

        # Attempt deletion and capture errors to find skipped files
        $items = Get-ChildItem -Path $Path -Recurse -Force -ErrorAction SilentlyContinue
        foreach ($item in $items) {
            try {
                Remove-Item $item.FullName -Recurse -Force -ErrorAction Stop
            } catch {
                $SkippedFiles.Add($item.FullName)
            }
        }
        # Also try to remove the root if it's a direct file/folder (non-wildcard)
        if ($Path -notmatch '\*') {
            try {
                Remove-Item $Path -Recurse -Force -ErrorAction Stop
            } catch {
                $SkippedFiles.Add($Path)
            }
        }

        if (-not (Test-Path $Path)) {
            Write-Host "  Done." -ForegroundColor Green
        } else {
            Write-Host "  Partially deleted (some files locked)." -ForegroundColor DarkYellow
        }
    } else {
        Write-Host "Already gone: $Label" -ForegroundColor DarkGray
    }
}

Write-Host "`n=== Windows 11 Cleanup ===" -ForegroundColor Cyan
Write-Host "Running as: $env:USERNAME`n"

# --- Temp files ---
Write-Host "[Temp Files]" -ForegroundColor Cyan
Remove-Safely "$env:TEMP\*"                                     "User Temp"
Remove-Safely "C:\Windows\Temp\*"                               "System Temp"

# --- Chocolatey cache ---
Write-Host "`n[Chocolatey]" -ForegroundColor Cyan
if (Get-Command choco -ErrorAction SilentlyContinue) {
    Write-Host "Clearing Chocolatey cache..." -ForegroundColor Yellow
    choco cache remove --confirm
    Write-Host "  Done." -ForegroundColor Green
} else {
    Write-Host "  Chocolatey not found, skipping." -ForegroundColor DarkGray
}

# --- Google leftovers ---
Write-Host "`n[Google]" -ForegroundColor Cyan
Remove-Safely "C:\Program Files (x86)\Google\GoogleUpdater"     "Google Updater"

# --- Windows Update cache ---
Write-Host "`n[Windows Update]" -ForegroundColor Cyan
Write-Host "Stopping Windows Update service..." -ForegroundColor Yellow
Stop-Service -Name wuauserv -Force
Remove-Safely "C:\Windows\SoftwareDistribution\Download\*"      "Windows Update Download Cache"
Start-Service -Name wuauserv
Write-Host "  Windows Update service restarted." -ForegroundColor Green

# --- Thumbnail & icon cache ---
Write-Host "`n[Shell Cache]" -ForegroundColor Cyan
Remove-Safely "$env:LOCALAPPDATA\Microsoft\Windows\Explorer\thumbcache_*.db" "Thumbnail Cache"
Remove-Safely "$env:LOCALAPPDATA\IconCache.db"                  "Icon Cache"

# --- Prefetch (optional, Windows rebuilds it) ---
Write-Host "`n[Prefetch]" -ForegroundColor Cyan
Remove-Safely "C:\Windows\Prefetch\*"                           "Prefetch Files"

# --- DNS cache flush ---
Write-Host "`n[DNS]" -ForegroundColor Cyan
Write-Host "Flushing DNS cache..." -ForegroundColor Yellow
ipconfig /flushdns | Out-Null
Write-Host "  Done." -ForegroundColor Green

# --- Summary ---
Write-Host "`n=== Cleanup Complete ===" -ForegroundColor Cyan

if ($SkippedFiles.Count -gt 0) {
    Write-Host "`nSkipped $($SkippedFiles.Count) locked file(s):" -ForegroundColor DarkYellow
    foreach ($f in $SkippedFiles) {
        Write-Host "  SKIPPED: $f" -ForegroundColor Red
    }
    Write-Host "`nThese files are held by a running process. Reboot and re-run to clear them.`n" -ForegroundColor DarkYellow
} else {
    Write-Host "No files were skipped. Full cleanup successful.`n" -ForegroundColor Green
}