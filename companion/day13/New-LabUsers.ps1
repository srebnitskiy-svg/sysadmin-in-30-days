<#
.SYNOPSIS
  Day 13 - creates users from users.csv and adds them to their department group.
.DESCRIPTION
  * Validates the CSV before touching AD (required columns, unique and well-formed account names).
  * One initial password is typed once (hidden) and applied to all new accounts; every user must change it at first logon.
  * Existing accounts are skipped, never modified.
  * Supports -WhatIf. ALWAYS run with -WhatIf first.
.EXAMPLE
  .\New-LabUsers.ps1 -CsvPath .\users.csv -WhatIf
  .\New-LabUsers.ps1 -CsvPath .\users.csv
.NOTES
  Run on dc01 as CORP\Administrator. Requires the ActiveDirectory module and New-LabStructure.ps1 to have run.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)][string]$CsvPath,
    [string]$UpnSuffix = 'corp.lab.test'
)
$ErrorActionPreference = 'Stop'

if (-not (Get-Command Get-ADUser -ErrorAction SilentlyContinue)) { Import-Module ActiveDirectory -ErrorAction Stop }
if (-not (Test-Path -LiteralPath $CsvPath)) { throw "CSV not found: $CsvPath" }

$rows = @(Import-Csv -LiteralPath $CsvPath)
if ($rows.Count -eq 0) { throw 'The CSV has no data rows.' }
$required = 'GivenName', 'Surname', 'SamAccountName', 'Department', 'Title'
$missing = $required | Where-Object { $_ -notin $rows[0].PSObject.Properties.Name }
if ($missing) { throw "CSV is missing column(s): $($missing -join ', ')" }

$problems = @()
$seen = @{}
foreach ($r in $rows) {
    if ($r.SamAccountName -notmatch '^[a-z][a-z0-9.\-]{1,19}$') { $problems += "Bad account name '$($r.SamAccountName)' (lowercase letters, digits, dot, dash; max 20 characters)" }
    if ($seen.ContainsKey($r.SamAccountName)) { $problems += "Duplicate account name '$($r.SamAccountName)'" }
    $seen[$r.SamAccountName] = $true
    if ($r.Department -notin 'Accounting', 'Sales', 'Management') { $problems += "Unknown department '$($r.Department)' for $($r.SamAccountName)" }
}
if ($problems) {
    $problems | ForEach-Object { Write-Warning $_ }
    throw 'Fix the CSV and run again. Nothing was created.'
}

$domainDN = (Get-ADDomain).DistinguishedName
$initial = Read-Host -Prompt 'Initial password for the new accounts (at least 14 characters)' -AsSecureString

foreach ($r in $rows) {
    $sam = $r.SamAccountName
    if (Get-ADUser -Filter "SamAccountName -eq '$sam'" -ErrorAction SilentlyContinue) {
        Write-Host "skip     $sam (already exists)"
        continue
    }
    $ou = "OU=$($r.Department),OU=Users,OU=Company,$domainDN"
    if ($PSCmdlet.ShouldProcess($sam, "Create user in $ou and add to group $($r.Department)")) {
        New-ADUser -Name "$($r.GivenName) $($r.Surname)" -GivenName $r.GivenName -Surname $r.Surname `
            -SamAccountName $sam -UserPrincipalName "$sam@$UpnSuffix" -Title $r.Title -Department $r.Department `
            -Path $ou -AccountPassword $initial -Enabled $true -ChangePasswordAtLogon $true
        Add-ADGroupMember -Identity $r.Department -Members $sam
        Write-Host "created  $sam"
    }
}
if ($WhatIfPreference) { Write-Host 'WhatIf mode: nothing was created.' }
