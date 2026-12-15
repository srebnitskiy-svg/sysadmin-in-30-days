# Creates (or verifies) the isolated lab network used by the whole book (Windows host, PowerShell).
# Network: labnet 10.30.0.0/24, VirtualBox DHCP OFF, port forwards for SSH and web UIs.
# If the network already exists it is compared with the lab specification: a harmless difference (DHCP on) is
# fixed, a different address range stops the script. Every VBoxManage call is checked.
$ErrorActionPreference = 'Stop'

$vbox = Join-Path $env:ProgramFiles 'Oracle\VirtualBox\VBoxManage.exe'
if (-not (Test-Path $vbox)) { throw "VBoxManage.exe not found at $vbox. Install VirtualBox first (Day 1)." }

$name = 'labnet'
$net = '10.30.0.0/24'
$gateway = '10.30.0.1'
$forwards = [ordered]@{
    ssh    = 'ssh:tcp:[127.0.0.1]:2222:[10.30.0.10]:22'
    web    = 'web:tcp:[127.0.0.1]:8080:[10.30.0.10]:80'
    zabbix = 'zabbix:tcp:[127.0.0.1]:8081:[10.30.0.10]:8081'
}

function Invoke-VBox {
    param([Parameter(ValueFromRemainingArguments)][string[]]$Arguments)
    $out = & $vbox @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw "VBoxManage $($Arguments -join ' ') failed (exit $LASTEXITCODE): $out" }
    return $out
}

# `VBoxManage list natnetworks` prints one block per network starting with "NetworkName:".
function Get-LabBlock {
    $lines = Invoke-VBox list natnetworks
    $inBlock = $false
    foreach ($l in $lines) {
        if ($l -match '^NetworkName:\s+(\S+)') { $inBlock = ($Matches[1] -eq $name) }
        if ($inBlock) { $l }
    }
}

$block = @(Get-LabBlock)
if ($block.Count -eq 0) {
    Invoke-VBox natnetwork add --netname $name --network $net --enable --dhcp off | Out-Null
    $block = @(Get-LabBlock)
} else {
    Write-Host "NAT network $name already exists. Checking it against the lab specification..."
    $haveNet = ($block | Where-Object { $_ -match '^Network:\s+(\S+)' } | ForEach-Object { $Matches[1] })
    if ($haveNet -ne $net) {
        throw "STOP: $name uses $haveNet, the lab needs $net. Remove it (VBoxManage natnetwork remove --netname $name) only if no VM uses it, then run this script again."
    }
    if ($block -match '^DHCP Enabled:\s+Yes') {
        Write-Host 'DHCP is ON; the lab needs it OFF (dnsmasq is the only DHCP server). Switching it off.'
        Invoke-VBox natnetwork modify --netname $name --dhcp off | Out-Null
    }
    if ($block -match '^Enabled:\s+No') { Invoke-VBox natnetwork modify --netname $name --enable | Out-Null }
    $block = @(Get-LabBlock)
}

foreach ($key in $forwards.Keys) {
    $rule = $forwards[$key]
    if ($block | Where-Object { $_.Contains($rule) }) {
        Write-Host "forward present: $rule"
    } else {
        Write-Host "adding forward: $rule"
        Invoke-VBox natnetwork modify --netname $name --port-forward-4 $rule | Out-Null
    }
}

$block = @(Get-LabBlock)
Write-Host '--- result ---'
$block | ForEach-Object { Write-Host $_ }
if (-not ($block -match '^DHCP Enabled:\s+No')) { throw 'DHCP is not disabled.' }
$gw = ($block | Where-Object { $_ -match '^IP:\s+(\S+)' } | ForEach-Object { $Matches[1] })
if ($gw -and $gw -ne $gateway) {
    Write-Warning "VirtualBox reports the gateway as $gw, not $gateway. Use $gw as the gateway in the book's steps (Day 2, Day 11)."
}
