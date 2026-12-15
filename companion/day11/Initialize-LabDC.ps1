<#
.SYNOPSIS
  Day 11 - turns the Windows Server 2025 VM "dc01" into the first domain controller of corp.lab.test.

.DESCRIPTION
  Run in an ELEVATED PowerShell on dc01, in TWO parts (the machine restarts in between):
    -Part 1  sets the static address, installs the AD DS role, renames the computer. Restarts.
    -Part 2  promotes the server (Install-ADDSForest) and prompts for the DSRM password. Restarts again.
  Nothing here touches anything outside the VM.

.NOTES
  Syntax follows Microsoft Learn (Install-ADDSForest, Install-WindowsFeature). Not executed by the author
  on a real Windows Server VM - see verification/verification-table.md.
  Lab-only choice: forest name corp.lab.test (a reserved .test name). Microsoft recommends a subdomain of a
  REGISTERED domain in production and advises against unregistered suffixes such as .local.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet(1, 2)][int]$Part,
    [string]$InterfaceAlias = 'Ethernet',
    [string]$IPAddress = '10.30.0.5',
    [int]$PrefixLength = 24,
    [string]$Gateway = '10.30.0.1',
    [string]$DomainName = 'corp.lab.test',
    [string]$NetbiosName = 'CORP'
)
$ErrorActionPreference = 'Stop'

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    throw 'Run this script in an elevated (Run as administrator) PowerShell window.'
}

switch ($Part) {
    1 {
        if (-not (Get-NetAdapter -Name $InterfaceAlias -ErrorAction SilentlyContinue)) {
            Get-NetAdapter | Format-Table Name, Status
            throw "No adapter named '$InterfaceAlias'. Pass -InterfaceAlias with the right name from the list above."
        }
        # Static address. Remove existing addresses/routes first so the command can be repeated.
        Get-NetIPAddress -InterfaceAlias $InterfaceAlias -AddressFamily IPv4 -ErrorAction SilentlyContinue |
            Remove-NetIPAddress -Confirm:$false -ErrorAction SilentlyContinue
        Remove-NetRoute -InterfaceAlias $InterfaceAlias -DestinationPrefix '0.0.0.0/0' -Confirm:$false -ErrorAction SilentlyContinue
        New-NetIPAddress -InterfaceAlias $InterfaceAlias -IPAddress $IPAddress -PrefixLength $PrefixLength -DefaultGateway $Gateway | Out-Null
        # Until AD DNS exists the server needs a working resolver (updates, activation).
        Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses '1.1.1.1', '9.9.9.9'

        Install-WindowsFeature -Name AD-Domain-Services -IncludeManagementTools | Out-Host
        if ($env:COMPUTERNAME -ne 'DC01') {
            Rename-Computer -NewName 'dc01' -Force
            Write-Host 'Renamed to dc01. Restarting - run -Part 2 afterwards.'
            Restart-Computer
        } else {
            Write-Host 'Name is already dc01. Run -Part 2 next.'
        }
    }
    2 {
        if ($env:COMPUTERNAME -ne 'DC01') { throw "Computer name is $env:COMPUTERNAME, expected DC01. Finish Part 1 first." }
        Test-ADDSForestInstallation -DomainName $DomainName -DomainNetbiosName $NetbiosName -InstallDns |
            Select-Object -ExpandProperty Status | Out-Host
        Write-Host 'You will be asked for the DSRM (Directory Services Restore Mode) password. Write it in your lab passport.'
        Install-ADDSForest -DomainName $DomainName -DomainNetbiosName $NetbiosName -InstallDns
        # The server restarts by itself when promotion finishes.
    }
}
