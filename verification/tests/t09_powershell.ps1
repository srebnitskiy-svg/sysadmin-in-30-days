# Parse-checks every companion PowerShell script and tests the pure logic of two of them with mocks
# (no Active Directory needed). Run:  powershell -ExecutionPolicy Bypass -File t09_powershell.ps1
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$comp = Join-Path $root 'companion'
$script:pass = 0; $script:fail = 0
function Ok($m)  { Write-Host "PASS $m"; $script:pass++ }
function Bad($m) { Write-Host "FAIL $m"; $script:fail++ }

Write-Host "PowerShell $($PSVersionTable.PSVersion)"

# 1. syntax
foreach ($f in Get-ChildItem -Path $comp -Recurse -Filter *.ps1) {
    $errs = $null; $tokens = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$tokens, [ref]$errs)
    if ($errs.Count -eq 0) { Ok "parse $($f.Name)" } else { Bad "parse $($f.Name): $($errs[0].Message)" }
}

# 2. Get-InactiveUsers with a mock of Get-ADUser
$now = Get-Date
function Get-ADUser {
    param($Filter, $Properties, $SearchBase, $ErrorAction)
    @(
        [pscustomobject]@{ SamAccountName='active';   LastLogonDate=$now.AddDays(-10);  WhenCreated=$now.AddDays(-400); PasswordLastSet=$now; Description=''; DistinguishedName='CN=active' },
        [pscustomobject]@{ SamAccountName='stale';    LastLogonDate=$now.AddDays(-200); WhenCreated=$now.AddDays(-400); PasswordLastSet=$now; Description=''; DistinguishedName='CN=stale' },
        [pscustomobject]@{ SamAccountName='edge91';   LastLogonDate=$now.AddDays(-91);  WhenCreated=$now.AddDays(-400); PasswordLastSet=$now; Description=''; DistinguishedName='CN=edge91' },
        [pscustomobject]@{ SamAccountName='never_old';LastLogonDate=$null;              WhenCreated=$now.AddDays(-300); PasswordLastSet=$now; Description='never used'; DistinguishedName='CN=never_old' },
        [pscustomobject]@{ SamAccountName='never_new';LastLogonDate=$null;              WhenCreated=$now.AddDays(-5);   PasswordLastSet=$now; Description='new hire'; DistinguishedName='CN=never_new' }
    )
}
$csv = Join-Path ([IO.Path]::GetTempPath()) 'inactive-test.csv'
if (Test-Path $csv) { Remove-Item $csv }
& (Join-Path $comp 'day23\Get-InactiveUsers.ps1') -DaysInactive 90 -OutputPath $csv | Out-Null
$rows = @(Import-Csv $csv)
$names = ($rows.SamAccountName | Sort-Object) -join ','
if ($names -eq 'edge91,never_old,stale') { Ok "inactive report lists exactly stale, edge91, never_old ($names)" } else { Bad "inactive report wrong: $names" }
if (($rows | Where-Object SamAccountName -eq 'never_old').Status -eq 'NeverLoggedOn') { Ok 'never-logged-on account labelled NeverLoggedOn' } else { Bad 'status label' }
try { & (Join-Path $comp 'day23\Get-InactiveUsers.ps1') -DaysInactive 7 -OutputPath $csv | Out-Null; Bad 'DaysInactive 7 should be rejected' } catch { Ok 'DaysInactive below 30 is rejected' }
# AsOf: simulate a later date; "active" (10 days ago) becomes 130 days old and must now be listed
& (Join-Path $comp 'day23\Get-InactiveUsers.ps1') -DaysInactive 90 -AsOf $now.AddDays(120) -OutputPath $csv | Out-Null
$rows2 = @(Import-Csv $csv)
if ($rows2.SamAccountName -contains 'active' -and $rows2.SamAccountName -contains 'never_new') { Ok '-AsOf +120 days lists the previously active and the new accounts too' } else { Bad "-AsOf result: $($rows2.SamAccountName -join ',')" }
Remove-Item $csv -ErrorAction SilentlyContinue

# 3. New-LabUsers with mocks of the AD cmdlets
$global:created = @()
function Get-ADDomain { [pscustomobject]@{ DistinguishedName = 'DC=corp,DC=lab,DC=test' } }
function Get-ADUser   { param($Filter, $Properties, $SearchBase, $ErrorAction) if ($Filter -like "*mkowalski*") { [pscustomobject]@{ SamAccountName='mkowalski' } } else { $null } }
function New-ADUser   { param($Name,$GivenName,$Surname,$SamAccountName,$UserPrincipalName,$Title,$Department,$Path,$AccountPassword,$Enabled,$ChangePasswordAtLogon) $global:created += $SamAccountName }
function Add-ADGroupMember { param($Identity,$Members) }
function Read-Host    { param($Prompt, [switch]$AsSecureString) ConvertTo-SecureString 'Placeholder-Lab-Pass-123' -AsPlainText -Force }

$good = Join-Path $comp 'day13\users.csv'
$global:created = @()
& (Join-Path $comp 'day13\New-LabUsers.ps1') -CsvPath $good -WhatIf | Out-Null
if ($global:created.Count -eq 0) { Ok 'New-LabUsers -WhatIf creates nothing' } else { Bad "WhatIf created: $($global:created -join ',')" }

$global:created = @()
& (Join-Path $comp 'day13\New-LabUsers.ps1') -CsvPath $good | Out-Null
if ($global:created.Count -eq 4 -and ($global:created -notcontains 'mkowalski')) { Ok 'real run creates 4 users and skips the existing mkowalski' } else { Bad "created: $($global:created -join ',')" }

$badCsv = Join-Path ([IO.Path]::GetTempPath()) 'bad-users.csv'
@'
GivenName,Surname,SamAccountName,Department,Title
A,One,Bad Name,Accounting,x
B,Two,dup,Sales,x
C,Three,dup,Pirates,x
'@ | Set-Content $badCsv -Encoding UTF8
$global:created = @()
try { & (Join-Path $comp 'day13\New-LabUsers.ps1') -CsvPath $badCsv 3>$null | Out-Null; Bad 'bad CSV should throw' } catch { Ok 'bad CSV (bad name, duplicate, unknown department) is rejected' }
if ($global:created.Count -eq 0) { Ok 'nothing was created from the bad CSV' } else { Bad 'bad CSV created users' }
@'
GivenName,Surname
A,One
'@ | Set-Content $badCsv -Encoding UTF8
try { & (Join-Path $comp 'day13\New-LabUsers.ps1') -CsvPath $badCsv | Out-Null; Bad 'missing columns should throw' } catch { Ok 'CSV with missing columns is rejected' }
Remove-Item $badCsv -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "SUMMARY: pass=$script:pass fail=$script:fail"
if ($script:fail -gt 0) { exit 1 }
