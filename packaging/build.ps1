# Builds the two release zips in .\release from the current project files.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$proj = Split-Path $PSScriptRoot
$out = "$proj\release"
$version = (Get-Content "$PSScriptRoot\manifest.json" -Raw | ConvertFrom-Json).version_number
$modVersion = (Get-Content "$proj\JokersDrawer\JokersDrawer.json" -Raw | ConvertFrom-Json).version
if (($modVersion -split '~')[0] -ne $version) { throw "Versions differ: mod $modVersion, manifest $version" }
New-Item -ItemType Directory -Force $out | Out-Null

function Write-Zip($name, $files) {
    $path = "$out\$name"
    if (Test-Path $path) { Remove-Item $path }
    $zip = [IO.Compression.ZipFile]::Open($path, 'Create')
    try { foreach ($f in $files) { [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $f[0], $f[1]) } }
    finally { $zip.Dispose() }
    $path
}
$mod = Get-ChildItem "$proj\JokersDrawer" -Recurse -File | ForEach-Object {
    , @($_.FullName, $_.FullName.Substring("$proj\JokersDrawer\".Length).Replace('\', '/'))
}
$docs = foreach ($d in 'README.md', 'CHANGELOG.md', 'LICENSE') { , @("$proj\$d", $d) }

# Manual download: one folder to drop into Mods.
Write-Zip "JokersDrawer-$version.zip" (@($mod) + @($docs) | ForEach-Object { , @($_[0], "JokersDrawer/$($_[1])") })
# Thunderstore: everything at the top of the zip.
Write-Zip "TwistedDreamsxxx-JokersDrawer-$version-thunderstore.zip" (@($mod) + @($docs) + @(, @("$PSScriptRoot\manifest.json", 'manifest.json')) + @(, @("$PSScriptRoot\icon.png", 'icon.png')))