<#
.SYNOPSIS
    Checks the texts of the membership dialog: the question before Save names the collections
    and the effect, and every raw error comes with a next step.

.DESCRIPTION
    Runs the localization region and Format-SaveQuestion of Manage-CollectionMembership.ps1.
    No window, no site.

.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -File .\CollectionMembership\Tests\Test-DialogTexts.ps1
#>
$ErrorActionPreference = 'Stop'
$failed = 0
function Report([bool]$Ok, [string]$Text) {
    if ($Ok) { Write-Host "OK   $Text" } else { Write-Host "FAIL $Text"; $script:failed++ }
}
$file = Join-Path (Split-Path $PSScriptRoot -Parent) 'Manage-CollectionMembership.ps1'
$source = [IO.File]::ReadAllText($file)
$region = [regex]::Match($source, '(?s)#region Localization.*?#endregion').Value
$ast = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
$fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Format-SaveQuestion' }, $true)
if (-not $fn) { Write-Host 'FAIL Format-SaveQuestion not found'; exit 1 }
. ([scriptblock]::Create($fn.Extent.Text))
Report ($source -match '\$msg = Format-SaveQuestion ') 'Save uses Format-SaveQuestion'
Report ($source -match 'ShowToolTips = \$true') 'the tabs show their tooltips'

foreach ($Language in 'de', 'en') {
    . ([scriptblock]::Create($region))
    foreach ($name in 'CmConnectFailed', 'SearchFailed', 'LoadFailed') {
        $text = $L[$name] -f 'RAW ERROR'
        Report ($L.ErrorHint -and $text.Contains('RAW ERROR') -and $text.EndsWith($L.ErrorHint)) "$Language $name ends with the next step"
    }
    $q = Format-SaveQuestion -Name 'Sales PCs' -Add 'ins-req-A', 'ins-req-B' -Remove 'ins-avl-C'
    Report ($q -like '*ins-req-A*ins-req-B*ins-avl-C*') "$Language question names every collection"
    Report ($q.Contains(($L.SaveAddEffect -f 'Sales PCs')) -and $q.Contains(($L.SaveRemoveEffect -f 'Sales PCs')) -and $q.Contains($L.SaveScale)) "$Language question states the effect"
    $q = Format-SaveQuestion -Name 'Sales PCs' -Add (1..25 | ForEach-Object { "coll-$_" })
    Report ($q -like '*coll-10*' -and $q -notlike '*coll-11*' -and $q.Contains(($L.SaveMore -f 15))) "$Language long list is cut and says so"
    Report (-not $q.Contains(($L.SaveRemoveEffect -f 'Sales PCs'))) "$Language nothing about removing when nothing is removed"
}
if ($failed) { Write-Host "`n$failed check(s) failed."; exit 1 }
Write-Host "`nAll checks passed."
exit 0
