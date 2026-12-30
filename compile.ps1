param([string]$out = (Join-Path $PSScriptRoot "ClaudePusher.exe"))

$csc = "C:\Program Files\Microsoft Visual Studio\2022\Professional\MSBuild\Current\Bin\Roslyn\csc.exe"
$fw  = "C:\Program Files (x86)\Reference Assemblies\Microsoft\Framework\.NETFramework\v4.8"
$src = Join-Path $PSScriptRoot "ClaudePusher.cs"
$mp3 = Join-Path $PSScriptRoot "..\VoicePusher\mp3sharp_src\MP3Sharp"
$asr = Join-Path $PSScriptRoot "..\TinyAsr.NET"   # https://github.com/sensboston/TinyAsr.NET
$ico = Join-Path $PSScriptRoot "claude_icon.ico"

$model = Join-Path $asr "models\en-ru-uk.tzf.gz"
$vad   = Join-Path $asr "models\silero_vad.onnx.gz"
# twice as fast recognition; fetched by: dotnet build ..\TinyAsr.NET\src\TinyAsr.NET -p:VectorT=true
$nuget = (dotnet nuget locals global-packages -l) -replace '^.*?:\s*', ''
$vec   = Join-Path $nuget "system.numerics.vectors\4.5.0\lib\net46\System.Numerics.Vectors.dll"
foreach ($f in $mp3, $model, $vad, $vec)
{
    if (-not (Test-Path $f)) { Write-Host "FAILED: $f not found" -ForegroundColor Red; exit 1 }
}

Remove-Item $out -Force -ErrorAction SilentlyContinue

$mp3src = Get-ChildItem -Path $mp3 -Recurse -Filter "*.cs" |
    Where-Object { $_.FullName -notmatch "\\IO\\" } |
    ForEach-Object { $_.FullName }

$asrsrc = Get-ChildItem -Path (Join-Path $asr "src\TinyAsr.NET") -Filter "*.cs" | ForEach-Object { $_.FullName }

$result = & $csc /target:winexe /langversion:latest /unsafe /optimize+ /define:TINYASR_VECTOR_T `
    /r:"$fw\System.dll" `
    /r:"$fw\System.Core.dll" `
    /r:"$fw\System.Windows.Forms.dll" `
    /r:"$fw\System.Drawing.dll" `
    /r:"$fw\System.Web.Extensions.dll" `
    /r:"$fw\System.Numerics.dll" `
    /r:"$vec" `
    /resource:"$model,stt_model" `
    /resource:"$vad,stt_vad" `
    /resource:"$vec,vectors" `
    /win32icon:$ico `
    /out:$out $src @mp3src @asrsrc 2>&1

Write-Host $result

if ($result | Where-Object { $_ -match ": error" }) { Write-Host "FAILED" -ForegroundColor Red; exit 1 }
elseif (Test-Path $out) { Write-Host "SUCCESS: $out" -ForegroundColor Green }
else { Write-Host "FAILED: exe not created" -ForegroundColor Red; exit 1 }
