# If you have multiple PowerShell versions on your system, and you want to use the same profile, 
#	then save this file in one, and add the following line to the other environment's profile:
#	. "$env:USERPROFILE\Documents\PowerShell\Microsoft.PowerShell_profile.ps1"
#	Of course you have to update the path according to your system, but the format has to be the same,
#	the path has to have the ". $env:USERPROFILE" string in it.

function New-MyItem {
    param(
        [string]$Path
    )

    # Resolve full path
    $fullPath = if ([System.IO.Path]::IsPathRooted($Path)) {
        $Path
    } else {
        Join-Path -Path (Get-Location) -ChildPath $Path
    }

    # Extract directory part
    $directory = Split-Path -Path $fullPath -Parent

    # Ensure the directory exists
    if (-Not (Test-Path $directory)) {
        New-Item -ItemType Directory -Path $directory -Force | Out-Null
    }

    # Create or update the file timestamp
    if (-Not (Test-Path $fullPath)) {
        New-Item -ItemType File -Path $fullPath -Force | Out-Null
    } else {
        (Get-Item $fullPath).LastWriteTime = Get-Date
    }
}

function Get-Uptime {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $lastBoot = $os.LastBootUpTime
    $formattedDate = $lastBoot.ToString("yyyy. MM. dd HH:mm:ss")
    $uptime = (Get-Date) - $lastBoot

    $days = $uptime.Days
    $hours = $uptime.Hours
    $minutes = $uptime.Minutes

    # ANSI Escape sequences compatible with both PowerShell 5 and 7
    $esc = [char]27
    $colorCyan = "$esc[36m"
    $colorGreen = "$esc[32m"
    $colorYellow = "$esc[33m"
    $colorBlue = "$esc[34m"
    $colorRed = "$esc[31m"
    $colorReset = "$esc[0m"

    Write-Host "`n${colorGreen}Last Boot Time : " -NoNewline
    Write-Host "$colorRed$formattedDate$colorReset"
    Write-Host "${colorGreen}Uptime         : " -NoNewline
    Write-Host "$colorRed$days$colorReset days, $colorRed$hours$colorReset hours, $colorRed$minutes$colorReset minutes`n"
}

# First we define a few functions
function Get-EnvVars {
    Get-ChildItem env: | Sort-Object Name
}
#function prompt() {
#   "`e[48;2;255;64;64m`e[38;2;0;0;0mPS `e[4m$($executionContext.SessionState.Path.CurrentLocation)`e[24m$('>' * ($nestedPromptLevel + 1))`e[0m "
#}
function prompt {
    "$([char]27)[36m$([Environment]::UserName)$([char]27)[36m" + "@" + "$([char]27) $((Get-ChildItem  Env:Computername).Value)$([char]27)[0m" + "$([char]27)[33m " + "$((Get-Location).Path)" + "$([char]27)[0m`r`n$ "
}

$HistoryFile = "$env:USERPROFILE\Documents\PowerShell_History.log"
Register-EngineEvent PowerShell.Exiting -Action {
    Get-History | ForEach-Object {
        "$($_.CommandLine)" | Out-File -Append -FilePath $HistoryFile
    }
} | Out-Null

Register-EngineEvent PowerShell.Exiting -Action {
    Set-PSReadLineOption -HistorySaveStyle SaveIncrementally
} | Out-Null

Set-PSReadLineOption -HistorySavePath "$env:USERPROFILE\Documents\PSReadLine_History.txt"

function Get-PersistentHistory {
    #Get-Content "$env:USERPROFILE\Documents\PowerShell_History.log"
    $lines = Get-Content (Get-PSReadLineOption).HistorySavePath
    $global:i = 0
    $command = ''
    foreach ($line in $lines) {
        if ($line -match '^\s' -or $line -eq '}' -or $command -eq '') {
            $command += "`n$line"
        } else {
            if ($command) {
                [PSCustomObject]@{ LineNumber = ++$i; Command = $command.Trim() }
            }
            $command = $line
        }
    }
    if ($command) {
        [PSCustomObject]@{ LineNumber = ++$i; Command = $command.Trim() }
    }
}

function Format-MyHistory {
    Get-PersistentHistory | Format-Table -Wrap -AutoSize
}

function Invoke-PersistentHistoryCommand {
    param (
        [int]$CommandNumber
    )

    # Load the persistent history
    $historyFile = (Get-PSReadLineOption).HistorySavePath
    $commands = Get-Content $historyFile

    # Retrieve and execute the command
    if ($CommandNumber -le $commands.Length -and $CommandNumber -gt 0) {
        $command = $commands[$CommandNumber - 1]
	Write-Host "Re-executing Persistent Command #${CommandNumber}: $command" -ForegroundColor Yellow
        Invoke-Expression $command
    } else {
        Write-Host "Command #$CommandNumber not found in persistent history." -ForegroundColor Red
    }
}

# Removing history alias so it can be set to my needs
Remove-Item alias:history
#Remove-Item alias:uptime

