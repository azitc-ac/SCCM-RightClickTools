<#
.SYNOPSIS
    Checks that errors in the toolkit window come with a next step, that unapproved scripts are
    explained, and that short column names carry a tooltip.

.DESCRIPTION
    Takes the functions and the column names out of AZITC-TK.ps1. No window, no site.

.EXAMPLE
    powershell.exe -STA -ExecutionPolicy Bypass -File .\AZITC-Toolkit\Tests\Test-HelpTexts.ps1
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase
$failed = 0
function Report([bool]$Ok, [string]$Text) {
    if ($Ok) { Write-Host "OK   $Text" } else { Write-Host "FAIL $Text"; $script:failed++ }
}
$file = Join-Path (Split-Path $PSScriptRoot -Parent) 'AZITC-TK.ps1'
$source = [IO.File]::ReadAllText($file)
$ast = [System.Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
foreach ($name in 'Get-ErrorHint', 'Format-ScriptsNotReady', 'Set-ColumnHelp', 'Show-Error') {
    $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq $name }, $true)
    if (-not $fn) { Write-Host "FAIL $name not found"; exit 1 }
    if ($name -eq 'Show-Error') { Report ($fn.Extent.Text -match 'Get-ErrorHint') 'Show-Error adds the next step' }
    else { . ([scriptblock]::Create($fn.Extent.Text)) }
}
$cases = [ordered]@{
    "Software list failed: Script 'X' not found in the Scripts node."                                = '*Software Library > Scripts*'
    'Repair failed: InitiateClientOperationEx failed (HTTP 500). Usual causes: script not approved'  = '*Software Library > Scripts*'
    'Log failed: The remote server returned an error: (403) Forbidden.'                              = '*permission*'
    'Software list failed: Timed out after 300 s waiting for OperationId 1 (last row: null)'         = '*switched on*'
    "Connection failed: Cannot reach the AdminService.`n  TLS rejected the certificate of 'server'" = '*does not trust its certificate*'
    'Connection failed: Cannot reach the AdminService.'                                              = '*console itself connects*'
    "Connection failed: Device 'PC1' not found."                                                     = '*does not know this device*'
    'Inspect failed: something else'                                                                 = '*ConfigMgr administrators*'
}
foreach ($text in $cases.Keys) { $hint = Get-ErrorHint -Text $text; Report ($hint -like $cases[$text]) "'$text' -> $hint" }

$text = Format-ScriptsNotReady -Lines 'Script-A: approval=0'
Report ($text -like '*approves*Software Library > Scripts*Script-A: approval=0*') 'unapproved scripts: says who does what, and names the script'
Report ($source -match 'ClientText\.Text = Format-ScriptsNotReady') 'the window uses that text'

$grid = New-Object System.Windows.Controls.DataGrid
foreach ($m in [regex]::Matches($source, '<DataGridTextColumn Header="([^"]+)"')) {
    $c = New-Object System.Windows.Controls.DataGridTextColumn; $c.Header = $m.Groups[1].Value; $grid.Columns.Add($c)
}
Set-ColumnHelp -Grid $grid
foreach ($name in 'Scope', 'Arch', 'MSI', 'Quiet', 'Repair', 'Rev', 'Possible actions', 'Superseded') {
    $c = @($grid.Columns | Where-Object { $_.Header -eq $name }) | Select-Object -First 1
    Report ($c -and $c.HeaderStyle -and [string]$c.HeaderStyle.Setters[0].Value) "column '$name' has a tooltip"
}
Report ($source -match '\{ Set-ColumnHelp -Grid \$grid \}') 'the window sets the tooltips'
if ($failed) { Write-Host "`n$failed check(s) failed."; exit 1 }
Write-Host "`nAll checks passed."
exit 0
