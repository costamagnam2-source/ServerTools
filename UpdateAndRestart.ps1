<#
.SYNOPSIS
    Windows Update Script - Automatically install updates and restart
.DESCRIPTION
    This script waits for a specified time, checks for Windows updates,
    asks about optional updates, and reboots based on user preference.
    
    Author: Marco Costamagna
    Email: costamagna.m2@gmail.com
    Version: 1.0
    Date: 2026-07-05

.LICENSE
    This script is free to use, modify, and redistribute.
    You may use it for personal or commercial purposes.
    
    If you distribute this script, please credit the original author:
    Marco Costamagna - costamagna.m2@gmail.com
    
    DISCLAIMER:
    This script is provided "AS IS" without warranty of any kind.
    The author is not responsible for any damage or data loss.
    Always test in a non-production environment first.
    Use at your own risk.
#>

# ======================================================
# CONFIGURATION
# ======================================================
$logFile = "$env:USERPROFILE\Desktop\WindowsUpdate_Log.txt"
$script:forceRebootChoice = $false  # Default: no forced reboot

# ======================================================
# LOG FUNCTION
# ======================================================
function Write-Log {
    param([string]$Message)
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logEntry = "$timestamp - $Message"
    $logEntry | Out-File -FilePath $logFile -Append
    Write-Host $logEntry
}

function Write-ColorfulMessage {
    param([string]$Message, [string]$Color = "Yellow")
    Write-Host $Message -ForegroundColor $Color
}

# ======================================================
# FUNCTION: CHECK UPDATES AND ASK FOR OPTIONAL ONES
# ======================================================
function Check-And-Get-Updates {
    Write-ColorfulMessage "Checking for available updates..." "Yellow"
    Write-Log "Checking for available updates..."
    
    try {
        # Get all available updates (both required and optional)
        $allUpdates = Get-WindowsUpdate -Criteria "IsHidden=0 and IsInstalled=0 and Type='Software'"
        
        # Check if $allUpdates is null or empty
        if ($allUpdates -eq $null -or $allUpdates.Count -eq 0) {
            Write-ColorfulMessage "No updates found. System is already up to date." "Green"
            Write-Log "No updates found."
            return $null
        }
        
        # Separate required vs optional updates
        $requiredUpdates = @()
        $optionalUpdates = @()
        
        foreach ($update in $allUpdates) {
            # Check if it's an optional update (common indicators)
            $isOptional = $false
            
            # Check title for optional keywords
            if ($update.Title -match "(?i)optional|preview|driver|recommended") {
                $isOptional = $true
            }
            
            # Check if it's a driver update
            if ($update.Categories -match "(?i)driver|hardware") {
                $isOptional = $true
            }
            
            if ($isOptional) {
                $optionalUpdates += $update
            } else {
                $requiredUpdates += $update
            }
        }
        
        # Display all updates with colors
        Write-Host ""
        Write-ColorfulMessage "=== UPDATES FOUND ===" "Cyan"
        Write-Host ""
        
        # Show required updates in GREEN
        if ($requiredUpdates.Count -gt 0) {
            Write-ColorfulMessage "IMPORTANT UPDATES ($($requiredUpdates.Count)):" "Green"
            foreach ($update in $requiredUpdates) {
                Write-Host "  - $($update.Title)" -ForegroundColor Green
                Write-Log "  [IMPORTANT] $($update.Title) (KB$($update.KB))"
            }
        }
        
        # Show optional updates in YELLOW
        if ($optionalUpdates.Count -gt 0) {
            Write-Host ""
            Write-ColorfulMessage "OPTIONAL UPDATES ($($optionalUpdates.Count)):" "Yellow"
            foreach ($update in $optionalUpdates) {
                Write-Host "  - $($update.Title)" -ForegroundColor Yellow
                Write-Log "  [OPTIONAL] $($update.Title) (KB$($update.KB))"
            }
            
            Write-Host ""
            Write-ColorfulMessage "NOTE: Optional updates are usually previews, drivers, or recommended updates." "Cyan"
            Write-ColorfulMessage "      They are not critical but may improve performance or add features." "Cyan"
            Write-Host ""
            
            $installOptional = Read-Host -Prompt "Do you want to install optional updates as well? (Y/N)"
            
            if ($installOptional -eq 'Y' -or $installOptional -eq 'y') {
                Write-ColorfulMessage "Optional updates will be installed." "Green"
                Write-Log "User chose to install optional updates."
                return $allUpdates
            } else {
                Write-ColorfulMessage "Optional updates will be skipped." "Yellow"
                Write-Log "User chose to skip optional updates."
                return $requiredUpdates
            }
        }
        
        # Only required updates found
        Write-Host ""
        Write-ColorfulMessage "No optional updates found." "Green"
        Write-Log "No optional updates found."
        return $requiredUpdates
        
    } catch {
        Write-Log "ERROR during update check: $_"
        Write-ColorfulMessage "ERROR: Unable to check updates: $_" "Red"
        return $null
    }
}

