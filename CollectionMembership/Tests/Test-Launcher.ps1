<#
.SYNOPSIS
    Checks that both hidden-window launchers pass arguments on complete, and that the
    installer replaces an existing nopswindow.exe.

.DESCRIPTION
    Compiles the launchers with the .NET Framework's csc.exe and lets them start a script
    with the parameter block of Manage-CollectionMembership.ps1 that writes down what
    arrived. The installer runs as a copy against an empty folder that stands in for the
    AdminConsole. Everything happens below -WorkFolder, nothing is installed.

.PARAMETER LauncherSource
    Source to test instead of nopswindow.cs, for example an older version of it.

.EXAMPLE
    powershell.exe -ExecutionPolicy Bypass -File .\CollectionMembership\Tests\Test-Launcher.ps1
#>
[CmdletBinding()]
param(
    [string]$WorkFolder     = (Join-Path $env:TEMP ('launcher-test-' + [guid]::NewGuid().ToString('N'))),
    [string]$LauncherSource = ''
)

$ErrorActionPreference = 'Stop'
$extension = Split-Path $PSScriptRoot -Parent
$toolkit = Join-Path (Split-Path $extension -Parent) 'AZITC-Toolkit'
if (-not $LauncherSource) { $LauncherSource = Join-Path $extension 'nopswindow.cs' }
$failed = 0
function Report([bool]$Ok, [string]$Text) {
    if ($Ok) { Write-Host "OK   $Text" } else { Write-Host "FAIL $Text"; $script:failed++ }
}

$csc = "$env:windir\Microsoft.NET\Framework64\v4.0.30319\csc.exe", "$env:windir\Microsoft.NET\Framework\v4.0.30319\csc.exe" |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $csc) { throw 'csc.exe (.NET Framework 4) not found.' }
# a space in the path, as in "Program Files"
$bin = Join-Path $WorkFolder 'with space'
New-Item -ItemType Directory -Path $bin -Force | Out-Null

# The real parameter block, so ValidateSet and positional binding behave as in the tool.
$ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $extension 'Manage-CollectionMembership.ps1'), [ref]$null, [ref]$null)
$echo = Join-Path $bin 'echo.ps1'
$body = $ast.ParamBlock.Extent.Text + @'

$result = [ordered]@{ CollectionID = $CollectionID; PatternRequired = $PatternRequired; PatternAvailable = $PatternAvailable; SiteCode = $SiteCode; Language = $Language }
$file = Join-Path $PSScriptRoot 'result.json'
[IO.File]::WriteAllText("$file.tmp", ($result | ConvertTo-Json))
[IO.File]::Move("$file.tmp", $file)
'@
[IO.File]::WriteAllText($echo, $body, (New-Object Text.UTF8Encoding $true))

# Values as they travel through a launcher, here in -PatternRequired.
$names = 'req *', 'Workstations', 'All Workstations', 'All Managed Devices', 'Büro  München (Test) & Co', "O'Brien; `$env:TEMP", 'A "quoted" name', '- starts with a dash'
$launchers = @(
    @{ Name = 'nopswindow';        Source = $LauncherSource }
    @{ Name = 'AZITC-TK-Launcher'; Source = (Join-Path $toolkit 'AZITC-TK-Launcher.cs') }
)
foreach ($launcher in $launchers) {
    # CollectionMembership may be used on its own, without the toolkit folder
    if (-not (Test-Path -LiteralPath $launcher.Source)) { Write-Host "SKIP $($launcher.Name): no source"; continue }
    $exe = Join-Path $bin "$($launcher.Name).exe"
    $out = & $csc /nologo /target:winexe "/out:$exe" $launcher.Source
    if ($LASTEXITCODE -ne 0) { Report $false "$($launcher.Name) compiles: $out"; continue }

    foreach ($name in $names) {
        $file = Join-Path $bin 'result.json'
        Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue
        # The command line as the console builds it from CollectionMembership.xml.
        $psi = New-Object Diagnostics.ProcessStartInfo $exe
        $psi.Arguments = '"{0}" -CollectionID "PS100042" -PatternRequired "{1}" -PatternAvailable "avl-*"' -f $echo, $name.Replace('"', '\"')
        $psi.UseShellExecute = $false
        [Diagnostics.Process]::Start($psi).WaitForExit()

        $until = (Get-Date).AddSeconds(15)
        while (-not (Test-Path -LiteralPath $file) -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 100 }
        if (-not (Test-Path -LiteralPath $file)) { Report $false "$($launcher.Name): '$name' - the script did not start"; continue }
        $r = [IO.File]::ReadAllText($file) | ConvertFrom-Json
        $ok = $r.CollectionID -ceq 'PS100042' -and $r.PatternRequired -ceq $name -and
              $r.PatternAvailable -ceq 'avl-*' -and $r.SiteCode -ceq '' -and $r.Language -ceq 'auto'
        Report $ok "$($launcher.Name): '$name' arrived as '$($r.PatternRequired)', SiteCode '$($r.SiteCode)'"
    }
}

