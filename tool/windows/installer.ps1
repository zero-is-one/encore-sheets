# Makes the Windows installer, build\installer\EncoreSheets-<version>-windows-setup.exe,
# from the release build. Needs Inno Setup 6 and Visual Studio.
#   tool/dev.ps1 build windows --release
#   tool/windows/installer.ps1 -Version 0.9.0-beta.6
param([Parameter(Mandatory)][string]$Version)
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path "$PSScriptRoot\..\..").Path
$app = "$root\build\windows\x64\runner\Release"
if (-not (Test-Path "$app\encore_sheets.exe")) { throw "No release build in $app" }

# Flutter's apps need the Visual C++ runtime, which not every PC has.
$programs = ${env:ProgramFiles(x86)}
$studio = & "$programs\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
$runtime = Get-Item "$studio\VC\Redist\MSVC\*\x64\Microsoft.VC*.CRT" |
  Sort-Object { $_.Parent.Parent.Name } | Select-Object -Last 1
if (-not $runtime) { throw "No Visual C++ runtime in $studio" }

& "$programs\Inno Setup 6\ISCC.exe" /Qp "/DVersion=$Version" "/DApp=$app" `
  "/DRuntime=$($runtime.FullName)" "/DRoot=$root" "$PSScriptRoot\installer.iss"
if ($LASTEXITCODE -ne 0) { throw "Inno Setup ended with $LASTEXITCODE" }
