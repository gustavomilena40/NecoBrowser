#!/bin/bash
# Compila a ponte Java (java/) contra o android.jar do SDK e gera lib/necoweb.jar.
#   bash tools/android_jar.sh
# O NecoBrowserMobile.dproj referencia o jar (JavaReference); o msbuild converte para dex no APK.
P="$(cd "$(dirname "$0")/.." && pwd)"
JDK="/c/Program Files/Eclipse Adoptium/jdk-21.0.7.6-hotspot/bin"
AJAR="C:\\Users\\Public\\Documents\\Embarcadero\\Studio\\37.0\\CatalogRepository\\AndroidSDK-37.0.57242.3601\\platforms\\android-35\\android.jar"
T="$TEMP/NecoBuild/java"
rm -rf "$T"; mkdir -p "$T" "$P/lib"
cd "$P/java" || exit 1
# Java 8: o dexer do Delphi aceita, e não precisa de desugaring.
"$JDK/javac.exe" -encoding UTF-8 -source 8 -target 8 -Xlint:all -Xlint:-options \
  -bootclasspath "$AJAR" -d "$(cygpath -w "$T")" $(find . -name "*.java") || exit 1
"$JDK/jar.exe" cf "$(cygpath -w "$P/lib/necoweb.jar")" -C "$(cygpath -w "$T")" . || exit 1
echo "lib/necoweb.jar: $(du -k "$P/lib/necoweb.jar" | cut -f1) KB"
