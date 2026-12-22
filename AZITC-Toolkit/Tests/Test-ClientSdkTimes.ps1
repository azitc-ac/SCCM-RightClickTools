<#
.SYNOPSIS
    Checks the ClientSDK time conversion (ToIsoLocalDigits) in every Run Script that reads one.

.DESCRIPTION
    The ClientSDK hands over a deadline as digits that are UTC plus the offset the device has
    on the day it is read, not the offset of the deadline's own date. Across a daylight saving
    change, reading the digits as local time of that date is one hour off.

    The function is taken out of each script through the parser, so the test runs the code
    the device runs, and it is run with a fixed zone (W. Europe) and a fixed "today" on both
    sides of the change. The test also fails when the copies in the scripts drift apart or
    when Software-Get no longer converts its deadline through the function.

.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -File .\AZITC-Toolkit\Tests\Test-ClientSdkTimes.ps1
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$scripts = 'AZITC-TK-Software-Get.ps1', 'AZITC-TK-CMApp-Troubleshoot.ps1'
$zone = [TimeZoneInfo]::FindSystemTimeZoneById('W. Europe Standard Time')

$failed = 0
function Report([bool]$Ok, [string]$Text) {
    if ($Ok) { Write-Host "OK   $Text" } else { Write-Host "FAIL $Text"; $script:failed++ }
}
function Get-FunctionAst([string]$Path, [string]$Name) {
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$null, [ref]$null)
    return @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $Name }, $true)) | Select-Object -First 1
}
function U([string]$Text) { [datetime]::SpecifyKind([datetime]::Parse($Text, [Globalization.CultureInfo]::InvariantCulture), 'Utc') }

# deadline as the site holds it (UTC), the day it is read, and the digits the ClientSDK returns then
$cases = @(
    @{ Name = 'March deadline read in September';  SiteUtc = '2026-03-17T18:49:00'; Today = '2026-09-15T10:00:00'; Digits = '2026-03-17T20:49:00' }
    @{ Name = 'March deadline read in March';      SiteUtc = '2026-03-17T18:49:00'; Today = '2026-03-10T10:00:00'; Digits = '2026-03-17T19:49:00' }
    @{ Name = 'August deadline read in December';  SiteUtc = '2026-08-31T11:27:00'; Today = '2026-12-22T10:00:00'; Digits = '2026-08-31T12:27:00' }
    @{ Name = 'August deadline read in August';    SiteUtc = '2026-08-31T11:27:00'; Today = '2026-08-20T10:00:00'; Digits = '2026-08-31T13:27:00' }
)

$texts = @{}
foreach ($s in $scripts) {
    $path = Join-Path (Split-Path -Parent $PSScriptRoot) $s
    $fn = Get-FunctionAst $path 'ToIsoLocalDigits'
    if (-not $fn) { Report $false "${s}: ToIsoLocalDigits not found"; continue }
    $texts[$s] = $fn.Extent.Text
    . ([scriptblock]::Create($fn.Extent.Text))
    foreach ($c in $cases) {
        $today = [datetime]::Parse($c.Today, [Globalization.CultureInfo]::InvariantCulture)
        # as a Utc DateTime (the raw digits) and as the Local DateTime CIM hands over
        $raw = U $c.Digits
        $got1 = ToIsoLocalDigits $raw -Now $today -Zone $zone
        $got2 = ToIsoLocalDigits $raw.ToLocalTime() -Now $today -Zone $zone
        Report ($got1 -eq $c.SiteUtc -and $got2 -eq $c.SiteUtc) ("{0}: {1} -> {2} / {3}, expected {4}" -f $s, $c.Name, $got1, $got2, $c.SiteUtc)
    }
    Report ((ToIsoLocalDigits $null) -eq '') "${s}: no value gives an empty string"
    Report ((ToIsoLocalDigits (U '1970-01-01T00:00:00')) -eq '') "${s}: a 1970 placeholder gives an empty string"
}
Report ($texts.Count -eq $scripts.Count -and @($texts.Values | Select-Object -Unique).Count -eq 1) 'the copies of ToIsoLocalDigits are identical'

# Software-Get must convert its deadline through the function
$sg = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path (Split-Path -Parent $PSScriptRoot) 'AZITC-TK-Software-Get.ps1'), [ref]$null, [ref]$null)
$assign = @($sg.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and $n.Left.Extent.Text -eq '$deadline' -and $n.Right.Extent.Text -match '^ToIsoLocalDigits\s+\$a\.Deadline' }, $true))
Report ($assign.Count -eq 1) 'Software-Get: $deadline = ToIsoLocalDigits $a.Deadline'

if ($failed) { Write-Host "$failed check(s) failed"; exit 1 }
Write-Host 'all checks passed'
exit 0
