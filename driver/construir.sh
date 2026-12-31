#!/bin/sh
set -e
cd "$(dirname "$0")"
ID=$(security find-identity -v -p codesigning | awk -F'"' '/Apple Development/{print $2; exit}')
B=build/XFiSonido.driver
rm -rf build && mkdir -p build/obj "$B/Contents/MacOS"
for f in libASPL/src/*.cpp; do
  clang++ -std=c++17 -O2 -fPIC -IlibASPL/include -IlibASPL/src -c "$f" -o build/obj/$(basename "$f" .cpp).o
done
clang++ -std=c++17 -O2 -IlibASPL/include -bundle Driver.cpp build/obj/*.o \
  -framework CoreAudio -framework CoreFoundation -o "$B/Contents/MacOS/XFiSonido"
cp Info.plist "$B/Contents/"
codesign --force --sign "$ID" "$B"
codesign --verify --strict "$B" && echo "Lista: $PWD/$B"
