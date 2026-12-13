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

# SIG # Begin signature block
# MIIdQwYJKoZIhvcNAQcCoIIdNDCCHTACAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCBS4Q9z/XnYLAnS
# dj6/H1WdSqsqyvL5Xhrc6CwFhgbyYKCCF4EwggRDMIICK6ADAgECAhQUrKxJn3uu
# k6sFl/FdKppfGZB2ADANBgkqhkiG9w0BAQsFADAkMSIwIAYDVQQDDBlHZXJpIENv
# ZGUgU2lnbmluZyBSb290IENBMB4XDTI2MTIxMzA1MDI0N1oXDTI4MTIxMjA1MDI0
# N1owHDEaMBgGA1UEAwwRR2VyaSBDb2RlIFNpZ25pbmcwggEiMA0GCSqGSIb3DQEB
# AQUAA4IBDwAwggEKAoIBAQCgS6Q3akm0x7WWka1WcCGg5YNoACE/vOemVFrN7FNl
# ddP5fmjQnVWFe8JfgZ5iwXuYCEu9ydFl0rNOwLwNWUT59j6hOt9tjE46l/rKyu0y
# EKGG0K6SitCJVCGISKnPdfE9Ionj3dfYLsOTM/mWAVaIbyeK3S+mue+xL8cDzyy7
# UOOSLmHevmNSgCRO24j5wLpbGREgBNCGKJboojSisixEmgy7UUoWnh/0axGF2vpo
# jqJA/ZT6iMDj6hacDanehTVae9YJ3W7MifvT78j9t0tzee81ah00vSfOKvc0HQsd
# VSI3Yadxwv9YhVojRF9GFMv/QMkT5gEyTn5mqdTykTgpAgMBAAGjdTBzMAwGA1Ud
# EwEB/wQCMAAwDgYDVR0PAQH/BAQDAgeAMBMGA1UdJQQMMAoGCCsGAQUFBwMDMB0G
# A1UdDgQWBBTuGQkGTGPjqnMqlGrjnXhZkoe23jAfBgNVHSMEGDAWgBT0iok2Qa6p
# LTwWFDOgr0JQn1um3TANBgkqhkiG9w0BAQsFAAOCAgEAH5csAWTzAcVg7yy1gIRu
# GLV1Hzx+qhpm9vVeXtJLgcjF56ySEiBeagZpcFkbmBOWmthV0IfJGVoJ6Dmo/cIl
# zIaxH784DJILysqJBjVfTw9Ls1JyHiwdzMyy9RNZUMbJmaCoBwnH0+//8rMSJRvL
# G+Buwc62d7of8YKuxStv2xHZI3ttVYK0J4YtizfFTsVdHtvOj4ebXvS9Rr2bpoqj
# A5r4ANmtbQEAeWBwLWOTI38FF61JwLG+l7eia15MdE6Hro+OB8D7zw0UOtR6zDZ9
# hyU66OPRIiftIV4MxAXdZayHzoW1TsVKDQjQ26/7qJuAprvYNHxWCEzqNDeURgQh
# lz5Vy8Yxs4TQdivHPGEIeLJX7J2Vl85M4kJUd8lIgpP4710qQvrTPVrMNLxF3EBK
# 115Kk8xb/0N6gQzsC0RBhUMIB51Y6cu/7jI1uhT/qxpuQBnlfKKAobeRcNlFHUar
# Qrbnqps7AkMnt6DpWM1qs0hoNFTgbWiJ3UR/I5XPabIkE+ltNufzbzQRGA82c9js
# +DrGAuD1siuHG1OJ2qlqTdcJj8SMY1nshJGHB8qvMemGZOivmXWq+NLTOT2n8Ett
# 7ah/AV/7rnLyzUkbBQcIXuMhq8VM3j4Heg9COBPV6YfW8347wV5y8V49IdrpERVZ
# CUHwGrNW1Vcfmvhvg7JDEWUwggWNMIIEdaADAgECAhAOmxiO+dAt5+/bUOIIQBha
# MA0GCSqGSIb3DQEBDAUAMGUxCzAJBgNVBAYTAlVTMRUwEwYDVQQKEwxEaWdpQ2Vy
# dCBJbmMxGTAXBgNVBAsTEHd3dy5kaWdpY2VydC5jb20xJDAiBgNVBAMTG0RpZ2lD
# ZXJ0IEFzc3VyZWQgSUQgUm9vdCBDQTAeFw0yMjA4MDEwMDAwMDBaFw0zMTExMDky
# MzU5NTlaMGIxCzAJBgNVBAYTAlVTMRUwEwYDVQQKEwxEaWdpQ2VydCBJbmMxGTAX
# BgNVBAsTEHd3dy5kaWdpY2VydC5jb20xITAfBgNVBAMTGERpZ2lDZXJ0IFRydXN0
# ZWQgUm9vdCBHNDCCAiIwDQYJKoZIhvcNAQEBBQADggIPADCCAgoCggIBAL/mkHNo
# 3rvkXUo8MCIwaTPswqclLskhPfKK2FnC4SmnPVirdprNrnsbhA3EMB/zG6Q4FutW
# xpdtHauyefLKEdLkX9YFPFIPUh/GnhWlfr6fqVcWWVVyr2iTcMKyunWZanMylNEQ
# RBAu34LzB4TmdDttceItDBvuINXJIB1jKS3O7F5OyJP4IWGbNOsFxl7sWxq868nP
# zaw0QF+xembud8hIqGZXV59UWI4MK7dPpzDZVu7Ke13jrclPXuU15zHL2pNe3I6P
# gNq2kZhAkHnDeMe2scS1ahg4AxCN2NQ3pC4FfYj1gj4QkXCrVYJBMtfbBHMqbpEB
# fCFM1LyuGwN1XXhm2ToxRJozQL8I11pJpMLmqaBn3aQnvKFPObURWBf3JFxGj2T3
# wWmIdph2PVldQnaHiZdpekjw4KISG2aadMreSx7nDmOu5tTvkpI6nj3cAORFJYm2
# mkQZK37AlLTSYW3rM9nF30sEAMx9HJXDj/chsrIRt7t/8tWMcCxBYKqxYxhElRp2
# Yn72gLD76GSmM9GJB+G9t+ZDpBi4pncB4Q+UDCEdslQpJYls5Q5SUUd0viastkF1
# 3nqsX40/ybzTQRESW+UQUOsxxcpyFiIJ33xMdT9j7CFfxCBRa2+xq4aLT8LWRV+d
# IPyhHsXAj6KxfgommfXkaS+YHS312amyHeUbAgMBAAGjggE6MIIBNjAPBgNVHRMB
# Af8EBTADAQH/MB0GA1UdDgQWBBTs1+OC0nFdZEzfLmc/57qYrhwPTzAfBgNVHSME
# GDAWgBRF66Kv9JLLgjEtUYunpyGd823IDzAOBgNVHQ8BAf8EBAMCAYYweQYIKwYB
# BQUHAQEEbTBrMCQGCCsGAQUFBzABhhhodHRwOi8vb2NzcC5kaWdpY2VydC5jb20w
# QwYIKwYBBQUHMAKGN2h0dHA6Ly9jYWNlcnRzLmRpZ2ljZXJ0LmNvbS9EaWdpQ2Vy
# dEFzc3VyZWRJRFJvb3RDQS5jcnQwRQYDVR0fBD4wPDA6oDigNoY0aHR0cDovL2Ny
# bDMuZGlnaWNlcnQuY29tL0RpZ2lDZXJ0QXNzdXJlZElEUm9vdENBLmNybDARBgNV
# HSAECjAIMAYGBFUdIAAwDQYJKoZIhvcNAQEMBQADggEBAHCgv0NcVec4X6CjdBs9
# thbX979XB72arKGHLOyFXqkauyL4hxppVCLtpIh3bb0aFPQTSnovLbc47/T/gLn4
# offyct4kvFIDyE7QKt76LVbP+fT3rDB6mouyXtTP0UNEm0Mh65ZyoUi0mcudT6cG
# AxN3J0TU53/oWajwvy8LpunyNDzs9wPHh6jSTEAZNUZqaVSwuKFWjuyk1T3osdz9
# HNj0d1pcVIxv76FQPfx2CWiEn2/K2yCNNWAcAgPLILCsWKAOQGPFmCLBsln1VWvP
# J6tsds5vIy30fnFqI2si/xK4VC0nftg62fC2h5b9W9FcrBjDTZ9ztwGpn1eqXiji
# uZQwgga0MIIEnKADAgECAhANx6xXBf8hmS5AQyIMOkmGMA0GCSqGSIb3DQEBCwUA
# MGIxCzAJBgNVBAYTAlVTMRUwEwYDVQQKEwxEaWdpQ2VydCBJbmMxGTAXBgNVBAsT
# EHd3dy5kaWdpY2VydC5jb20xITAfBgNVBAMTGERpZ2lDZXJ0IFRydXN0ZWQgUm9v
# dCBHNDAeFw0yNTA1MDcwMDAwMDBaFw0zODAxMTQyMzU5NTlaMGkxCzAJBgNVBAYT
# AlVTMRcwFQYDVQQKEw5EaWdpQ2VydCwgSW5jLjFBMD8GA1UEAxM4RGlnaUNlcnQg
# VHJ1c3RlZCBHNCBUaW1lU3RhbXBpbmcgUlNBNDA5NiBTSEEyNTYgMjAyNSBDQTEw
# ggIiMA0GCSqGSIb3DQEBAQUAA4ICDwAwggIKAoICAQC0eDHTCphBcr48RsAcrHXb
# o0ZodLRRF51NrY0NlLWZloMsVO1DahGPNRcybEKq+RuwOnPhof6pvF4uGjwjqNjf
# EvUi6wuim5bap+0lgloM2zX4kftn5B1IpYzTqpyFQ/4Bt0mAxAHeHYNnQxqXmRin
# vuNgxVBdJkf77S2uPoCj7GH8BLuxBG5AvftBdsOECS1UkxBvMgEdgkFiDNYiOTx4
# OtiFcMSkqTtF2hfQz3zQSku2Ws3IfDReb6e3mmdglTcaarps0wjUjsZvkgFkriK9
# tUKJm/s80FiocSk1VYLZlDwFt+cVFBURJg6zMUjZa/zbCclF83bRVFLeGkuAhHiG
# PMvSGmhgaTzVyhYn4p0+8y9oHRaQT/aofEnS5xLrfxnGpTXiUOeSLsJygoLPp66b
# kDX1ZlAeSpQl92QOMeRxykvq6gbylsXQskBBBnGy3tW/AMOMCZIVNSaz7BX8VtYG
# qLt9MmeOreGPRdtBx3yGOP+rx3rKWDEJlIqLXvJWnY0v5ydPpOjL6s36czwzsucu
# oKs7Yk/ehb//Wx+5kMqIMRvUBDx6z1ev+7psNOdgJMoiwOrUG2ZdSoQbU2rMkpLi
# Q6bGRinZbI4OLu9BMIFm1UUl9VnePs6BaaeEWvjJSjNm2qA+sdFUeEY0qVjPKOWu
# g/G6X5uAiynM7Bu2ayBjUwIDAQABo4IBXTCCAVkwEgYDVR0TAQH/BAgwBgEB/wIB
# ADAdBgNVHQ4EFgQU729TSunkBnx6yuKQVvYv1Ensy04wHwYDVR0jBBgwFoAU7Nfj
# gtJxXWRM3y5nP+e6mK4cD08wDgYDVR0PAQH/BAQDAgGGMBMGA1UdJQQMMAoGCCsG
# AQUFBwMIMHcGCCsGAQUFBwEBBGswaTAkBggrBgEFBQcwAYYYaHR0cDovL29jc3Au
# ZGlnaWNlcnQuY29tMEEGCCsGAQUFBzAChjVodHRwOi8vY2FjZXJ0cy5kaWdpY2Vy
# dC5jb20vRGlnaUNlcnRUcnVzdGVkUm9vdEc0LmNydDBDBgNVHR8EPDA6MDigNqA0
# hjJodHRwOi8vY3JsMy5kaWdpY2VydC5jb20vRGlnaUNlcnRUcnVzdGVkUm9vdEc0
# LmNybDAgBgNVHSAEGTAXMAgGBmeBDAEEAjALBglghkgBhv1sBwEwDQYJKoZIhvcN
# AQELBQADggIBABfO+xaAHP4HPRF2cTC9vgvItTSmf83Qh8WIGjB/T8ObXAZz8Oju
# hUxjaaFdleMM0lBryPTQM2qEJPe36zwbSI/mS83afsl3YTj+IQhQE7jU/kXjjytJ
# gnn0hvrV6hqWGd3rLAUt6vJy9lMDPjTLxLgXf9r5nWMQwr8Myb9rEVKChHyfpzee
# 5kH0F8HABBgr0UdqirZ7bowe9Vj2AIMD8liyrukZ2iA/wdG2th9y1IsA0QF8dTXq
# vcnTmpfeQh35k5zOCPmSNq1UH410ANVko43+Cdmu4y81hjajV/gxdEkMx1NKU4uH
# QcKfZxAvBAKqMVuqte69M9J6A47OvgRaPs+2ykgcGV00TYr2Lr3ty9qIijanrUR3
# anzEwlvzZiiyfTPjLbnFRsjsYg39OlV8cipDoq7+qNNjqFzeGxcytL5TTLL4ZaoB
# dqbhOhZ3ZRDUphPvSRmMThi0vw9vODRzW6AxnJll38F0cuJG7uEBYTptMSbhdhGQ
# DpOXgpIUsWTjd6xpR6oaQf/DJbg3s6KCLPAlZ66RzIg9sC+NJpud/v4+7RWsWCiK
# i9EOLLHfMR2ZyJ/+xhCx9yHbxtl5TPau1j/1MIDpMPx0LckTetiSuEtQvLsNz3Qb
# p7wGWqbIiOWCnb5WqxL3/BAPvIXKUjPSxyZsq8WhbaM2tszWkPZPubdcMIIG7TCC
# BNWgAwIBAgIQCE/cM09+RU7bww+P+ZIYNTANBgkqhkiG9w0BAQsFADBpMQswCQYD
# VQQGEwJVUzEXMBUGA1UEChMORGlnaUNlcnQsIEluYy4xQTA/BgNVBAMTOERpZ2lD
# ZXJ0IFRydXN0ZWQgRzQgVGltZVN0YW1waW5nIFJTQTQwOTYgU0hBMjU2IDIwMjUg
# Q0ExMB4XDTI2MDgwNTAwMDAwMFoXDTM3MTEwNDIzNTk1OVowYzELMAkGA1UEBhMC
# VVMxFzAVBgNVBAoTDkRpZ2lDZXJ0LCBJbmMuMTswOQYDVQQDEzJEaWdpQ2VydCBT
# SEEyNTYgUlNBNDA5NiBUaW1lc3RhbXAgUmVzcG9uZGVyIDIwMjYgMTCCAiIwDQYJ
# KoZIhvcNAQEBBQADggIPADCCAgoCggIBALZ7pvLJ/s1K+NSbTGWz/TjGMPh8CQ6R
# ucZCLv5anHzWJjF/NWJrFIhy24fcpKXlgRiky4WAawDfU3YP0BMxt9l3Dm5oCG5Z
# 69AqEN1kgHg2epx+l+lZBcmJCcN0ASURML5uFIS80sZsDwO3BSkUxDjLJhBI+qiZ
# P3aixAC/qEGLjsBNlLol9VZ7pfGEXiMlneJIC5/YKuizVzNFKZZEeoy/0B8Zm+nz
# KBgSWG52lCO1w+nCg6XpCtklTJXeIg283hw7TmmsZXR+SMbjbrEOvZ3fP2VxIgeR
# 28Y90ZStd3F9VuA5RVynb/whITPAo9b75Zr4Ta6Mj3URm26QZYMn/FnbuTegcoRc
# FEZ9FOqM5T6MTdtr/n74lIT/ug0eeOzmZ6QTFg33otX+bFRsIolvykE1jive4PuE
# SaT8zzVeFWDAMDtozNgLctkGD1ZjkEyZtJrLl5ya0m5doH/ScpaZCZVl6pNUOCyb
# Mc/kxC6EAmSJY24L0yYKD1Nkddsnb/ItVKi/2nXpQNMu1PT5prW83vV8d67WowuU
# s0HdY4H8AMLGvdL/WHEj3ZnqMqAQQP9u3Ai9t+5eQ02GDwy0ODjdzi0xlp70W+ow
# 63/0++YDEX1M0iwgUHwbrJvfpklkZQvw3+kv3vUPItdwroczk9icflf55W1zOEKA
# cJVAIXpcMCU9AgMBAAGjggGVMIIBkTAMBgNVHRMBAf8EAjAAMB0GA1UdDgQWBBQU
# yWOKMC7USvtulPPm40B+9ezN4jAfBgNVHSMEGDAWgBTvb1NK6eQGfHrK4pBW9i/U
# SezLTjAOBgNVHQ8BAf8EBAMCB4AwFgYDVR0lAQH/BAwwCgYIKwYBBQUHAwgwgZUG
# CCsGAQUFBwEBBIGIMIGFMCQGCCsGAQUFBzABhhhodHRwOi8vb2NzcC5kaWdpY2Vy
# dC5jb20wXQYIKwYBBQUHMAKGUWh0dHA6Ly9jYWNlcnRzLmRpZ2ljZXJ0LmNvbS9E
# aWdpQ2VydFRydXN0ZWRHNFRpbWVTdGFtcGluZ1JTQTQwOTZTSEEyNTYyMDI1Q0Ex
# LmNydDBfBgNVHR8EWDBWMFSgUqBQhk5odHRwOi8vY3JsMy5kaWdpY2VydC5jb20v
# RGlnaUNlcnRUcnVzdGVkRzRUaW1lU3RhbXBpbmdSU0E0MDk2U0hBMjU2MjAyNUNB
# MS5jcmwwIAYDVR0gBBkwFzAIBgZngQwBBAIwCwYJYIZIAYb9bAcBMA0GCSqGSIb3
# DQEBCwUAA4ICAQCNxTphHp1SCt+ZrAmAfn0oQLFr0mLywSLaDXQIENoyKqxrFbJb
# lzCVP/pkXmwXOdrOpWygLzlT12os5ipDCy35RBCg2UMeApEtrfGhz45F4Wt4WGdN
# dIbRWt3YTYJmpR+b7lr4d7Uwn+H600u4D7RnOGf8Wj4UNgAdZkfHhHv1mx9EVh71
# SJelcEN/oORSjXzdjfw1iZH9d8Nh/thn6hH23d+VsPAr6GAYyzSA02nXD1nYLI7I
# jmiv+xLCiYC41DSFYL3GhTiy0PxpawPtGRyaBVGzq+UiTfM8pD7KVyF5aQyWP4Kh
# VGUUTnmm/RlYJoW3TiXA/+t0YcT2oRVBm3JETjajHug2AL+v5jhtKVnd3D0rbHXE
# u27o+Q8p4sEWPMqKDB+qbceb6T/6WcwTwXmQ9lOCLLYcsQeSWmvKqzpAec9etE14
# jOQAzLKWdE3w/TCaKtLRaRT7LCkRYVnhA2D73FLje1O5b3HR5eHs0NzU/+xX7NbE
# dcofy0W3Wdwd1XOqtlpg/JgwtKfZM5dqO94lbUveOiJBI+xZEbGRsMNbXmMREUTg
# u+Oca7Y73MPWcslIx2VhkSKSXjDbD6rgg39H5Mh7QfieAIjWagkJNt68Yfim6cjE
# zVSiLSeZfdkr5dtFPTW6jATlWJdYeeDRGCyatf8R1hSjzSvdN8yWQPT9gzGCBRgw
# ggUUAgEBMDwwJDEiMCAGA1UEAwwZR2VyaSBDb2RlIFNpZ25pbmcgUm9vdCBDQQIU
# FKysSZ97rpOrBZfxXSqaXxmQdgAwDQYJYIZIAWUDBAIBBQCggYQwGAYKKwYBBAGC
# NwIBDDEKMAigAoAAoQKAADAZBgkqhkiG9w0BCQMxDAYKKwYBBAGCNwIBBDAcBgor
# BgEEAYI3AgELMQ4wDAYKKwYBBAGCNwIBFTAvBgkqhkiG9w0BCQQxIgQg7FoLHcI9
# mLDex124Mk94CsO131/wm4fLMKZdUFgBKcswDQYJKoZIhvcNAQEBBQAEggEAC/Ag
# LjIF4dBOIc5ZkH5Kb4ApDZS3sBDc1x7JAgqZhHOnZjQbjvLhHBEUEhWsjyI8Jzp5
# 84s71YQ46drbljYdRtBhrqCGtENfV3uEy27ZGDksIqWqp69MqYZdOPnR8feSU6aS
# xwiOzbNAM6AXJzMwMSphqacEaxf75DuPfr46cUpdXXkXHcaEQUjSKwQFQjSb2Iyx
# T+XLwBzdODjJwku8T4hyxCbs/iLvPT1l4GSZ/7jOso0bZhsXw8L/2LZoTIGllSfc
# X2oCTARShnvBdv4O75Rx9x1NKyANsS9sqKzXhMZ+pPmjohoJcrflsUuMyYCf3ZCp
# kjov4/CFTzM041OeoKGCAyYwggMiBgkqhkiG9w0BCQYxggMTMIIDDwIBATB9MGkx
# CzAJBgNVBAYTAlVTMRcwFQYDVQQKEw5EaWdpQ2VydCwgSW5jLjFBMD8GA1UEAxM4
# RGlnaUNlcnQgVHJ1c3RlZCBHNCBUaW1lU3RhbXBpbmcgUlNBNDA5NiBTSEEyNTYg
# MjAyNSBDQTECEAhP3DNPfkVO28MPj/mSGDUwDQYJYIZIAWUDBAIBBQCgaTAYBgkq
# hkiG9w0BCQMxCwYJKoZIhvcNAQcBMBwGCSqGSIb3DQEJBTEPFw0yNjEyMTMxNTQ0
# MjNaMC8GCSqGSIb3DQEJBDEiBCCJb6X3hyTOw3E4FC4Njb2Hms8aBGjbsjR3vg9Y
# BGCjwTANBgkqhkiG9w0BAQEFAASCAgCHn6dGDyJccrIw7Ji/niP9Iu0m6oTvI7QS
# h6JosrPHEaDBDzZVuCqF/6QeeUkJ4lciZ2n86KKnPSV6J7u5SkkGuIQFXwgWsQo2
# yAn887WFPm+Q9EHS/Y3IVbXjSdteQxFFuZ84TlAZgm6Er+vwbA9FaKwRP/OV9gXd
# mHj1zvyAKknz4N0HQPJsTbVzIOuGZs44FUuTLIAEmMgXk19YH8Eib4DQeYrvYiHV
# ZWrdrZZNmRnRlXt/RyLiYD+MQxgCkinSdOWuFbw0Fjej/wtD3iQRMu4E6Bbrdewx
# CCTf6OMI5TDnXF7MN8Fg8TnfJg7Sj9iWHFsHo4COo4smxZ1NRn1CvSDQg7vPQUb/
# eGwas6oS8dTlXU2wSq9hms24EDnNewC2fbqCyVUnm0YVM6EhlPlIf0rK/cZTNma5
# oQPWUTPJuKs+YwH1DxsNbf10oqspdJYTLQMGlJiwj2nZx91/gZG26nJ7cUWPxvwf
# zfS9KKB9vKMdciptF6WyHt3Rdsve4yCaRwB+vNgtA69aYHTUlSUahuJUKBh9HAeu
# UDnCUE6OJm05dIE6OP/jcc+a/+NGVtwG3R7sI6D0d06wksos7WOfETWkIPCqY0ZR
# P+GtD+VQFuLrIUaHYEqSCNl7bQ6uD6MY65edCNm/+LoI9FZ3ou9iwCxV4EFbwVix
# +StA9njz9g==
# SIG # End signature block
