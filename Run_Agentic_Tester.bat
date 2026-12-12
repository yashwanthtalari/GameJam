@echo off
setlocal

set "GAME_DIR=%~dp0game"
set "GODOT_CONSOLE=C:\Users\Yashwanth Talari\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64_console.exe"

if not exist "%GODOT_CONSOLE%" (
    for /f "delims=" %%I in ('where godot 2^>nul') do (
        set "GODOT_CONSOLE=%%I"
        goto :found_godot
    )
    echo [ERROR] Could not find Godot_v4.8-stable_win64_console.exe
    pause
    exit /b 1
)

:found_godot
echo Running Agentic Game Tester + Full Regression Suites...
"%GODOT_CONSOLE%" --headless --path "%GAME_DIR%" --script res://tests/agentic_tester.gd
if errorlevel 1 goto :failed
"%GODOT_CONSOLE%" --headless --path "%GAME_DIR%" --script res://tests/test_expansion.gd
if errorlevel 1 goto :failed
"%GODOT_CONSOLE%" --headless --path "%GAME_DIR%" --script res://tests/test_e2e.gd
if errorlevel 1 goto :failed
"%GODOT_CONSOLE%" --headless --path "%GAME_DIR%" --script res://tests/test_systems.gd
if errorlevel 1 goto :failed

echo.
echo [SUCCESS] All Agentic Tester and Regression checks passed!
echo Report saved to: %~dp0agentic_test_report.md
pause
exit /b 0

:failed
echo.
echo [FAILURE] One or more game tests failed. Check console output above.
pause
exit /b 1