# Alias section
Set-Alias -Name getEnv -Value Get-EnvVars
Set-Alias -Name touch -Value New-MyItem
Set-Alias -Name history -Value Get-PersistentHistory
Set-Alias -Name histt -Value Format-MyHistory
Set-Alias -name uptime -value Get-Uptime
Set-Alias -Name 'npp' -Value ("$env:PROGRAMFILES\Notepad++\notepad++.exe")
Set-Alias -name 'cpl' -value ("$env:USERPROFILE\Documents\GitHub\MusicLibraryTools\Add-PlayLists.ps1")
Set-Alias -Name : -Value Invoke-PersistentHistoryCommand

# Ensure proper encoding
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# Define Unicode characters for box drawing
$topLeft = [char]0x250C    # ┌
$topRight = [char]0x2510   # ┐
$bottomLeft = [char]0x2514 # └
$bottomRight = [char]0x2518 # ┘
$horizontal = [char]0x2500 # ─
$vertical = [char]0x2502   # │
$middleTop = [char]0x252C  # ┬
$middleBottom = [char]0x2534 # ┴
$middleLeft = [char]0x251C # ├
$middleRight = [char]0x2524 # ┤
$intersection = [char]0x253C # ┼

# Now we gonna do some tricks to format a nice table with all the 'profile' defined aliases in it
# It is designed to use in different versions of PS. You should have a 'main' profile, 
# 	and the other version's profile should source in the main profile. This current file is the
# 	'main' profile. The other profiles should contain a line that sourcing in this file, something 
# 	like this:
#	if (Test-Path "$env:USERPROFILE\OneDrive\OneDokumentumok\PowerShell\Microsoft.PowerShell_profile.ps1") {
#    . "$env:USERPROFILE\OneDrive\OneDokumentumok\PowerShell\Microsoft.PowerShell_profile.ps1"
#	}
# 	We will read out the value of this line (starting with ". $env"), and use that value to read out the
#	alias settings.

# Detect if a profile file is being sourced in
$sourceFile = ""
foreach ($line in Get-Content $PROFILE) {
	if ($line -match '^[\s]+\.[ ]+"(?<Path>[^"]+rofile\.ps1)"') {
        $sourceFile = $matches['Path']
		$sourceFile = $sourceFile.replace('$env:USERPROFILE',$env:USERPROFILE)
        break
    }
}

# If no external profile file is found in the profile file, then the 
# 	current profile should contain the aliases, fallback to the current profile
if (-not $sourceFile) {
    $sourceFile = $PROFILE
}
write-host $sourceFile
# Extract alias names from the profile
$aliasNames = @()
foreach ($line in Get-Content $sourceFile) {
    if ($line -match "Set-Alias\s+-Name\s+'?([^' ]+)'?") {
        $aliasNames += $matches[1]
    }
}
write-host $aliasNames
# Retrieve actual alias objects using Get-Alias
$aliases = @()
foreach ($name in $aliasNames) {
    $alias = Get-Alias -Name $name -ErrorAction SilentlyContinue
    if ($alias) {
        $aliases += $alias
    } else {
	# This is a super roboust error handling
        Write-Host "Alias '$name' could not be found." -ForegroundColor Red
    }
}

# Find the longest alias name and definition length for justification
$maxNameLength = ($aliases | ForEach-Object { $_.Name.Length }) | Measure-Object -Maximum | Select-Object -ExpandProperty Maximum
$maxDefLength = ($aliases | ForEach-Object { $_.Definition.Length }) | Measure-Object -Maximum | Select-Object -ExpandProperty Maximum
if($maxNameLength -lt 4){$maxNameLength = 4}
if($maxDefLength -lt 10){$maxDefLength = 10}

# Helper function to repeat a character
function Set-RepeatChar {
    param (
        [Parameter(Mandatory = $true)]
        [char]$Char,
        [Parameter(Mandatory = $true)]
        [int]$Count
    )
    return ($Char.ToString() * $Count)
}

# Print the top border
Write-Output ("  $topLeft" + (Set-RepeatChar -Char $horizontal -Count ($maxNameLength + 2)) + "$middleTop" + (Set-RepeatChar -Char $horizontal -Count ($maxDefLength + 2)) + "$topRight")

# Print the header
$header = "  $vertical {0,-$($maxNameLength)} $vertical {1,-$($maxDefLength)} $vertical" -f "Name", "Definition"
Write-Output $header

# Print the separator line
Write-Output ("  $middleLeft" + (Set-RepeatChar -Char $horizontal -Count ($maxNameLength + 2)) + "$intersection" + (Set-RepeatChar -Char $horizontal -Count ($maxDefLength + 2)) + "$middleRight")

# Print each alias entry
$aliases | ForEach-Object {
    Write-Output ("  $vertical {0,-$($maxNameLength)} $vertical {1,-$($maxDefLength)} $vertical" -f $_.Name, $_.Definition)
}

