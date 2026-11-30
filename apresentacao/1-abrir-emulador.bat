@echo off
rem Abre o emulador "Expediente" usando a webcam do notebook como camera frontal.
rem A primeira abertura demora uns 5 minutos; as seguintes, cerca de 1 minuto.
set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
set "ANDROID_SDK_ROOT=%ANDROID_HOME%"
echo Abrindo o emulador... aguarde a tela inicial do Android aparecer.
start "" "%ANDROID_HOME%\emulator\emulator.exe" -avd Expediente -camera-front webcam0 -camera-back emulated -no-boot-anim
