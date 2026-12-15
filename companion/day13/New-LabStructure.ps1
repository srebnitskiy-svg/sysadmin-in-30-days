<#
.SYNOPSIS
  Day 12/13 - creates the lab OU tree and security groups in corp.lab.test. Safe to run twice.
.NOTES
  Run on dc01 as CORP\Administrator. Requires the ActiveDirectory module (installed with AD DS).
  Use -WhatIf first: it prints what would be created and changes nothing.
#>
[CmdletBinding(SupportsShouldProcess)]
param([string]$DomainDN)
$ErrorActionPreference = 'Stop'

if (-not (Get-Command Get-ADDomain -ErrorAction SilentlyContinue)) { Import-Module ActiveDirectory -ErrorAction Stop }
if (-not $DomainDN) { $DomainDN = (Get-ADDomain).DistinguishedName }

function Ensure-OU {
    param([string]$Name, [string]$Path)
    $dn = "OU=$Name,$Path"
    if (Get-ADOrganizationalUnit -LDAPFilter "(distinguishedName=$dn)" -ErrorAction SilentlyContinue) {
        Write-Host "exists   $dn"
    } elseif ($PSCmdlet.ShouldProcess($dn, 'Create OU (protected from accidental deletion)')) {
        New-ADOrganizationalUnit -Name $Name -Path $Path -ProtectedFromAccidentalDeletion $true
        Write-Host "created  $dn"
    }
    return $dn
}

$company = Ensure-OU -Name 'Company' -Path $DomainDN
$users   = Ensure-OU -Name 'Users' -Path $company
$null    = Ensure-OU -Name 'Accounting' -Path $users
$null    = Ensure-OU -Name 'Sales' -Path $users
$null    = Ensure-OU -Name 'Management' -Path $users
$comps   = Ensure-OU -Name 'Computers' -Path $company
$null    = Ensure-OU -Name 'Workstations' -Path $comps
$null    = Ensure-OU -Name 'WorkstationsPilot' -Path $comps
$null    = Ensure-OU -Name 'Servers' -Path $company
$groups  = Ensure-OU -Name 'Groups' -Path $company

foreach ($g in 'Accounting', 'Sales', 'Management', 'FS_Accounting_RW', 'FS_Accounting_R') {
    if (Get-ADGroup -Filter "Name -eq '$g'" -ErrorAction SilentlyContinue) {
        Write-Host "exists   group $g"
    } elseif ($PSCmdlet.ShouldProcess($g, "Create global security group in $groups")) {
        New-ADGroup -Name $g -GroupScope Global -GroupCategory Security -Path $groups
        Write-Host "created  group $g"
    }
}
