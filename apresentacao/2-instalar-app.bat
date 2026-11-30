@echo off
rem Instala (ou atualiza) o Expediente no emulador aberto. Os dados do app sao mantidos.
set "ADB=%LOCALAPPDATA%\Android\Sdk\platform-tools\adb.exe"
echo Esperando o emulador ficar pronto...
"%ADB%" wait-for-device
"%ADB%" install -r "%~dp0Expediente.apk"
if errorlevel 1 (echo Nao deu certo. O emulador esta aberto? & pause & exit /b 1)
rem Reinicia a tela inicial do Android para o widget usar o app novo.
"%ADB%" shell am force-stop com.android.launcher3
"%ADB%" shell input keyevent KEYCODE_HOME
echo Pronto! Procure o icone Expediente no emulador.
pause
