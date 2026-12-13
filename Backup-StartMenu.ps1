# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Geri Laszlo (GeriTheBiker)

#requires -Version 5.1
<#
.SYNOPSIS
    Backs up and restores the classic Windows Start menu layout
    using either a graphical user interface or a command-line interface.

.DESCRIPTION
    Backup-StartMenu is a standalone PowerShell utility designed to
    preserve and restore the classic Windows 10-style Start menu layout,
    including pinned tiles, tile groups, and their arrangement.

    It is particularly useful on Windows 11 systems running ExplorerPatcher,
    where Windows updates, application crashes, or configuration changes
    may result in the loss of a customized Start menu layout.

    The script supports both interactive GUI-based operation and
    unattended command-line execution.

    BACKUP FEATURES:
        - Automatic creation of the backup directory.
        - Timestamped snapshots with unique identifiers.
        - Targeted export of Start menu layout and tile registry keys.
        - Full CloudStore registry export for emergency recovery.
        - Backup of DefaultLayouts.xml, when available.
        - Backup of ExplorerPatcher registry settings, when available.
        - JSON manifest containing snapshot metadata.
        - SHA256 integrity hashes for targeted registry exports.
        - Computer name and user SID identification.

    RESTORE FEATURES:
        - Automatic discovery of available backup snapshots.
        - Validation of backup schema, computer name, and user SID.
        - SHA256 integrity verification before registry modification.
        - Registry key and registry section validation.
        - Automatic safety backup before restoration.
        - Non-destructive merge-based registry restoration.
        - Restart of StartMenuExperienceHost in the current session.
        - WhatIf support for validation without modifying the registry.

    GRAPHICAL USER INTERFACE:
        - Backup and Restore operation selection.
        - Automatic discovery of compatible snapshots.
        - Chronological snapshot listing, newest first.
        - Support for regular and pre-restore safety backups.
        - Manual refresh of available snapshots.
        - WhatIf enabled by default when selecting Restore.
        - Confirmation dialog before actual restoration.
        - Integrated operation output and error reporting.

    When launched without an explicit operation, the script displays
    the graphical user interface. Explicit command-line operations
    can be used for automation and scheduled backups.

.PARAMETER Mode
    Specifies the command-line operation to perform.

    Backup:
        Creates a new timestamped Start menu backup.

    Restore:
        Validates and restores an existing backup snapshot.
        Requires the BackupFolder parameter.

.PARAMETER BackupRoot
    Specifies the root directory used to store backup snapshots.

    Defaults to the current user's Documents\StartMenuBackups directory.
    The directory is created automatically when a backup is performed.

.PARAMETER BackupFolder
    Specifies the full path to an existing backup snapshot directory
    containing a valid manifest.json file.

    Required when Mode is set to Restore.

.PARAMETER WhatIf
    Displays the operation that would be performed without applying
    any changes.

    In Restore mode, the backup manifest, file hashes, and registry
    sections are validated without importing registry data, creating
    a safety backup, or restarting the Start menu process.

.PARAMETER Confirm
    Prompts for confirmation before performing the requested
    command-line backup or restore operation.

.EXAMPLE
    .\Backup-StartMenu.ps1

    Launches the graphical user interface using the default
    backup directory.

.EXAMPLE
    .\Backup-StartMenu.ps1 -Mode Backup

    Creates a new Start menu backup without launching the GUI.
    Suitable for scheduled tasks and automation.

.EXAMPLE
    .\Backup-StartMenu.ps1 -BackupRoot "D:\Backups\StartMenu"

    Launches the GUI using a custom backup directory.

.EXAMPLE
    .\Backup-StartMenu.ps1 -Mode Backup `
        -BackupRoot "D:\Backups\StartMenu"

    Creates a backup in the specified directory.

.EXAMPLE
    .\Backup-StartMenu.ps1 -Mode Restore `
        -BackupFolder "D:\Backups\StartMenu\Backup-2026-12-13_09-30-00-a1b2c3" `
        -WhatIf

    Validates the selected backup without modifying the system.

.EXAMPLE
    .\Backup-StartMenu.ps1 -Mode Restore `
        -BackupFolder "D:\Backups\StartMenu\Backup-2026-12-13_09-30-00-a1b2c3"

    Creates a safety backup of the current Start menu layout and
    restores the selected snapshot.

