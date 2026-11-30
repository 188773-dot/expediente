@echo off
rem Instala o driver de aceleracao do emulador (Android Emulator Hypervisor Driver, do Google).
rem Precisa ser feito UMA vez neste notebook. O Windows vai pedir permissao de administrador: clique em Sim.
rem Para desinstalar depois: rode o mesmo silent_install.bat com o parametro -u.
set "AEHD=%LOCALAPPDATA%\Android\Sdk\extras\google\Android_Emulator_Hypervisor_Driver"
if not exist "%AEHD%\silent_install.bat" (echo Driver nao encontrado em %AEHD% & pause & exit /b 1)
call "%AEHD%\silent_install.bat"
echo.
echo Se apareceu "STATE: 4 RUNNING", deu certo. Pode fechar esta janela.
pause
