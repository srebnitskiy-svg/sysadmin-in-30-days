<#
.SYNOPSIS
  Day 23 - REPORT of enabled user accounts that look inactive. Changes nothing in Active Directory.

.DESCRIPTION
  Writes a CSV for a human to review. It never disables, moves or deletes an account.

  Limits to understand before acting on the report:
  * LastLogonDate is derived from the lastLogonTimestamp attribute. That attribute is replicated lazily: by default
    it is only rewritten when the stored value is older than 14 days (reduced by a random offset of up to 5 days),
    so it can be about two weeks out of date. Do not use windows shorter than ~30 days (the parameter enforces this).
  * Accounts that never logged on have no value. They are reported as "NeverLoggedOn" and only if they were
    created before the cutoff (WhenCreated).
  * Service accounts, shared accounts, emergency accounts and people on long leave can look "inactive" and must
    never be disabled automatically.

  -AsOf lets you ask "what would the report look like on another date?". In a brand-new lab every account is
  younger than 30 days, so the honest report is empty; -AsOf (Get-Date).AddDays(120) simulates a later day so you can
  see the output format.

.EXAMPLE
  .\Get-InactiveUsers.ps1 -DaysInactive 90 -OutputPath .\inactive.csv
.EXAMPLE
  .\Get-InactiveUsers.ps1 -DaysInactive 90 -AsOf (Get-Date).AddDays(120) -OutputPath .\simulated.csv

.NOTES
  Requires the ActiveDirectory module (present on a domain controller; elsewhere install RSAT).
  Run as a domain user that can read user objects.
  The filtering logic was tested with a mock of Get-ADUser; the script was not run against a real domain.
#>
[CmdletBinding()]
param(
    [ValidateRange(30, 3650)][int]$DaysInactive = 90,
    [string]$SearchBase,
    [datetime]$AsOf = (Get-Date),
    [string]$OutputPath = (Join-Path (Get-Location) ('inactive-users-{0:yyyyMMdd}.csv' -f (Get-Date)))
)
$ErrorActionPreference = 'Stop'

if (-not (Get-Command Get-ADUser -ErrorAction SilentlyContinue)) { Import-Module ActiveDirectory -ErrorAction Stop }

$cutoff = $AsOf.AddDays(-$DaysInactive)
$query = @{
    Filter     = 'Enabled -eq $true'
    Properties = 'LastLogonDate', 'WhenCreated', 'PasswordLastSet', 'Description'
}
if ($SearchBase) { $query.SearchBase = $SearchBase }

$report = foreach ($u in Get-ADUser @query) {
    if ($u.WhenCreated -gt $cutoff) { continue }                # too new to judge
    if ($u.LastLogonDate) {
        if ($u.LastLogonDate -ge $cutoff) { continue }          # active inside the window
        $status = 'Inactive'
    } else {
        $status = 'NeverLoggedOn'
    }
    [pscustomobject]@{
        SamAccountName    = $u.SamAccountName
        Status            = $status
        LastLogonDate     = $u.LastLogonDate
        WhenCreated       = $u.WhenCreated
        PasswordLastSet   = $u.PasswordLastSet
        Description       = $u.Description
        DistinguishedName = $u.DistinguishedName
    }
}

$report = @($report | Sort-Object Status, LastLogonDate)
$report | Export-Csv -LiteralPath $OutputPath -NoTypeInformation -Encoding UTF8
Write-Host ('{0} account(s) listed. Report written to {1}' -f $report.Count, $OutputPath)
Write-Host 'This script changed nothing. Review the CSV with a human before any action.'
