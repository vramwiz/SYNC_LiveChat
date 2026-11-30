param(
    [string]$PluginPath = 'C:\ProgramData\aviutl2\Plugin\SYNC_LiveChat\SYNC_LiveChat.auf2',
    [string]$PreviewPath
)
# 本番 AUF2 を検査用 EXE からロードする。AviUtl2 は起動しない。
$ErrorActionPreference = 'Stop'
$PluginPath = [IO.Path]::GetFullPath($PluginPath)
if ($PreviewPath) { $PreviewPath = [IO.Path]::GetFullPath($PreviewPath) }
$outputDirectory = Join-Path (Split-Path -Parent $PSScriptRoot) 'Win64\Verification'
$dcuDirectory = Join-Path $outputDirectory 'DCU'
New-Item -ItemType Directory -Path $dcuDirectory -Force | Out-Null
$delphi = 'C:\Program Files (x86)\Embarcadero\Studio\37.0'
$compiler = Join-Path $delphi 'bin\dcc64.exe'
$libraryDirectory = Join-Path $delphi 'lib\Win64\release'
Push-Location $PSScriptRoot
try {
    & $compiler '--no-config' '-B' '-Q' '-TX.exe' '-$R+' '-$Q+' '-NSSystem;Winapi;Vcl' `
        "-U$libraryDirectory;$libraryDirectory\JA" "-E$outputDirectory" "-NU$dcuDirectory" 'LiveChat_RenderTests.dpr'
    if ($LASTEXITCODE -ne 0) { throw 'LiveChat verification build failed.' }
    $testArguments = @($PluginPath)
    if ($PreviewPath) { $testArguments += $PreviewPath }
    & (Join-Path $outputDirectory 'LiveChat_RenderTests.exe') @testArguments
    if ($LASTEXITCODE -ne 0) { throw 'Production AUF2 verification failed.' }
}
finally { Pop-Location }