# ======================================================
# FUNCTION: ASK FOR FORCED REBOOT
# ======================================================
function Ask-ForcedReboot {
    Write-Host ""
    Write-ColorfulMessage "=== REBOOT OPTION ===" "Cyan"
    Write-Host ""
    Write-Host "Do you want to force a reboot at the end of the script" -ForegroundColor White
    Write-Host "even if no updates are installed?" -ForegroundColor White
    Write-Host ""
    Write-Host "  [Y] - Force reboot always (recommended for maintenance)" -ForegroundColor Gray
    Write-Host "  [N] - Reboot only if updates were installed" -ForegroundColor Gray
    Write-Host ""
    
    do {
        $rebootChoice = Read-Host -Prompt "Choose [Y/N]"
        
        if ($rebootChoice -eq 'Y' -or $rebootChoice -eq 'y') {
            $script:forceRebootChoice = $true
            Write-ColorfulMessage "Forced reboot selected. PC will restart regardless of updates." "Green"
            Write-Log "User chose forced reboot."
            $validChoice = $true
        } elseif ($rebootChoice -eq 'N' -or $rebootChoice -eq 'n') {
            $script:forceRebootChoice = $false
            Write-ColorfulMessage "Conditional reboot selected. PC will restart only if updates were installed." "Yellow"
            Write-Log "User chose conditional reboot."
            $validChoice = $true
        } else {
            Write-ColorfulMessage "ERROR: Invalid choice. Enter Y or N." "Red"
            $validChoice = $false
        }
    } while (-not $validChoice)
}

# ======================================================
# FUNCTION: PERFORM REBOOT
# ======================================================
function Perform-Reboot {
    Write-Host ""
    Write-ColorfulMessage "=== RESTARTING ===" "Cyan"
    Write-Log "Restarting..."

    # Countdown 5 seconds
    for ($i = 5; $i -gt 0; $i--) {
        Write-Host "`rRestarting in $i seconds..." -NoNewline -ForegroundColor Red
        Start-Sleep -Seconds 1
    }
    Write-Host ""

    try {
        # Method 1: shutdown.exe (most reliable)
        $shutdownPath = "$env:WINDIR\System32\shutdown.exe"
        if (Test-Path $shutdownPath) {
            & $shutdownPath -r -f -t 0
            Write-Log "shutdown.exe command executed."
        } else {
            # Method 2: Start-Process fallback
            Start-Process -FilePath "shutdown.exe" -ArgumentList "-r -f -t 0" -Wait -NoNewWindow
            Write-Log "shutdown.exe (Start-Process) executed."
        }
    } catch {
        Write-Log "ERROR during shutdown.exe: $_"
        Write-ColorfulMessage "ERROR: Unable to restart using shutdown.exe. Trying Restart-Computer..." "Red"
        try {
            Restart-Computer -Force -ErrorAction Stop
            Write-Log "Restart-Computer executed."
        } catch {
            Write-Log "CRITICAL ERROR: Unable to restart: $_"
            Write-ColorfulMessage "ERROR: Unable to restart. Please restart manually." "Red"
            Write-Host "Press any key to exit..."
            Read-Host
            exit 1
        }
    }
}

