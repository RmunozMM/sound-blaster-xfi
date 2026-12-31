#!/bin/sh
# Quita solo XFiSonido.driver y reinicia el audio del Mac. Pide la clave.
set -e
sudo rm -rf /Library/Audio/Plug-Ins/HAL/XFiSonido.driver
sudo killall coreaudiod
echo "Desinstalado"