.INPUTS
    None. This script does not accept pipeline input.

.OUTPUTS
    Backup snapshot directories, registry export files, JSON manifests,
    and optional layout XML files.

    Operational status, validation results, warnings, and errors are
    displayed in the console or the graphical user interface.

.NOTES
    File Name       : Backup-StartMenu.ps1
    Author          : Geri Laszlo (GeriTheBiker)
    Version         : 1.0.0
    Created         : 2026-12-12
    Last Modified   : 2026-12-13
    Repository      : WinTools
    PowerShell      : Windows PowerShell 5.1 / PowerShell 7
    Platform        : Microsoft Windows
    Dependencies    : Windows Forms (GUI mode), Windows Registry,
                      reg.exe
    Privileges      : Standard user; elevation is normally not required
    External Modules: None

    TESTED ENVIRONMENT:
        Windows 11
        ExplorerPatcher 26100.9711.71.3

        Backup, restore, and graphical user interface successfully
        tested by the author.

    SECURITY CONSIDERATIONS:
        - Use only trusted backup snapshots.
        - Backup manifests and SHA256 hashes provide integrity checking,
          not cryptographic authentication.
        - Automatic restoration is restricted to the original
          computer and Windows user account.
        - Backup files may contain user-specific registry information
          and should be stored in a secure location.

    LIMITATIONS:
        - Designed for the classic Windows 10-style Start menu.
        - Does not restore the native Windows 11 Start menu layout.
        - Restoration uses a registry merge rather than a full replacement.
        - Existing registry entries are not explicitly deleted.
        - Newly created layout entries may survive restoration.
        - Full CloudStore exports, DefaultLayouts.xml, and ExplorerPatcher
          settings are retained for reference and manual recovery only.
        - Signing out and signing back in may be required after restoration.
        - Future Windows or ExplorerPatcher updates may affect compatibility.

    VERSION HISTORY:
        1.0.0 - 2026-12-13
            Initial public release.
            Classic Start menu backup and restore engine.
            Windows Forms graphical user interface.
            Command-line automation support.
            Snapshot integrity validation.
            Automatic pre-restore safety backups.
            WhatIf and Confirm support.

.LINK
    https://github.com/gerithebiker/WinTools

.LINK
    https://github.com/valinet/ExplorerPatcher

.LINK
    https://github.com/valinet/ExplorerPatcher/discussions/2620
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet('Backup','Restore')]
    [string]$Mode = 'Backup',
    [string]$BackupRoot = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'StartMenuBackups'),
    [string]$BackupFolder
)

$ErrorActionPreference = 'Stop'
$cloud = 'HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\CloudStore'
$ep = 'HKEY_CURRENT_USER\Software\ExplorerPatcher'
$xml = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows\Shell\DefaultLayouts.xml'
$tilePattern = '(?:^|\$)start\.(?:tilegrid|layout)(?:\$|$)'
$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$regExe = Join-Path $env:SystemRoot 'System32\reg.exe'

function Export-Key {
    param([string]$Key, [string]$Destination)
    & $regExe export $Key $Destination /y | Out-Null
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $Destination -PathType Leaf)) {
        throw "Registry export failed: $Key"
    }
}

function Get-TileKeys {
    # Match the logical name, never hard-code the account-specific GUID.
    Get-ChildItem -LiteralPath "Registry::$cloud\Store" -Recurse |
        Where-Object { $_.PSChildName -match $tilePattern } |
        Select-Object -ExpandProperty Name -Unique
}

