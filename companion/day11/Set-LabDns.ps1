<#
.SYNOPSIS
  Day 11 (after promotion) - make dc01 use itself for DNS, forward outside names to public resolvers,
  and add a record for the Linux server.
.NOTES
  Run on dc01 in an elevated PowerShell after the forest installation finished and you can log on as CORP\Administrator.
#>
[CmdletBinding()]
param([string]$InterfaceAlias = 'Ethernet')
$ErrorActionPreference = 'Stop'

Set-DnsClientServerAddress -InterfaceAlias $InterfaceAlias -ServerAddresses '127.0.0.1'

$existing = @(Get-DnsServerForwarder).IPAddress | ForEach-Object { $_.IPAddressToString }
foreach ($fwd in '1.1.1.1', '9.9.9.9') {
    if ($existing -notcontains $fwd) { Add-DnsServerForwarder -IPAddress $fwd }
}

# A record for the Linux server so its name keeps working after dnsmasq stops answering DNS (Day 12).
if (-not (Get-DnsServerResourceRecord -ZoneName 'corp.lab.test' -Name 'srv-linux' -ErrorAction SilentlyContinue)) {
    Add-DnsServerResourceRecordA -ZoneName 'corp.lab.test' -Name 'srv-linux' -IPv4Address '10.30.0.10'
}

Write-Host '--- checks ---'
Resolve-DnsName dc01.corp.lab.test -Type A | Format-Table Name, Type, IPAddress
Resolve-DnsName srv-linux.corp.lab.test -Type A | Format-Table Name, Type, IPAddress
Resolve-DnsName example.com -Type A | Select-Object -First 2 | Format-Table Name, Type, IPAddress
Write-Host 'dcdiag (quiet mode prints only problems; takes a minute):'
dcdiag /q
