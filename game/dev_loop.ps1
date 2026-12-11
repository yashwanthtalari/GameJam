# dev_loop.ps1 - ONE MORE DAY visual dev loop
# Usage: powershell -ExecutionPolicy Bypass -File .\dev_loop.ps1 [-Run] [-Test] [-Editor]
param(
  [switch]$Run,
  [switch]$Test,
  [switch]$Editor
)
$ErrorActionPreference = "Stop"
$godot = "C:\Users\Yashwanth Talari\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe"
$project = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "== ONE MORE DAY dev loop ==" -ForegroundColor Cyan
Write-Host "[1/3] Parse check..." -ForegroundColor Yellow
& $godot --headless --path $project --check-only --quit 2>&1 | Tee-Object -FilePath "$project\_last_parse.txt" | Select-Object -Last 20
if ($LASTEXITCODE -ne 0) { Write-Host "PARSE FAILED. See _last_parse.txt" -ForegroundColor Red; exit 1 }
Write-Host "Parse OK" -ForegroundColor Green

if ($Test -or -not ($Run -or $Editor)) {
  Write-Host "[2/3] Auto smoke test..." -ForegroundColor Yellow
  New-Item -ItemType File -Path "$project\_auto_test.flag" -Force | Out-Null
  & $godot --path $project -- --auto-test 2>&1 | Tee-Object -FilePath "$project\_last_test.txt" | Select-Object -Last 20
  Remove-Item "$project\_auto_test.flag" -ErrorAction SilentlyContinue
  $ok = Select-String -Path "$project\_last_test.txt" -Pattern "AUTO_TEST_DONE" -Quiet
  if (-not $ok) { Write-Host "SMOKE TEST FAILED. See _last_test.txt" -ForegroundColor Red; exit 1 }
  Write-Host "Smoke test OK (screenshots in %APPDATA%\Godot\app_userdata\ONE MORE DAY\screenshots)" -ForegroundColor Green
}

if ($Run) {
  Write-Host "[3/3] Launching game..." -ForegroundColor Yellow
  & $godot --path $project
} elseif ($Editor) {
  Write-Host "[3/3] Opening editor..." -ForegroundColor Yellow
  & $godot -e --path $project
} else {
  Write-Host "Done. Use -Run to launch, -Editor to open editor, -Test for smoke test." -ForegroundColor Cyan
}