function New-Backup {
    param([string]$Prefix = 'Backup')
    $name = '{0}-{1}-{2}' -f $Prefix, (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'), ([guid]::NewGuid().ToString('N').Substring(0,6))
    $dir = Join-Path $BackupRoot $name
    New-Item -ItemType Directory -Path $dir -Force | Out-Null

    Export-Key $cloud (Join-Path $dir 'CloudStore-full.reg')
    $entries = @()
    $keys = @(Get-TileKeys)
    for ($i = 0; $i -lt $keys.Count; $i++) {
        $file = 'Tile-{0:D3}.reg' -f ($i + 1)
        $path = Join-Path $dir $file
        Export-Key $keys[$i] $path
        $entries += [pscustomobject]@{
            Key = $keys[$i]; File = $file
            SHA256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        }
    }
    if (Test-Path -LiteralPath $xml -PathType Leaf) {
        Copy-Item -LiteralPath $xml -Destination (Join-Path $dir 'DefaultLayouts.xml')
    }
    if (Test-Path -LiteralPath "Registry::$ep") {
        Export-Key $ep (Join-Path $dir 'ExplorerPatcher-settings.reg')
    }
    $manifest = [ordered]@{
        Schema = 1; Computer = $env:COMPUTERNAME; UserSID = $identity.User.Value
        Created = (Get-Date).ToString('o'); TileKeys = @($entries)
    }
    $manifest | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $dir 'manifest.json') -Encoding UTF8
    Write-Host "Backup folder: $dir"
    Write-Host "Targeted Start menu registry keys: $($entries.Count)"
    if ($entries.Count -eq 0) {
        Write-Warning 'Full backup saved, but no classic Start tile keys were detected. Automatic restore is not available from this snapshot.'
    } else {
        Write-Host 'Backup completed.' -ForegroundColor Green
    }
    return $dir
}

