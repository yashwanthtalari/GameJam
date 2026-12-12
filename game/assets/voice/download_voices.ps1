# download_voices.ps1 - Fetch the Piper TTS engine + neural voices (~400 MB).
# Run from the game/ project root:
#   powershell -ExecutionPolicy Bypass -File .\assets\voice\download_voices.ps1
$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$toolsDir = Join-Path $root "tools"
$modelsDir = Join-Path $root "models"
New-Item -ItemType Directory -Force -Path $toolsDir, $modelsDir | Out-Null

# 1) Piper engine (Windows amd64)
$zip = Join-Path $toolsDir "piper_windows_amd64.zip"
if (-not (Test-Path (Join-Path $toolsDir "piper\piper.exe"))) {
    Write-Host "Downloading Piper engine..."
    Invoke-WebRequest -Uri "https://github.com/rhasspy/piper/releases/download/2023.11.14-2/piper_windows_amd64.zip" -OutFile $zip
    Expand-Archive -Path $zip -DestinationPath $toolsDir -Force
    Write-Host "Piper engine ready."
} else {
    Write-Host "Piper engine already present, skipping."
}

# 2) Voices: narrator (lessac-high), Sam (ryan-high), cast pool (libritts-high, 904 speakers)
$hf = "https://huggingface.co/rhasspy/piper-voices/resolve/main"
$voices = @(
    @{ File = "en_US-lessac-high";    Path = "en/en_US/lessac/high" },
    @{ File = "en_US-ryan-high";      Path = "en/en_US/ryan/high" },
    @{ File = "en_US-libritts-high";  Path = "en/en_US/libritts/high" }
)
foreach ($v in $voices) {
    $onnx = Join-Path $modelsDir ($v.File + ".onnx")
    if (Test-Path $onnx) {
        Write-Host "$($v.File) already present, skipping."
        continue
    }
    Write-Host "Downloading $($v.File) (~120 MB)..."
    Invoke-WebRequest -Uri "$hf/$($v.Path)/$($v.File).onnx" -OutFile $onnx
    Invoke-WebRequest -Uri "$hf/$($v.Path)/$($v.File).onnx.json" -OutFile ($onnx + ".json")
    Write-Host "$($v.File) ready."
}

Write-Host "All voices ready in $modelsDir"
