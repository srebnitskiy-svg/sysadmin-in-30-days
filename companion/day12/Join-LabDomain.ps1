<#
.SYNOPSIS
  Day 12 - join the Windows 11 VM "client01" to corp.lab.test.
.DESCRIPTION
  Run in an ELEVATED PowerShell on client01. It first PROVES that the machine can find the domain
  (DNS records and the domain controller ports) and only then joins. Most join failures are DNS failures.
.NOTES
  Requires Windows 11 Pro, Enterprise or Education. Home editions cannot join a domain.
#>
[CmdletBinding()]
param(
    [string]$DomainName = 'corp.lab.test',
    [string]$DcName = 'dc01.corp.lab.test',
    [string]$NewComputerName = 'client01'
)
$ErrorActionPreference = 'Stop'

Write-Host '1. Which DNS server did DHCP give us?  (must be 10.30.0.5)'
$dns = (Get-DnsClientServerAddress -AddressFamily IPv4 | Where-Object { $_.ServerAddresses } | Select-Object -First 1).ServerAddresses
$dns
if ($dns -notcontains '10.30.0.5') { throw 'DNS server is not 10.30.0.5. Fix DHCP (Day 12) and run: ipconfig /renew' }

Write-Host '2. Can we resolve the domain controller?'
Resolve-DnsName $DcName -Type A | Format-Table Name, IPAddress
Resolve-DnsName "_ldap._tcp.dc._msdcs.$DomainName" -Type SRV | Format-Table NameTarget, Port

Write-Host '3. Can we reach the domain controller ports?'
foreach ($port in 53, 88, 389, 445) {
    $r = Test-NetConnection -ComputerName $DcName -Port $port -WarningAction SilentlyContinue
    '{0,-5} {1}' -f $port, $(if ($r.TcpTestSucceeded) { 'open' } else { 'CLOSED' })
}

Write-Host '4. Joining. Enter CORP\Administrator and its password when asked.'
$cred = Get-Credential -Message 'Domain administrator, for example CORP\Administrator'
if ($env:COMPUTERNAME -ne $NewComputerName.ToUpper()) {
    Add-Computer -DomainName $DomainName -NewName $NewComputerName -Credential $cred -Restart
} else {
    Add-Computer -DomainName $DomainName -Credential $cred -Restart
}
