@echo off
rem Lance Walker Z en mode test : dans la partie, la touche du carre (au-dessus de Tab) (ou F1) ouvre la console.
rem Tape "aide" pour la liste : donne, fais, vol, invisible, invincible, soigne, heure, temps, va, tue.
setlocal
set "GODOT="
for /f "delims=" %%G in ('where godot 2^>nul') do if not defined GODOT set "GODOT=%%G"
if not defined GODOT for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do for %%F in ("%%D\Godot_v*_win64.exe") do set "GODOT=%%F"
if defined GODOT start "" "%GODOT%" --path "%~dp0." -- --triche
if defined GODOT exit /b 0
echo Godot est introuvable sur ce PC.
echo Installe-le en tapant cette commande dans un terminal, puis relance ce fichier :
echo     winget install GodotEngine.GodotEngine
pause