# ======================================================
# SCRIPT START
# ======================================================
Clear-Host
Write-ColorfulMessage "========================================" "Cyan"
Write-ColorfulMessage "   WINDOWS UPDATE SCRIPT   " "Green"
Write-ColorfulMessage "========================================" "Cyan"
Write-Host ""

Write-ColorfulMessage "This script will perform the following operations:" "White"
Write-Host "  1. Wait for the time you specify (in minutes or hours)" -ForegroundColor Gray
Write-Host "  2. Check available updates (important and optional)" -ForegroundColor Gray
Write-Host "  3. Ask confirmation for optional updates" -ForegroundColor Gray
Write-Host "  4. Install ALL selected Windows updates" -ForegroundColor Gray
Write-Host "  5. Restart the PC (based on your choice)" -ForegroundColor Gray
Write-Host ""

# ======================================================
# TIME REQUEST (MINUTES OR HOURS)
# ======================================================

# Ask for minutes or hours
do {
    Write-Host "Choose the unit of measurement:" -ForegroundColor White
    Write-Host "  [M] - Minutes" -ForegroundColor Gray
    Write-Host "  [H] - Hours" -ForegroundColor Gray
    Write-Host ""
    
    $unitChoice = Read-Host -Prompt "Choose [M/H]"
    
    if ($unitChoice -eq 'M' -or $unitChoice -eq 'm') {
        $unit = "minutes"
        $unitLabel = "minutes"
        $validChoice = $true
        Write-ColorfulMessage "Unit selected: MINUTES" "Yellow"
    } elseif ($unitChoice -eq 'H' -or $unitChoice -eq 'h') {
        $unit = "hours"
        $unitLabel = "hours"
        $validChoice = $true
        Write-ColorfulMessage "Unit selected: HOURS" "Yellow"
    } else {
        Write-ColorfulMessage "ERROR: Invalid choice. Enter M or H." "Red"
        $validChoice = $false
    }
} while (-not $validChoice)

Write-Host ""

# Ask for the number
do {
    $timeInput = Read-Host -Prompt "How many $unit do you want to wait before updating?"
    
    if ($timeInput -match '^\d+$') {
        $timeValue = [int]$timeInput
        if ($timeValue -gt 0) {
            $validInput = $true
        } else {
            Write-ColorfulMessage "ERROR: Enter a number greater than 0." "Red"
            $validInput = $false
        }
    } else {
        Write-ColorfulMessage "ERROR: Enter a valid number." "Red"
        $validInput = $false
    }
} while (-not $validInput)

# Convert to seconds
if ($unit -eq "minutes") {
    $waitTimeSeconds = $timeValue * 60
    $waitTimeDisplay = "$timeValue minutes"
} else {
    $waitTimeSeconds = $timeValue * 3600
    $waitTimeDisplay = "$timeValue hours"
}

$executionTime = (Get-Date).AddSeconds($waitTimeSeconds)

# ======================================================
# ASK FOR FORCED REBOOT
# ======================================================
Ask-ForcedReboot

# ======================================================
# USER CONFIRMATION
# ======================================================
Write-Host ""
Write-ColorfulMessage "=== SUMMARY ===" "Cyan"
Write-Host "Waiting time: " -NoNewline -ForegroundColor White
Write-ColorfulMessage "$waitTimeDisplay" "Yellow"
Write-Host "Update will start approximately at: " -NoNewline -ForegroundColor White
Write-ColorfulMessage "$($executionTime.ToString('dddd dd MMMM yyyy HH:mm'))" "Yellow"
Write-Host "Reboot mode: " -NoNewline -ForegroundColor White
if ($script:forceRebootChoice) {
    Write-ColorfulMessage "FORCED (always reboot)" "Red"
} else {
    Write-ColorfulMessage "CONDITIONAL (only if updates installed)" "Green"
}
Write-Host ""

