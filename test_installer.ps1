# Installs, upgrades and removes MySEQ with a built installer, and checks what
# happens to the user's files.
# Usage: test_installer.ps1 <setup exe> <empty folder to install to>
# -RemovePrerequisites first uninstalls .NET 11 and Visual C++ from the whole
# computer, to test that the installer asks for them. Only for a build machine.
param(
    [Parameter(Mandatory)] [string] $Setup,
    [Parameter(Mandatory)] [string] $Folder,
    [switch] $RemovePrerequisites
)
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

if ($RemovePrerequisites) {
    $installed = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*' |
        Where-Object { $_.PSObject.Properties['DisplayName'] }
    # The Visual C++ setup refuses to run while it is listed as installed
    $installed | Where-Object { $_.DisplayName -match 'Visual C\+\+ .*Redistributable \(x64\) - 14\.' -and $_.PSObject.Properties['BundleCachePath'] } |
        ForEach-Object {
            $code = (Start-Process $_.BundleCachePath '/uninstall /quiet /norestart -burn.ignoredependencies=ALL' -Wait -PassThru).ExitCode
            Write-Host "removed $($_.DisplayName): $code"
        }
    $names = 'Windows Desktop Runtime - 11\.', 'Visual C\+\+ .*X64 (Minimum|Additional) Runtime - 14\.'
    $installed | Where-Object { $_.PSObject.Properties['WindowsInstaller'] -and $_.DisplayName -match ($names -join '|') } |
        ForEach-Object {
            $code = (Start-Process msiexec "/x $($_.PSChildName) /qn /norestart IGNOREDEPENDENCIES=ALL" -Wait -PassThru).ExitCode
            Write-Host "removed $($_.DisplayName): $code"
        }
    # Visual Studio on the build machine keeps these files in place
    foreach ($dll in 'msvcp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll') {
        $path = "$env:windir\System32\$dll"
        if (Test-Path $path) { Rename-Item $path "$dll.removed" }
    }

    $code = Invoke-Setup $Setup "/DIR=`"$Folder`"", "/LOG=`"$Folder.missing.log`""
    Assert-That ($code -ne 0 -and -not (Test-Path $Folder)) 'Setup stops without the prerequisites'
    Assert-That ([bool] ((Get-Content "$Folder.missing.log") -match 'Prerequisites needed: \.NET 1, Visual C\+\+ 1')) 'both prerequisites were missing'

    # Install them as a user would, from the links that Setup opens
    $links = [regex]::Matches((Get-Content -Raw "$PSScriptRoot\installer.iss"), "Url = '(https://aka\.ms/[^']+)'") | ForEach-Object { $_.Groups[1].Value }
    Assert-That (@($links).Count -eq 2) 'Setup has two download links'
    $ProgressPreference = 'SilentlyContinue'
    foreach ($link in $links) {
        $file = "$Folder.$(Split-Path $link -Leaf)"
        Invoke-WebRequest $link -OutFile $file -UseBasicParsing
        $signature = Get-AuthenticodeSignature $file
        Assert-That ($signature.Status -eq 'Valid' -and $signature.SignerCertificate.Subject -match 'O=Microsoft Corporation') "$link is from Microsoft"
        $code = (Start-Process $file '/install /quiet /norestart' -Wait -PassThru).ExitCode
        Assert-That ($code -in 0, 3010) "$link installs"
    }
}

Install-MySEQ 'install'
# The second names are those up to client 3.0.0 and server 3.1.0
function Get-Name([string] $New, [string] $Old) { if (Test-Path (Join-Path $Folder $New)) { $New } else { $Old } }
$clientExe = Get-Name 'client.exe' 'MySEQ.exe'
$serverExe = Get-Name 'server.exe' 'MySEQ.server.exe'
$patterns = Get-Name 'patterns.ini' 'offsets.ini'
foreach ($file in $clientExe, $serverExe, $patterns, 'VERSIONS.txt', 'cfg\Zones.ini', 'maps\default.txt', 'licenses') {
    Assert-That (Test-Path (Join-Path $Folder $file)) "$file is installed"
}
Assert-That (-not (Test-Path (Join-Path $Folder 'myseqserver.ini'))) 'myseqserver.ini is left for the server to create'
$patternsText = Get-Text $patterns

# With administrator rights, also check the parts that need them
$admin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole('Administrators')
if ($admin) {
    $dotnet = Get-ChildItem "$env:ProgramFiles\dotnet\shared\Microsoft.WindowsDesktop.App" -Filter '11.*' -ErrorAction Ignore
    Assert-That ([bool] $dotnet) '.NET 11 Desktop Runtime is there'
    # The upgrade has to close a running server
    $server = Start-Process (Join-Path $Folder $serverExe) -PassThru
    Start-Sleep 5
    Assert-That (-not $server.HasExited) 'the server starts'
}

# Without them, Setup cannot close the server, so it has to stop. An exe that is
# open without write sharing looks the same as a running one.
if (-not $admin) {
    $lock = [IO.File]::Open((Join-Path $Folder $serverExe), 'Open', 'Read', 'Read')
    try { $code = Invoke-Setup $Setup "/DIR=`"$Folder`"" } finally { $lock.Dispose() }
    Assert-That ($code -ne 0) 'an upgrade stops while the server is running'
}

# An upgrade keeps what the user changed and replaces the rest
foreach ($file in 'myseqserver.ini', $patterns, 'cfg\Zones.ini', 'config.ini') {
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

# Programs from before they were renamed
$oldExes = @('MySEQ.exe', 'MySEQ.server.exe' | Where-Object { $_ -notin $clientExe, $serverExe })
foreach ($file in $oldExes) { Set-Content (Join-Path $Folder $file) 'old program' }

Install-MySEQ 'upgrade'
foreach ($file in $oldExes) {
    Assert-That (-not (Test-Path (Join-Path $Folder $file))) "the old $file is removed"
}
Assert-That ([bool] ((Get-Content "$Folder.upgrade.log") -match 'Prerequisites needed: \.NET 0, Visual C\+\+ 0')) 'the prerequisites are found'
if ($admin) { Assert-That $server.HasExited 'the upgrade closes the server' }
foreach ($file in 'myseqserver.ini', 'cfg\Zones.ini', 'config.ini', "$patterns.bak") {
    Assert-That ((Get-Text $file).Trim() -eq 'edited') "$file has the user's text"
}
Assert-That ((Get-Text $patterns) -eq $patternsText) "$patterns is replaced"
Assert-That ((Get-Text 'cfg\Classes.txt') -eq $classes) 'an unedited cfg file is updated'
Assert-That (Test-Path (Join-Path $Folder 'cfg\Races.txt')) 'a missing cfg file is restored'

$code = Invoke-Setup (Join-Path $Folder 'unins000.exe') @()
Assert-That ($code -eq 0) 'uninstall succeeds'
foreach ($file in $clientExe, $serverExe) {
    Assert-That (-not (Test-Path (Join-Path $Folder $file))) "$file is removed"
}
foreach ($file in 'myseqserver.ini', 'cfg\Zones.ini', 'config.ini') {
    Assert-That ((Get-Text $file).Trim() -eq 'edited') "$file is still there after uninstalling"
}
