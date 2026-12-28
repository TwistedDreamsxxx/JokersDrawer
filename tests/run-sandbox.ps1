# Runs the in-game tests in isolated copies of Balatro, one process per test group.
# Expects $Sandbox\game (game folder without the Steam DLLs) and
# $Sandbox\AppData\Balatro (settings, profiles, Mods). Your real install is never used.
param([Parameter(Mandatory)][string]$Sandbox, [string[]]$Groups = @('view', 'act', 'play', 'use', 'controls', 'organize'), [int]$TimeoutSec = 150, [string]$ModPath)
$ErrorActionPreference = 'Stop'
$proj = Split-Path $PSScriptRoot
if (-not $ModPath) { $ModPath = "$proj\JokersDrawer" } # or an unpacked release zip
$base = "$Sandbox\AppData\Balatro"
if ($base -like "$env:APPDATA*") { throw 'Refusing to run against the real Balatro folder.' }

$runs = foreach ($g in $Groups) {
    $w = "$Sandbox\workers\$g"
    $data = "$w\AppData\Balatro"
    New-Item -ItemType Directory -Force $data | Out-Null
    # Mirror the pristine copy so every run starts from the same state.
    robocopy $base $data /MIR /MT:8 /XD "$base\Mods\JokersDrawer" "$base\Mods\JDrawerTest" "$base\Mods\lovely\dump" "$base\Mods\lovely\game-dump" "$base\Mods\lovely\log" /XF jdtest.log JokersDrawer.jkr /NFL /NDL /NJH /NJS /NP | Out-Null
    robocopy $ModPath "$data\Mods\$(Split-Path $ModPath -Leaf)" /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
    robocopy "$PSScriptRoot\JDrawerTest" "$data\Mods\JDrawerTest" /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
    Remove-Item "$data\*.png", "$data\jdtest.log", "$data\config\JokersDrawer.jkr" -ErrorAction SilentlyContinue

    $psi = New-Object Diagnostics.ProcessStartInfo "$Sandbox\game\Balatro.exe"
    $psi.WorkingDirectory = "$Sandbox\game"
    $psi.UseShellExecute = $false
    $psi.EnvironmentVariables['APPDATA'] = "$w\AppData"
    $psi.EnvironmentVariables['LOVELY_MOD_DIR'] = "$data\Mods"
    $psi.EnvironmentVariables['JDRAWER_SANDBOX'] = $w
    $psi.EnvironmentVariables['JDRAWER_GROUP'] = $g
    [pscustomobject]@{ Group = $g; Log = "$data\jdtest.log"; Process = [Diagnostics.Process]::Start($psi) }
}
$deadline = (Get-Date).AddSeconds($TimeoutSec)
foreach ($r in $runs) {
    $left = [Math]::Max(0, [int]($deadline - (Get-Date)).TotalMilliseconds)
    $late = -not $r.Process.WaitForExit($left)
    if ($late) { $r.Process.Kill() }
    "######## $($r.Group)$(if ($late) { ' TIMED OUT (killed)' })"
    if (Test-Path $r.Log) { Get-Content $r.Log -Encoding UTF8 } else { 'No test log was written.' }
}