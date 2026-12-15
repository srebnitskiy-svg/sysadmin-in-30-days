<#
.SYNOPSIS
  Day 13 - creates the Accounting share on dc01 with SEPARATE share and NTFS permissions.
.DESCRIPTION
  Share level: "Authenticated Users" get Change (the share is a wide door).
  NTFS level:  only FS_Accounting_RW (Modify) and FS_Accounting_R (Read and execute), plus Administrators and SYSTEM.
  Built-in groups are given by SID, so the script does not depend on the language of Windows:
  S-1-5-32-544 Administrators, S-1-5-18 SYSTEM, S-1-5-11 Authenticated Users.
  Access-based enumeration is switched on explicitly. Without it Windows still SHOWS items inside the share that a user
  cannot open (Microsoft Learn: FolderEnumerationMode defaults to Unrestricted).

  Safety: the current ACL is saved first (icacls /save). After the change the script checks that ONLY the four expected
  identities have explicit entries; an old explicit entry from an earlier experiment makes the script stop with a message
  instead of silently leaving it in place. Every icacls call is checked through its exit code.
.NOTES
  LAB SHORTCUT: the share lives on the domain controller because the lab has no second Windows server.
  In production, do not run file shares on a domain controller.
  Run on dc01 in an elevated PowerShell after New-LabStructure.ps1. Supports -WhatIf.
#>
[CmdletBinding(SupportsShouldProcess)]
param([string]$Path = 'C:\Shares\Accounting', [string]$ShareName = 'Accounting')
$ErrorActionPreference = 'Stop'

function Invoke-Icacls {
    param([Parameter(ValueFromRemainingArguments)][string[]]$Arguments)
    $out = & icacls.exe @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw "icacls $($Arguments -join ' ') failed with exit code ${LASTEXITCODE}: $out" }
    return $out
}

$domain = (Get-CimInstance Win32_ComputerSystem).Domain
$netbios = ($env:USERDOMAIN)
$rw = "$netbios\FS_Accounting_RW"
$ro = "$netbios\FS_Accounting_R"

if ($PSCmdlet.ShouldProcess($Path, 'Create folder')) { New-Item -ItemType Directory -Path $Path -Force | Out-Null }

if (-not (Get-SmbShare -Name $ShareName -ErrorAction SilentlyContinue)) {
    if ($PSCmdlet.ShouldProcess($ShareName, 'Create SMB share (Change for Authenticated Users, access-based enumeration)')) {
        New-SmbShare -Name $ShareName -Path $Path -ChangeAccess 'NT AUTHORITY\Authenticated Users' -FolderEnumerationMode AccessBased | Out-Null
    }
} elseif ($PSCmdlet.ShouldProcess($ShareName, 'Switch on access-based enumeration')) {
    Set-SmbShare -Name $ShareName -FolderEnumerationMode AccessBased -Force
}

if ($PSCmdlet.ShouldProcess($Path, 'Save the old ACL, remove inheritance, grant exactly four identities, verify')) {
    $backup = Join-Path (Split-Path $Path -Parent) "$ShareName-acl-backup-$(Get-Date -Format yyyyMMdd-HHmmss).txt"
    Invoke-Icacls $Path '/save' $backup | Out-Null
    Write-Host "Previous ACL saved to $backup (restore with: icacls $(Split-Path $Path -Parent) /restore $backup)"

    Invoke-Icacls $Path '/inheritance:r' | Out-Null
    Invoke-Icacls $Path '/grant:r' '*S-1-5-32-544:(OI)(CI)F' '*S-1-5-18:(OI)(CI)F' "${rw}:(OI)(CI)M" "${ro}:(OI)(CI)RX" | Out-Null

    # Verify: nobody else may have an explicit entry (grant:r only replaces the identities it names).
    $expected = @('BUILTIN\Administrators', 'NT AUTHORITY\SYSTEM', $rw, $ro)
    $actual = (Get-Acl $Path).Access | ForEach-Object { $_.IdentityReference.Value } | Sort-Object -Unique
    $unexpected = $actual | Where-Object { $_ -notin $expected }
    if ($unexpected) {
        throw "Unexpected entries remain on ${Path}: $($unexpected -join ', '). Remove them deliberately (icacls $Path /remove 'NAME') and run the script again."
    }
    Get-Acl $Path | Format-List Path, AccessToString
    Get-SmbShare -Name $ShareName | Format-List Name, Path, FolderEnumerationMode
}
