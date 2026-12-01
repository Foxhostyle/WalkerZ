@echo off
rem Lance la essai de ville de Walker Z (une mesure de vitesse, pas le jeu). Cherche Godot dans le PATH, puis dans le dossier d'installation de winget.
setlocal
set "GODOT="
for /f "delims=" %%G in ('where godot 2^>nul') do if not defined GODOT set "GODOT=%%G"
if not defined GODOT for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do for %%F in ("%%D\Godot_v*_win64.exe") do set "GODOT=%%F"
if defined GODOT start "" "%GODOT%" --path "%~dp0." --fullscreen res://scenes/essai_ville.tscn
if defined GODOT exit /b 0
echo Godot est introuvable sur ce PC.
echo Installe-le en tapant cette commande dans un terminal, puis relance ce fichier :
echo     winget install GodotEngine.GodotEngine
pause