# Launch the interactive front end when no operation is explicitly requested.
function Show-StartMenuGui {
    param([string]$ScriptPath, [string]$Root)

    Add-Type -AssemblyName System.Windows.Forms
    Add-Type -AssemblyName System.Drawing
    [System.Windows.Forms.Application]::EnableVisualStyles()

    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'Start Menu Backup & Restore'
    $form.StartPosition = 'CenterScreen'
    $form.ClientSize = New-Object System.Drawing.Size(740, 540)
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.AutoScaleMode = 'Dpi'
    $form.Font = New-Object System.Drawing.Font('Segoe UI', 10)

    function Add-GuiControl {
        param($Control, [int]$X, [int]$Y, [int]$Width, [int]$Height, $Parent = $form)
        $Control.Location = New-Object System.Drawing.Point($X, $Y)
        $Control.Size = New-Object System.Drawing.Size($Width, $Height)
        $Parent.Controls.Add($Control)
    }

    $heading = New-Object System.Windows.Forms.Label
    $heading.Text = 'Start Menu Backup & Restore'
    $heading.Font = New-Object System.Drawing.Font('Segoe UI', 16, [System.Drawing.FontStyle]::Bold)
    Add-GuiControl $heading 18 12 704 36

    $rootLabel = New-Object System.Windows.Forms.Label
    $rootLabel.Text = 'Backup location'
    Add-GuiControl $rootLabel 20 56 160 22

    $rootBox = New-Object System.Windows.Forms.TextBox
    $rootBox.ReadOnly = $true
    $rootBox.Text = $Root
    Add-GuiControl $rootBox 20 80 700 26

    $modeGroup = New-Object System.Windows.Forms.GroupBox
    $modeGroup.Text = 'Operation'
    Add-GuiControl $modeGroup 20 118 700 62

    $backupRadio = New-Object System.Windows.Forms.RadioButton
    $backupRadio.Text = 'Backup'
    $backupRadio.Checked = $true
    Add-GuiControl $backupRadio 16 24 180 26 $modeGroup

    $restoreRadio = New-Object System.Windows.Forms.RadioButton
    $restoreRadio.Text = 'Restore'
    Add-GuiControl $restoreRadio 230 24 180 26 $modeGroup

    $snapshotLabel = New-Object System.Windows.Forms.Label
    $snapshotLabel.Text = 'Restore from snapshot (newest first)'
    Add-GuiControl $snapshotLabel 20 192 510 22

    $snapshotBox = New-Object System.Windows.Forms.ComboBox
    $snapshotBox.DropDownStyle = 'DropDownList'
    $snapshotBox.DropDownWidth = 700
    $snapshotBox.MaxDropDownItems = 14
    Add-GuiControl $snapshotBox 20 217 590 28

    $refreshButton = New-Object System.Windows.Forms.Button
    $refreshButton.Text = 'Refresh'
    Add-GuiControl $refreshButton 620 216 100 29

    $dryRun = New-Object System.Windows.Forms.CheckBox
    $dryRun.Text = 'WhatIf (validate only; do not write changes)'
    Add-GuiControl $dryRun 20 255 700 28

    $status = New-Object System.Windows.Forms.Label
    $status.Text = 'Ready.'
    $status.AutoEllipsis = $true
    Add-GuiControl $status 20 288 700 25

    $output = New-Object System.Windows.Forms.TextBox
    $output.Multiline = $true
    $output.ReadOnly = $true
    $output.ScrollBars = 'Both'
    $output.WordWrap = $false
    $output.Font = New-Object System.Drawing.Font('Consolas', 9)
    Add-GuiControl $output 20 319 700 159

    $runButton = New-Object System.Windows.Forms.Button
    $runButton.Text = 'Backup'
    Add-GuiControl $runButton 478 491 116 34

    $closeButton = New-Object System.Windows.Forms.Button
    $closeButton.Text = 'Close'
    Add-GuiControl $closeButton 604 491 116 34
    $form.CancelButton = $closeButton
    $closeButton.Add_Click({ $form.Close() })

    $snapshots = New-Object 'System.Collections.Generic.List[object]'
    $uiState = @{ Busy = $false }

    function Update-GuiControls {
        $isRestore = $restoreRadio.Checked
        $idle = -not $uiState.Busy
        $modeGroup.Enabled = $idle
        $snapshotLabel.Enabled = $isRestore -and $idle
        $snapshotBox.Enabled = $isRestore -and $idle
        $refreshButton.Enabled = $isRestore -and $idle
        $dryRun.Enabled = $isRestore -and $idle
        $closeButton.Enabled = $idle
        $runButton.Enabled = $idle -and (-not $isRestore -or $snapshotBox.SelectedIndex -ge 0)
        if (-not $isRestore) { $runButton.Text = 'Backup' }
        elseif ($dryRun.Checked) { $runButton.Text = 'Validate' }
        else { $runButton.Text = 'Restore' }
    }

    function Update-Snapshots {
        $previous = $null
        if ($snapshotBox.SelectedIndex -ge 0 -and $snapshotBox.SelectedIndex -lt $snapshots.Count) {
            $previous = $snapshots[$snapshotBox.SelectedIndex].Path
        }
        $snapshots.Clear()
        $snapshotBox.Items.Clear()
        $skipped = 0
        $found = @()
        if (Test-Path -LiteralPath $Root -PathType Container) {
            foreach ($folder in (Get-ChildItem -LiteralPath $Root -Directory)) {
                if ($folder.Name -notmatch '^(Backup|BeforeRestore)-') { continue }
                try {
                    $manifestPath = Join-Path $folder.FullName 'manifest.json'
                    $m = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
                    $entries = @($m.TileKeys | Where-Object { $_ })
                    if ($m.Schema -ne 1 -or $m.Computer -ne $env:COMPUTERNAME -or
                        $m.UserSID -ne $identity.User.Value -or $entries.Count -eq 0) {
                        throw 'Snapshot is not restorable for this user and computer.'
                    }
                    $created = [DateTimeOffset]::Parse([string]$m.Created)
                    $kind = if ($folder.Name -like 'BeforeRestore-*') { 'Safety backup' } else { 'Backup' }
                    $found += [pscustomobject]@{
                        Path = $folder.FullName
                        Created = $created
                        Label = ('{0}  |  {1}  |  {2} keys  |  {3}' -f $created.ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss'), $kind, $entries.Count, $folder.Name.Substring($folder.Name.LastIndexOf('-') + 1))
                    }
                } catch { $skipped++ }
            }
        }
        $index = 0
        $selectIndex = 0
        foreach ($snapshot in ($found | Sort-Object Created -Descending)) {
            $snapshots.Add($snapshot)
            [void]$snapshotBox.Items.Add($snapshot.Label)
            if ($snapshot.Path -eq $previous) { $selectIndex = $index }
            $index++
        }
        if ($snapshots.Count -gt 0) { $snapshotBox.SelectedIndex = $selectIndex }
        $status.Text = "Available snapshots: $($snapshots.Count). Skipped: $skipped."
        if ($snapshots.Count -eq 0) { $status.Text += ' Create a backup first.' }
        Update-GuiControls
    }

    $backupRadio.Add_CheckedChanged({
        if ($backupRadio.Checked) {
            $dryRun.Checked = $false
            Update-GuiControls
        }
    })
    $restoreRadio.Add_CheckedChanged({
        if ($restoreRadio.Checked) {
            $dryRun.Checked = $true
            Update-Snapshots
        }
    })
    $dryRun.Add_CheckedChanged({ Update-GuiControls })
    $snapshotBox.Add_SelectedIndexChanged({ Update-GuiControls })
    $refreshButton.Add_Click({ Update-Snapshots })
    $form.Add_FormClosing({ param($sender, $eventArgs) if ($uiState.Busy) { $eventArgs.Cancel = $true } })

    $runButton.Add_Click({
        if ($uiState.Busy) { return }
        $operation = if ($restoreRadio.Checked) { 'Restore' } else { 'Backup' }
        $isDryRun = $operation -eq 'Restore' -and $dryRun.Checked
        $arguments = @{ Mode = $operation; BackupRoot = $Root; WhatIf = $isDryRun; Confirm = $false }
        if ($operation -eq 'Restore') {
            if ($snapshotBox.SelectedIndex -lt 0) { return }
            $arguments.BackupFolder = $snapshots[$snapshotBox.SelectedIndex].Path
            if (-not $isDryRun) {
                $answer = [System.Windows.Forms.MessageBox]::Show(
                    $form,
                    "Restore this snapshot?`r`n$($arguments.BackupFolder)`r`n`r`nA safety backup will be created first.",
                    'Confirm restore', 'YesNo', 'Warning', 'Button2')
                if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return }
            }
        }
        $uiState.Busy = $true
        Update-GuiControls
        $output.Clear()
        $status.Text = 'Working...'
        $form.UseWaitCursor = $true
        $form.Refresh()
        $result = 'Operation finished. Review the output below.'
        try {
            $output.AppendText("Operation: $operation`r`nWhatIf: $isDryRun`r`n")
            if ($arguments.ContainsKey('BackupFolder')) { $output.AppendText("Snapshot: $($arguments.BackupFolder)`r`n") }
            # Invoke the unchanged CLI implementation in the same PowerShell session.
            & $ScriptPath @arguments *>&1 | ForEach-Object {
                $output.AppendText($_.ToString() + "`r`n")
            }
            if ($isDryRun) {
                $result = 'Validation passed. No changes made.'
                $output.AppendText("Validation passed. No registry changes or safety backup were made.`r`n")
            } elseif ($operation -eq 'Restore') {
                $result = 'Restore completed. Open Start to inspect your layout.'
            }
        } catch {
            $result = 'Operation failed. See the output below.'
            $output.AppendText("ERROR: $($_.Exception.Message)`r`n")
        } finally {
            $uiState.Busy = $false
            $form.UseWaitCursor = $false
            try { Update-Snapshots } catch { $output.AppendText("Refresh error: $($_.Exception.Message)`r`n") }
            $status.Text = $result
            Update-GuiControls
        }
    })

    try {
        Update-Snapshots
        [void]$form.ShowDialog()
    } finally { $form.Dispose() }
}