# --- the command line of CollectionMembership.xml, for any name a collection can have -------
# Whatever ##SUB:Name## would stand for, the ID and the patterns have to arrive. This fails as
# soon as the name is on the command line again.
$exe = Join-Path $bin 'nopswindow.exe'
$template = ([xml][IO.File]::ReadAllText((Join-Path $extension 'CollectionMembership.xml'))).ActionDescription.Executable.Parameters
foreach ($name in 'Workstations', 'All Workstations', 'Ends with a backslash\', 'A "quoted" name') {
    $file = Join-Path $bin 'result.json'
    Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue
    $psi = New-Object Diagnostics.ProcessStartInfo $exe
    $psi.Arguments = $template.Replace('##SCRIPT_PATH##', $echo).Replace('##SUB:CollectionID##', 'PS100042').Replace('##SUB:Name##', $name).Replace('##PATTERN_REQ##', 'req *').Replace('##PATTERN_AVL##', 'avl-*')
    $psi.UseShellExecute = $false
    [Diagnostics.Process]::Start($psi).WaitForExit()
    $until = (Get-Date).AddSeconds(15)
    while (-not (Test-Path -LiteralPath $file) -and (Get-Date) -lt $until) { Start-Sleep -Milliseconds 100 }
    if (-not (Test-Path -LiteralPath $file)) { Report $false "action XML: '$name' - the script did not start"; continue }
    $r = [IO.File]::ReadAllText($file) | ConvertFrom-Json
    Report ($r.CollectionID -ceq 'PS100042' -and $r.PatternRequired -ceq 'req *' -and $r.PatternAvailable -ceq 'avl-*') "action XML: '$name' - patterns '$($r.PatternRequired)', '$($r.PatternAvailable)'"
}

# --- the name comes from the ID -----------------------------------------------------------
$resolve = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Resolve-CollectionName' }, $true)
if (-not $resolve) { Report $false 'Resolve-CollectionName exists' }
else {
    . ([scriptblock]::Create($resolve.Extent.Text))
    $L = @{ CollNotFound = 'not found: {0}' }
    function Get-CMDeviceCollection { param($Id) if ($Id -eq 'PS100042') { [pscustomobject]@{ Name = 'Ends with a backslash\' } } }
    Report ((Resolve-CollectionName -ID 'PS100042') -ceq 'Ends with a backslash\') 'the name is looked up by the ID'
    $message = ''
    try { $null = Resolve-CollectionName -ID 'PS1FFFFF' } catch { $message = $_.Exception.Message }
    Report ($message -ceq 'not found: PS1FFFFF') 'an unknown ID is reported'
}

# --- the installer replaces an old launcher, also one with a newer date --------------------
$copy = Join-Path $WorkFolder 'installer'
$console = Join-Path $WorkFolder 'AdminConsole'
$target = Join-Path $console 'extensions\RightClickTools'
New-Item -ItemType Directory -Path $copy, $target -Force | Out-Null
foreach ($n in 'nopswindow.cs', 'CollectionMembership.xml', 'Manage-CollectionMembership.ps1') { Copy-Item -LiteralPath (Join-Path $extension $n) -Destination $copy }
# The copy only writes below -ConsolePath, which needs no administrator here.
$installer = [IO.File]::ReadAllText((Join-Path $extension 'Install-Extension.ps1')) -replace '#Requires -RunAsAdministrator', ''
[IO.File]::WriteAllText((Join-Path $copy 'Install-Extension.ps1'), $installer, (New-Object Text.UTF8Encoding $true))
$old = Join-Path $target 'nopswindow.exe'
[IO.File]::WriteAllText($old, 'old')
(Get-Item -LiteralPath $old).LastWriteTime = (Get-Date).AddYears(1)

$ps = "$env:windir\System32\WindowsPowerShell\v1.0\powershell.exe"
& $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $copy 'Install-Extension.ps1') -ConsolePath $console | Out-Null
Report ($LASTEXITCODE -eq 0 -and (Get-Item -LiteralPath $old).Length -gt 1000) 'the installer replaces an existing nopswindow.exe'

[IO.File]::WriteAllText((Join-Path $copy 'nopswindow.cs'), 'no C#')
$ErrorActionPreference = 'Continue'
& $ps -NoProfile -ExecutionPolicy Bypass -File (Join-Path $copy 'Install-Extension.ps1') -ConsolePath $console 2>&1 | Out-Null
Report ($LASTEXITCODE -ne 0) 'the installer fails when the launcher does not compile'

Remove-Item -LiteralPath $WorkFolder -Recurse -Force -ErrorAction SilentlyContinue
if ($failed) { Write-Host "`n$failed check(s) failed."; exit 1 }
Write-Host "`nAll checks passed."
exit 0
