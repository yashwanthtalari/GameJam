@echo off
setlocal

set "GAME_DIR=%~dp0game"
set "GODOT_EXE=C:\Users\Yashwanth Talari\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.8-stable_win64.exe"

if not exist "%GODOT_EXE%" (
    for /f "delims=" %%I in ('where godot 2^>nul') do (
        set "GODOT_EXE=%%I"
        goto :found_godot
    )
    echo [ERROR] Could not find Godot_v4.8-stable_win64.exe at:
    echo   %GODOT_EXE%
    echo Please update GODOT_EXE in this batch file or add godot to your PATH.
    pause
    exit /b 1
)

:found_godot
if not exist "%GAME_DIR%\project.godot" (
    echo [ERROR] Could not find Godot project at:
    echo   %GAME_DIR%
    pause
    exit /b 1
)

echo Launching ONE MORE DAY...
start "" "%GODOT_EXE%" --path "%GAME_DIR%"
exit /b 0
