@echo off
rem ====================================================
rem Build script for Nebula Launcher - Windows only (Flutter)
rem ====================================================

cd /d "%~dp0"

echo Building Flutter Windows executable (Release)...
call flutter build windows
if errorlevel 1 (
    echo ERROR: Flutter build failed. Check the logs above.
    exit /b 1
)

rem Copy any user-added assets from Debug run to Release build folder
if exist "build\windows\x64\runner\Debug\assets" (
    echo Copying current user assets from Debug to Release...
    xcopy "build\windows\x64\runner\Debug\assets" "build\windows\x64\runner\Release\assets" /E /I /Y
)

echo Build completed successfully. Find the executable in:
echo build\windows\x64\runner\Release\nebula_launcher.exe
pause
