@echo off
rem say.bat <model.onnx> <speaker|-1> <length_scale> <text.txt> <out.wav>
rem Piper reads text from stdin, so redirect the text file here.
setlocal
set "PIPER=%~dp0piper\piper.exe"
if "%~2"=="-1" (
  "%PIPER%" --model "%~1" --length_scale %3 --output_file "%~5" < "%~4" 2>nul
) else (
  "%PIPER%" --model "%~1" --speaker %2 --length_scale %3 --output_file "%~5" < "%~4" 2>nul
)
exit /b %ERRORLEVEL%