# Print the bottom border
Write-Output ("  $bottomLeft" + (Set-RepeatChar -Char $horizontal -Count ($maxNameLength + 2)) + "$middleBottom" + (Set-RepeatChar -Char $horizontal -Count ($maxDefLength + 2)) + "$bottomRight")

Write-Output "To properly use the : as a replacement for the Unix ! to retrieve a command from history, you have to put a space after the colon like this: `n$ : 23`nand it will run the 23rd command again."
# SIG # Begin signature block
# MIIdQwYJKoZIhvcNAQcCoIIdNDCCHTACAQExDzANBglghkgBZQMEAgEFADB5Bgor
# BgEEAYI3AgEEoGswaTA0BgorBgEEAYI3AgEeMCYCAwEAAAQQH8w7YFlLCE63JNLG
# KX7zUQIBAAIBAAIBAAIBAAIBADAxMA0GCWCGSAFlAwQCAQUABCAMAJ6AChHPpMwa
# uuAXhWM1Mpoo+cmq41KR2M/uaD3Ri6CCF4EwggRDMIICK6ADAgECAhQUrKxJn3uu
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
# BgEEAYI3AgELMQ4wDAYKKwYBBAGCNwIBFTAvBgkqhkiG9w0BCQQxIgQgQ6iPoYIv
# HmIvSXE0P99zM5d4UT/ry37Gizv44DiojAMwDQYJKoZIhvcNAQEBBQAEggEATYwr
# K7AJ2LAGXEw7Z+rEEPwda2ttolexvLoa5rKhdxbnd9BYYAfUr3LN1aPOUM8aYwvR
# EY2nDAoxB29wqnDpNvVZmvxz3K6y32w9cszoMROAvC9D4LdHVLKZDUsChoCJrKDV
# FP/nLAO6iQUErhexTH5QLsHJGj7lhmkSOUm1bgn/RMuSryINWn0ieR5+7wJEKI+0
# eMPi+wOb7UTTBQzkU1X7QzaMbui+QaVLMi8dCps75iqPa9OH8CT4Yi6ScETiSjUZ
# Biw+NQaagZ8gGdIXp8+8QPXSrKlHS1iVMQR2QzHSJAuDM1gBxSypFINoQ5Jyex8W
# eN0TWARntUKwusr03KGCAyYwggMiBgkqhkiG9w0BCQYxggMTMIIDDwIBATB9MGkx
# CzAJBgNVBAYTAlVTMRcwFQYDVQQKEw5EaWdpQ2VydCwgSW5jLjFBMD8GA1UEAxM4
# RGlnaUNlcnQgVHJ1c3RlZCBHNCBUaW1lU3RhbXBpbmcgUlNBNDA5NiBTSEEyNTYg
# MjAyNSBDQTECEAhP3DNPfkVO28MPj/mSGDUwDQYJYIZIAWUDBAIBBQCgaTAYBgkq
# hkiG9w0BCQMxCwYJKoZIhvcNAQcBMBwGCSqGSIb3DQEJBTEPFw0yNjEyMTMxNTQ0
# MjlaMC8GCSqGSIb3DQEJBDEiBCBOYuetunlyK7RcrwIvur3gefjBPkXaVYGrT7T6
# AEUiQjANBgkqhkiG9w0BAQEFAASCAgB6CgWurldICC3RDF7S2zadsLHLaU0g3rkB
# bzorcCHiwx2FT1Wun1TzrIV/UC4MGgEymDwfchB8V4vmz5/USq3B1OPu+fS/ZrXx
# RAfp81SLM/xOGMpe4bId9sH6ET/8PHbIHyXEwOpKU+qa7754Bzcm5un7ZItNSBD5
# y6TckrwEJWPVXlyiRH/OEri1GEz3QX3HK3HQHuklIzGrfB00vo8sSSbhj7Npl/eF
# csZc/tWgkynRoZvH10IgZlRF9/Z7GfBAKO2TJXZYtb5RYw9S92wVSXf3wNFO1kWt
# TZIYk1SR3UJ8SpvN6+CWG+shuVukCsEMGZoRFVP0tZkKagX7rIsbMQJY8gpyr1ak
# 71M9+/p3Qiu11eLGtRc84kAGHHY14ANjXVDg5vcu795cm/Rqb2ebPD3X70sU9lNb
# PlYoUnbda2UAT956ix7grAB11nspIW/imtZpa28I0XQOrtLcGqknQrpGtIV1gHs3
# EkATyapGGvn+aHi8dosbjkZBpbOYJ9QuX8s//ynyNB1RPIOPKMn5ahW5nczCubb6
# jexTdFtQR4n+xBc77YZvk2WB4lD590c3ahjlSEgGaAhnPIcMmZAmAkEdfo0QBa9I
# KJTn4tJSewYUEIV3lUA8lBgR0IwGq7bsfhYoTq+72khpblXskWxFH60fgboMUROX
# EORNES1U2A==
# SIG # End signature block
