# Import-BoundarytoMCM

A PowerShell script that bulk-imports IP Range Boundaries into **Microsoft Endpoint Configuration Manager (MECM/SCCM)** from a CSV file and automatically adds them to a specified Boundary Group.

This script was generated with the assistance of AI and was reviewed and verified by Pablo A.

## Features

- Reads IP range data from a simple CSV file — no extra modules required
- Creates IP Range boundaries in MECM automatically
- Creates the target Boundary Group if it does not already exist
- Skips duplicate boundaries and adds them to the group without errors
- Provides a summary report of successes, failures, and skipped rows

## Prerequisites

- Windows machine with the **MECM Admin Console** installed
- PowerShell run with sufficient permissions to manage MECM
- The `ConfigurationManager` PowerShell module (installed with the MECM console)

## CSV File Format

The CSV must include a header row. Column names are configurable in the script's **CONFIGURATION** section.

| StartIP     | EndIP         | BoundaryName |
|-------------|---------------|--------------|
| 10.0.0.1    | 10.0.0.254    | Site-A       |
| 192.168.1.1 | 192.168.1.254 | Site-B       |

> The `BoundaryName` column is optional. If omitted or blank, the script auto-generates a name in the format `IPRange-<StartIP>-<EndIP>`.

## Configuration

Edit the variables at the top of `Import-BoundarytoMCM.ps1` before running:

```powershell
$SiteCode          = "PS1"                          # Your MECM site code
$SiteServer        = "your-sccm-server.domain.com"  # Your MECM site server FQDN
$CsvFilePath       = "C:\Temp\IPRanges.csv"         # Path to your CSV file
$StartIPColumn     = "StartIP"                      # CSV column header for start IP
$EndIPColumn       = "EndIP"                        # CSV column header for end IP
$NameColumn        = "BoundaryName"                 # CSV column header for boundary name
$BoundaryGroupName = "My Boundary Group"            # Boundary group to add boundaries to
```

## Usage

```powershell
# Run from a machine with the MECM console installed
.\Import-BoundarytoMCM.ps1
```

## Output

The script prints colour-coded status for each boundary and ends with a summary:

```
========================================
  SUMMARY
========================================
  Total rows processed : 25
  Successful           : 24
  Failed               : 0
  Skipped (bad data)   : 1
========================================
```

## License

This project is licensed under the [MIT License](LICENSE).
