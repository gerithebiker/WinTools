[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

## License

This project is licensed under the MIT License.
See the [LICENSE](LICENSE) file for details.

Copyright (c) 2026 Geri Laszlo (GeriTheBiker)

# WinTools

[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)
![Platform](https://img.shields.io/badge/Platform-Windows-blue)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-blue)

A collection of practical PowerShell utilities designed to simplify Windows administration, customization, maintenance, and everyday workflows.

Originally developed for personal use, WinTools is shared publicly in the hope that others may find these tools useful.

## Philosophy

- Keep things simple and transparent.
- Solve real-world problems.
- Preserve user control over the operating system.
- Minimize external dependencies.
- Support automation whenever practical.
- No telemetry, subscriptions, or unnecessary complexity.

## Available Tools

### Backup-StartMenu

**Version: 1.0.0**

A backup and restore utility for the classic Windows Start menu layout, particularly useful on Windows 11 systems running ExplorerPatcher.

Features:

- Graphical user interface and command-line operation.
- Timestamped backup snapshots.
- SHA256 integrity verification.
- Automatic pre-restore safety backups.
- WhatIf support.
- No administrative privileges normally required.

Launch the graphical interface:

```powershell
.\Backup-StartMenu.ps1
```

Create a backup from the command line:

```powershell
.\Backup-StartMenu.ps1 -Mode Backup
```

Display detailed documentation:

```powershell
Get-Help .\Backup-StartMenu.ps1 -Full
```

### Set-MousePointers

A PowerShell utility for customizing Windows mouse pointers.

## Requirements

- Microsoft Windows
- Windows PowerShell 5.1 or PowerShell 7, depending on the utility

Individual scripts may have additional requirements. Consult their built-in documentation before use.

## Security

Review scripts before executing them. Where available, verify Authenticode signatures and signed Git commits.

## Contributing

Suggestions, bug reports, improvements, and pull requests are welcome.

## Disclaimer

These utilities were originally developed for personal use and are provided as-is, without warranty. Always maintain appropriate backups before modifying system settings.

## License

This project is licensed under the MIT License. See the [LICENSE](LICENSE) file for details.

Copyright (c) 2026 Geri Laszlo (GeriTheBiker)