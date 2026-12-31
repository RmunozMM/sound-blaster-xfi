#!/bin/sh
# Instala XFiSonido.driver y reinicia el audio del Mac. Pide la clave.
set -e
cd "$(dirname "$0")"
[ -d build/XFiSonido.driver ] || { echo "Primero: ./construir.sh"; exit 1; }
D=/Library/Audio/Plug-Ins/HAL/XFiSonido.driver
sudo rm -rf "$D"
sudo cp -R build/XFiSonido.driver "$D"
sudo chown -R root:wheel "$D"
sudo killall coreaudiod
echo "Instalado"