$confirm = Read-Host -Prompt "Do you want to proceed? (Y/N)"
if ($confirm -ne 'Y' -and $confirm -ne 'y') {
    Write-ColorfulMessage "Operation cancelled by user." "Red"
    Write-Host "Press any key to exit..."
    Read-Host
    exit 0
}

Write-Host ""
Write-ColorfulMessage "Script started! THE PC WILL RESTART AFTER $waitTimeDisplay." "Green"
Write-ColorfulMessage "To cancel, close this window or press CTRL+C." "Yellow"
Write-Host ""

# ======================================================
# START LOG AND WAIT
# ======================================================
Write-Log "=== WINDOWS UPDATE SCRIPT STARTED ==="
Write-Log "Waiting time requested: $waitTimeDisplay"
Write-Log "Wait start time: $(Get-Date)"
Write-Log "Restart scheduled for: $executionTime"
Write-Log "Reboot mode: $(if ($script:forceRebootChoice) {'FORCED'} else {'CONDITIONAL'})"

# Show a simple countdown every 1 second (updated on the same line)
$remaining = $waitTimeSeconds
$updateInterval = 1  # update every 1 second

# Write the initial message and keep it visible
Write-ColorfulMessage "Waiting for $waitTimeDisplay..." "Cyan"
Write-Host "Time remaining: " -NoNewline -ForegroundColor Cyan

while ($remaining -gt 0) {
    # Calculate remaining time in readable format
    if ($unit -eq "minutes") {
        $remainingMinutes = [math]::Ceiling($remaining / 60)
        $timeString = "$remainingMinutes minutes"
    } else {
        $remainingHours = [math]::Floor($remaining / 3600)
        $remainingMinutes = [math]::Floor(($remaining % 3600) / 60)
        $remainingSeconds = $remaining % 60
        $timeString = "$remainingHours hours, $remainingMinutes minutes, $remainingSeconds seconds"
    }
    
    # Clear the current line and write the new time on the same line
    Write-Host "`rTime remaining: $timeString" -NoNewline -ForegroundColor Cyan
    
    if ($remaining -lt $updateInterval) {
        Start-Sleep -Seconds $remaining
        $remaining = 0
    } else {
        Start-Sleep -Seconds $updateInterval
        $remaining -= $updateInterval
    }
}

# Move to a new line after the countdown finishes
Write-Host ""
Write-Host ""

Write-Log "=== TIME EXPIRED ==="
Write-Log "Current time: $(Get-Date)"

# ======================================================
# CHECK AND INSTALL PSWINDOWSUPDATE MODULE (WITH CONFIRMATION)
# ======================================================
Write-ColorfulMessage "=== PREPARING INSTALLATION ===" "Cyan"
Write-Log "Checking PSWindowsUpdate module..."

