<#
.SYNOPSIS
  Day 17 - raises the domain password policy to the lab baseline and shows before/after.
.DESCRIPTION
  Baseline used in the book: minimum length 14, complexity on, lockout after 10 failed attempts for 15 minutes.
  CIS Controls v8, Safeguard 5.2 (Use Unique Passwords): "Best practice implementation includes, at a minimum, an
  8-character password for accounts using MFA and a 14-character password for accounts not using MFA."
  Domain accounts in the lab use passwords only, so 14 is the matching value.
  The default domain password policy applies to all domain users unless a fine-grained password policy overrides it
  (not used in the lab). The lockout numbers (10 attempts, 15 minutes) are the book's own choice, not a CIS value.
  Supports -WhatIf.
.NOTES
  Run on dc01 as CORP\Administrator (Domain Admins).
#>
[CmdletBinding(SupportsShouldProcess)]
param([string]$Domain = 'corp.lab.test')
$ErrorActionPreference = 'Stop'

if (-not (Get-Command Get-ADDefaultDomainPasswordPolicy -ErrorAction SilentlyContinue)) { Import-Module ActiveDirectory -ErrorAction Stop }
$fields = 'MinPasswordLength', 'ComplexityEnabled', 'LockoutThreshold', 'LockoutDuration', 'LockoutObservationWindow', 'MaxPasswordAge'

Write-Host 'BEFORE:'
Get-ADDefaultDomainPasswordPolicy -Identity $Domain | Format-List $fields

if ($PSCmdlet.ShouldProcess($Domain, 'Set MinPasswordLength 14, complexity on, lockout 10 attempts / 15 minutes')) {
    Set-ADDefaultDomainPasswordPolicy -Identity $Domain -MinPasswordLength 14 -ComplexityEnabled $true `
        -LockoutThreshold 10 -LockoutDuration 00:15:00 -LockoutObservationWindow 00:15:00
    Write-Host 'AFTER:'
    Get-ADDefaultDomainPasswordPolicy -Identity $Domain | Format-List $fields
}
