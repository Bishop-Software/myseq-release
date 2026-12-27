# Installs, upgrades and removes MySEQ with a built installer, and checks what
# happens to the user's files.
# Usage: test_installer.ps1 <setup exe> <empty folder to install to>
param([Parameter(Mandatory)] [string] $Setup, [Parameter(Mandatory)] [string] $Folder)
$ErrorActionPreference = 'Stop'

function Assert-That([bool] $Condition, [string] $What) {
    if (-not $Condition) { throw "FAILED: $What" }
    Write-Host "ok: $What"
}

function Invoke-Setup([string] $Program, [string[]] $Options) {
    $all = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART') + $Options
    (Start-Process $Program $all -Wait -PassThru).ExitCode
}

function Install-MySEQ([string] $Log) {
    $code = Invoke-Setup $Setup "/DIR=`"$Folder`"", "/LOG=`"$Folder.$Log.log`""
    if ($code -ne 0) { Get-Content "$Folder.$Log.log" -Tail 40 | Out-Host }
    Assert-That ($code -eq 0) "$Log succeeds"
}

function Get-Text([string] $Name) { Get-Content -Raw (Join-Path $Folder $Name) }

if (Test-Path $Folder) { throw "$Folder already exists" }

$bad = Join-Path $env:ProgramFiles 'MySEQ installer test'
$code = Invoke-Setup $Setup "/DIR=`"$bad`""
Assert-That ($code -ne 0 -and -not (Test-Path $bad)) 'Program Files is refused'

Install-MySEQ 'install'
foreach ($file in 'MySEQ.exe', 'MySEQ.server.exe', 'myseqserver.ini', 'offsets.ini', 'VERSIONS.txt', 'cfg\Zones.ini', 'maps\default.txt', 'licenses') {
    Assert-That (Test-Path (Join-Path $Folder $file)) "$file is installed"
}
$offsets = Get-Text 'offsets.ini'

# With administrator rights, also check the parts that need them
$admin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')
if ($admin) {
    $dotnet = Get-ChildItem "$env:ProgramFiles\dotnet\shared\Microsoft.WindowsDesktop.App" -Filter '11.*' -ErrorAction Ignore
    Assert-That ([bool] $dotnet) '.NET 11 Desktop Runtime is there'
    # The upgrade has to close a running server
    $server = Start-Process (Join-Path $Folder 'MySEQ.server.exe') -PassThru
    Start-Sleep 5
    Assert-That (-not $server.HasExited) 'the server starts'
}

# An upgrade keeps what the user changed and replaces the rest
foreach ($file in 'myseqserver.ini', 'offsets.ini', 'cfg\Zones.ini', 'config.ini') {
    Set-Content (Join-Path $Folder $file) 'edited'
}
Remove-Item (Join-Path $Folder 'cfg\Races.txt')
# Make an unedited file look like one from an older release
$old = Join-Path $Folder 'cfg\Classes.txt'
$classes = Get-Content -Raw $old
Set-Content $old 'older release'
$record = Join-Path $Folder 'installed.ini'
$hash = (Get-FileHash $old).Hash.ToLower()
(Get-Content $record) -replace '^(cfg\\Classes\.txt)=.*', "`$1=$hash" | Set-Content $record

Install-MySEQ 'upgrade'
if ($admin) { Assert-That $server.HasExited 'the upgrade closes the server' }
foreach ($file in 'myseqserver.ini', 'cfg\Zones.ini', 'config.ini', 'offsets.ini.bak') {
    Assert-That ((Get-Text $file).Trim() -eq 'edited') "$file has the user's text"
}
Assert-That ((Get-Text 'offsets.ini') -eq $offsets) 'offsets.ini is replaced'
Assert-That ((Get-Text 'cfg\Classes.txt') -eq $classes) 'an unedited cfg file is updated'
Assert-That (Test-Path (Join-Path $Folder 'cfg\Races.txt')) 'a missing cfg file is restored'

$code = Invoke-Setup (Join-Path $Folder 'unins000.exe') @()
Assert-That ($code -eq 0) 'uninstall succeeds'
Assert-That (-not (Test-Path (Join-Path $Folder 'MySEQ.exe'))) 'the programs are removed'
foreach ($file in 'myseqserver.ini', 'cfg\Zones.ini', 'config.ini') {
    Assert-That ((Get-Text $file).Trim() -eq 'edited') "$file is still there after uninstalling"
}