# Explicit CLI operations keep their original behavior for scheduled tasks.
# -WhatIf and -Confirm alone also retain the original default Backup mode.
if (-not $PSBoundParameters.ContainsKey('Mode') -and
    -not $PSBoundParameters.ContainsKey('WhatIf') -and
    -not $PSBoundParameters.ContainsKey('Confirm') -and
    -not $PSBoundParameters.ContainsKey('BackupFolder')) {
    Show-StartMenuGui -ScriptPath $PSCommandPath -Root $BackupRoot
    return
}

if ($Mode -eq 'Backup') {
    if ($PSCmdlet.ShouldProcess($BackupRoot, 'Create Start menu backup')) {
        $null = New-Backup
    }
    return
}

if (-not $BackupFolder) { throw 'Restore requires -BackupFolder.' }
$dir = (Resolve-Path -LiteralPath $BackupFolder).ProviderPath
$m = Get-Content -LiteralPath (Join-Path $dir 'manifest.json') -Raw | ConvertFrom-Json
if ($m.Schema -ne 1 -or $m.Computer -ne $env:COMPUTERNAME -or $m.UserSID -ne $identity.User.Value) {
    throw 'Unsupported manifest, different machine, or different user account.'
}
$entries = @($m.TileKeys | Where-Object { $_ })
if ($entries.Count -eq 0) { throw 'No targeted Start menu keys in the backup.' }
foreach ($entry in $entries) {
    if ($entry.File -notmatch '^Tile-\d{3,}\.reg$' -or
        -not $entry.Key.StartsWith("$cloud\Store\", [StringComparison]::OrdinalIgnoreCase) -or
        (($entry.Key -split '\\')[-1] -notmatch $tilePattern)) {
        throw 'Unexpected registry key or filename in manifest.'
    }
    $path = Join-Path $dir $entry.File
    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $entry.SHA256) {
        throw "Backup file hash mismatch: $path"
    }
    # Check that every exported registry section stays inside its declared key.
    $sections = @(Get-Content -LiteralPath $path | Where-Object { $_ -match '^\[' })
    if ($sections.Count -eq 0) { throw "No registry sections in $path" }
    foreach ($section in $sections) {
        if ($section -notmatch '^\[(.+)\]$') { throw "Invalid section in $path" }
        $key = $Matches[1]
        if ($key -ne $entry.Key -and -not $key.StartsWith(($entry.Key + '\'), [StringComparison]::OrdinalIgnoreCase)) {
            throw "Unexpected registry section: $key"
        }
    }
}

if (-not $PSCmdlet.ShouldProcess($dir, 'Back up current state and merge-restore Start tile registry keys')) { return }
$before = New-Backup -Prefix 'BeforeRestore'
Write-Host "Safety backup: $before"
$currentKeys = @(Get-TileKeys)
foreach ($entry in $entries) {
    if ($entry.Key -notin $currentKeys) {
        Write-Warning "Saved key not currently present; it will be recreated, but Windows may use a different layout key: $($entry.Key)"
    }
}
try {
    foreach ($entry in $entries) {
        & $regExe import (Join-Path $dir $entry.File) | Out-Null
        if ($LASTEXITCODE -ne 0) { throw "Registry import failed: $($entry.File)" }
    }
} catch {
    Write-Warning "Restore may be partial. Safety backup: $before"
    throw
}
# Refresh only the current session's Start process, not other users' processes.
$session = (Get-Process -Id $PID).SessionId
Get-Process -Name StartMenuExperienceHost -ErrorAction SilentlyContinue |
    Where-Object { $_.SessionId -eq $session } |
    Stop-Process -Force -ErrorAction SilentlyContinue
Write-Host 'Registry import completed. Open Start and inspect your layout.' -ForegroundColor Green
Write-Host 'If it is unchanged, sign out and sign in again. The full CloudStore and XML were not restored automatically.'