try {
    $module = Get-Module -ListAvailable -Name PSWindowsUpdate
    
    if (-not $module) {
        # MODULE NOT FOUND - ASK FOR CONFIRMATION
        Write-Host ""
        Write-ColorfulMessage "WARNING: PSWindowsUpdate MODULE NOT FOUND" "Yellow"
        Write-Host ""
        Write-Host "To install Windows updates, I need:" -ForegroundColor White
        Write-Host "  PSWindowsUpdate - PowerShell module to manage updates" -ForegroundColor Gray
        Write-Host ""
        Write-Host "What does installing the module involve?" -ForegroundColor White
        Write-Host "  It will be downloaded from the internet (from PowerShell Gallery)" -ForegroundColor Gray
        Write-Host "  It will be installed only for the current user" -ForegroundColor Gray
        Write-Host "  It is safe and widely used" -ForegroundColor Gray
        Write-Host "  It may take 1-2 minutes" -ForegroundColor Gray
        Write-Host ""
        
        $installModule = Read-Host -Prompt "Do you want to install the PSWindowsUpdate module to continue? (Y/N)"
        
        if ($installModule -ne 'Y' -and $installModule -ne 'y') {
            Write-ColorfulMessage "Module installation cancelled by user." "Red"
            Write-Log "Module installation cancelled by user. Script terminated."
            Write-Host "Press any key to exit..."
            Read-Host
            exit 0
        }
        
        Write-ColorfulMessage "Installing PSWindowsUpdate module..." "Yellow"
        Write-Log "Installing PSWindowsUpdate module (confirmed by user)..."
        Install-Module -Name PSWindowsUpdate -Force -AllowClobber -Scope CurrentUser -ErrorAction Stop
        Write-Log "Module installed successfully."
        Write-ColorfulMessage "PSWindowsUpdate module installed." "Green"
    } else {
        Write-Log "PSWindowsUpdate module already installed."
        Write-ColorfulMessage "PSWindowsUpdate module already installed." "Green"
    }
    
    # Import the module (required)
    Write-Log "Importing PSWindowsUpdate module..."
    Import-Module PSWindowsUpdate -Force -ErrorAction Stop
    Write-Log "Module imported successfully."
    Write-ColorfulMessage "PSWindowsUpdate module ready." "Green"
    
} catch {
    Write-Log "ERROR: Unable to install/import PSWindowsUpdate: $_"
    Write-ColorfulMessage "ERROR: Unable to continue." "Red"
    Write-Host ""
    Write-Host "Possible causes:" -ForegroundColor Yellow
    Write-Host "  - No internet connection" -ForegroundColor Gray
    Write-Host "  - Execution policy blocking the installation" -ForegroundColor Gray
    Write-Host "  - Insufficient permissions (run as administrator)" -ForegroundColor Gray
    Write-Host ""
    Write-Host "Press any key to exit..."
    Read-Host
    exit 1
}

# ======================================================
# CHECK UPDATES AND ASK FOR OPTIONAL ONES
# ======================================================
Write-Host ""
$updatesToInstall = Check-And-Get-Updates

# ======================================================
# DECIDE WHETHER TO REBOOT OR NOT
# ======================================================
$shouldReboot = $false

if ($updatesToInstall -eq $null -or $updatesToInstall.Count -eq 0) {
    # No updates selected
    Write-ColorfulMessage "No updates to install." "Yellow"
    Write-Log "No updates to install."
    
    if ($script:forceRebootChoice) {
        Write-ColorfulMessage "Forced reboot enabled. Restarting PC..." "Yellow"
        Write-Log "Forced reboot enabled. Restarting PC..."
        $shouldReboot = $true
    } else {
        Write-ColorfulMessage "Conditional reboot mode. No restart needed." "Green"
        Write-Log "Conditional reboot mode. No restart needed. Script terminated."
        Write-Host "Press any key to exit..."
        Read-Host
        exit 0
    }
} else {
    # Updates selected for installation
    Write-Host ""
    Write-ColorfulMessage "=== INSTALLING UPDATES ===" "Cyan"
    Write-Log "Installing $($updatesToInstall.Count) selected updates..."
    Write-ColorfulMessage "Installing $($updatesToInstall.Count) updates... Please wait." "Yellow"
    
    try {
        # Install only the selected updates
        $installResult = $updatesToInstall | Install-WindowsUpdate -AcceptAll -Verbose 2>&1
        $installResult | Out-File -FilePath $logFile -Append
        
        Write-Log "Installation completed."
        Write-ColorfulMessage "Installation completed successfully!" "Green"
        $shouldReboot = $true
        
    } catch {
        Write-Log "ERROR during installation: $_"
        Write-ColorfulMessage "ERROR during installation." "Red"
        Write-Host "Press any key to exit..."
        Read-Host
        exit 1
    }
}

# ======================================================
# RESTART (if needed)
# ======================================================
if ($shouldReboot) {
    Perform-Reboot
} else {
    Write-Log "No restart needed. Script terminated."
    Write-ColorfulMessage "Script completed. No restart needed." "Green"
    Write-Host "Press any key to exit..."
    Read-Host
}

Write-Log "=== SCRIPT TERMINATED ==="