@echo off
rem Inicia My Pets con Godot 4. Busca el ejecutable de Godot en el PATH,
rem en la variable GODOT o en carpetas comunes de instalacion.
setlocal
set "PROJECT=%~dp0.."

if defined GODOT if exist "%GODOT%" goto run

for %%G in (godot.exe godot4.exe) do (
  for /f "delims=" %%P in ('where %%G 2^>nul') do (set "GODOT=%%P" & goto run)
)

for %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages" "%ProgramFiles%\Godot" "%USERPROFILE%\Downloads" "%USERPROFILE%\Desktop" "%LOCALAPPDATA%\Programs" "%ProgramFiles(x86)%\Steam\steamapps\common\Godot Engine") do (
  if exist "%%~D" for /f "delims=" %%P in ('dir /s /b "%%~D\Godot_v4*.exe" 2^>nul ^| findstr /v /i console') do (set "GODOT=%%P" & goto run)
)

echo No se encontro Godot 4.
echo Instalalo desde https://godotengine.org/download o con:  winget install GodotEngine.GodotEngine
echo Tambien puedes definir la variable GODOT con la ruta al ejecutable.
pause
exit /b 1

:run
rem Primera vez: importa los recursos del proyecto.
if not exist "%PROJECT%\.godot" "%GODOT%" --path "%PROJECT%" --headless --import
start "" "%GODOT%" --path "%PROJECT%"
