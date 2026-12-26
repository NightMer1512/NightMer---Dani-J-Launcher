@echo off
cd /d "%~dp0.."
set /p GODOT=Trascina qui Godot.exe e premi Invio: 
set /p OLD=Cartella della versione VECCHIA: 
set /p NEW=Cartella della versione NUOVA: 
set /p TAG=Tag della versione vecchia (es. v3.6): 
set GODOT=%GODOT:"=%
set OLD=%OLD:"=%
set NEW=%NEW:"=%
"%GODOT%" --headless --path . -s tools/make_patch.gd -- "%OLD%" "%NEW%" "%TAG%" "%CD%\patch_uscita"
pause
