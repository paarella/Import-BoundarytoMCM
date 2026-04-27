<#
.SYNOPSIS
    Creates MECM IP Range Boundaries from a CSV file and adds them to a Boundary Group.

.DESCRIPTION
    Reads IP ranges from a CSV file, creates boundaries in MECM,
    and adds them to a specified boundary group.

.NOTES
    - Run this script from a machine with the MECM Console installed.
    - Update the variables in the CONFIGURATION section to match your environment.
    - CSV file must have a header row matching the column name variables below.
#>

# ============================================================
# CONFIGURATION - Update these values for your environment
# ============================================================

$SiteCode        = "PS1"                              # Your MECM site code
$SiteServer      = "your-sccm-server.domain.com"      # Your MECM site server FQDN
$CsvFilePath     = "C:\Temp\IPRanges.csv"              # Path to your CSV file
$StartIPColumn   = "StartIP"                           # Column header for starting IP
$EndIPColumn     = "EndIP"                             # Column header for ending IP
$NameColumn      = "BoundaryName"                      # Column header for boundary name (optional)
$BoundaryGroupName = "My Boundary Group"               # Name of the boundary group to add to

# ============================================================
# IMPORT MECM MODULE
# ============================================================

try {
    # Import the ConfigurationManager module
    $CMModulePath = Join-Path $(Split-Path $env:SMS_ADMIN_UI_PATH -Parent) "ConfigurationManager.psd1"

    if (-not (Test-Path $CMModulePath)) {
        # Fallback: try the default install path
        $CMModulePath = "${env:ProgramFiles(x86)}\Microsoft Endpoint Manager\AdminConsole\bin\ConfigurationManager.psd1"
    }

    Import-Module $CMModulePath -ErrorAction Stop
    Write-Host "✅ ConfigurationManager module loaded successfully." -ForegroundColor Green
}
catch {
    Write-Error "❌ Failed to import ConfigurationManager module. Ensure the MECM console is installed."
    Write-Error $_.Exception.Message
    exit 1
}

# Connect to the MECM site drive
$SiteDrive = "$($SiteCode):\"
if (-not (Test-Path $SiteDrive)) {
    New-PSDrive -Name $SiteCode -PSProvider CMSite -Root $SiteServer -ErrorAction Stop | Out-Null
}
Set-Location $SiteDrive

# ============================================================
# READ CSV FILE
# ============================================================

try {
    if (-not (Test-Path $CsvFilePath)) {
        Write-Error "❌ CSV file not found: '$CsvFilePath'"
        exit 1
    }
    $IPRanges = Import-Csv -Path $CsvFilePath -ErrorAction Stop
    Write-Host "✅ Successfully read $($IPRanges.Count) rows from '$CsvFilePath'." -ForegroundColor Green
}
catch {
    Write-Error "❌ Failed to read CSV file: $($_.Exception.Message)"
    exit 1
}

# ============================================================
# VALIDATE / CREATE BOUNDARY GROUP
# ============================================================

$BoundaryGroup = Get-CMBoundaryGroup -Name $BoundaryGroupName -ErrorAction SilentlyContinue

if (-not $BoundaryGroup) {
    Write-Host "⚠️  Boundary Group '$BoundaryGroupName' not found. Creating it..." -ForegroundColor Yellow
    try {
        $BoundaryGroup = New-CMBoundaryGroup -Name $BoundaryGroupName -ErrorAction Stop
        Write-Host "✅ Boundary Group '$BoundaryGroupName' created successfully." -ForegroundColor Green
    }
    catch {
        Write-Error "❌ Failed to create Boundary Group: $($_.Exception.Message)"
        exit 1
    }
}
else {
    Write-Host "✅ Boundary Group '$BoundaryGroupName' already exists." -ForegroundColor Green
}

# ============================================================
# CREATE BOUNDARIES AND ADD TO BOUNDARY GROUP
# ============================================================

$SuccessCount = 0
$FailCount    = 0
$SkipCount    = 0

foreach ($Row in $IPRanges) {
    $StartIP = $Row.$StartIPColumn.Trim()
    $EndIP   = $Row.$EndIPColumn.Trim()

    # Use the name column if available; otherwise, auto-generate a name
    if ($NameColumn -and $Row.$NameColumn) {
        $BoundaryName = $Row.$NameColumn.Trim()
    }
    else {
        $BoundaryName = "IPRange-$StartIP-$EndIP"
    }

    # Validate that both IPs are present
    if ([String]::IsNullOrWhiteSpace($StartIP) -or :IsNullOrWhiteSpace($EndIP)) {
        Write-Warning "⚠️  Skipping row with missing IP data: StartIP='$StartIP', EndIP='$EndIP'"
        $SkipCount++
        continue
    }

    $IPRangeValue = "$StartIP-$EndIP"

    # Check if boundary already exists
    $ExistingBoundary = Get-CMBoundary | Where-Object {
        $_.BoundaryType -eq 3 -and $_.Value -eq $IPRangeValue
    }

    if ($ExistingBoundary) {
        Write-Host "⏭️  Boundary '$BoundaryName' ($IPRangeValue) already exists. Adding to group if not already a member..." -ForegroundColor Cyan
        $Boundary = $ExistingBoundary
    }
    else {
        # Create the boundary (Type 3 = IP Range)
        try {
            $Boundary = New-CMBoundary -DisplayName $BoundaryName `
                                        -BoundaryType IPRange `
                                        -Value $IPRangeValue `
                                        -ErrorAction Stop

            Write-Host "✅ Created boundary: '$BoundaryName' ($IPRangeValue)" -ForegroundColor Green
        }
        catch {
            Write-Error "❌ Failed to create boundary '$BoundaryName' ($IPRangeValue): $($_.Exception.Message)"
            $FailCount++
            continue
        }
    }

    # Add the boundary to the boundary group
    try {
        Add-CMBoundaryToGroup -BoundaryGroupId $BoundaryGroup.GroupID `
                              -BoundaryId $Boundary.BoundaryID `
                              -ErrorAction Stop

        Write-Host "   ➕ Added '$BoundaryName' to group '$BoundaryGroupName'." -ForegroundColor Green
        $SuccessCount++
    }
    catch {
        if ($_.Exception.Message -match "already exists") {
            Write-Host "   ℹ️  '$BoundaryName' is already a member of '$BoundaryGroupName'." -ForegroundColor Cyan
            $SuccessCount++
        }
        else {
            Write-Error "   ❌ Failed to add '$BoundaryName' to group: $($_.Exception.Message)"
            $FailCount++
        }
    }
}

# ============================================================
# SUMMARY
# ============================================================

Write-Host "`n========================================" -ForegroundColor White
Write-Host "  SUMMARY" -ForegroundColor White
Write-Host "========================================" -ForegroundColor White
Write-Host "  Total rows processed : $($IPRanges.Count)"
Write-Host "  Successful           : $SuccessCount" -ForegroundColor Green
Write-Host "  Failed               : $FailCount" -ForegroundColor Red
Write-Host "  Skipped (bad data)   : $SkipCount" -ForegroundColor Yellow
Write-Host "========================================`n" -ForegroundColor White

# Return to the filesystem drive
Set-Location $env:SystemDrive