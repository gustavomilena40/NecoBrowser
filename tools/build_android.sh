#!/bin/bash
# Compila o NecoBrowserMobile (Android64) e gera o APK assinado com a chave de depuração do Delphi.
#   bash tools/build_android.sh <etiqueta> [--install]
# O msbuild do Delphi faz tudo (dccaarm64, aapt2, dexer, assinatura) a partir do .dproj e do
# .deployproj. A saída intermediária fica em Android64\Debug (fora do Git); o APK é copiado para
# %TEMP%\NecoBuild\<etiqueta>\NecoBrowserMobile.apk, com o log ao lado.
# --install: instala pelo adb no aparelho ligado (o totem) e abre o app.
# Com MSYS_NO_PATHCONV o Git Bash não traduz o "//c" do cmd e nada compila.
unset MSYS_NO_PATHCONV
P="$(cd "$(dirname "$0")/.." && pwd)"
T="$TEMP/NecoBuild"
STUDIO="C:\\Program Files (x86)\\Embarcadero\\Studio\\37.0"
ADB="/c/Users/Public/Documents/Embarcadero/Studio/37.0/CatalogRepository/AndroidSDK-37.0.57242.3601/platform-tools/adb.exe"
PKG=io.github.gustavomilena40.necobrowser
[ -n "$1" ] || { echo "uso: bash tools/build_android.sh <etiqueta> [--install]"; exit 2; }
OUT="$T/$1"
mkdir -p "$OUT"
cd "$P" || exit 1
python -I "$P/tools/bomcrlf.py" NecoBrowserMobile.dpr NecoBrowserMobile.dproj NecoBrowserMobile.deployproj \
  src/core/*.pas src/engine/*.pas src/ui/*.pas | grep -v " ok$"

# O msbuild não reconverte para dex um .jar que mudou (lib\necoweb.jar): apaga a conversão
# antiga e a marca do classes.dex, para o APK sempre levar a ponte Java atual.
rm -rf Android64/Debug/*-dexed.jar Android64/Debug/BuildClassesDex.stamp \
  Android64/Debug/NecoBrowserMobile.classes

LOG="$OUT/build.log"
rm -f "$LOG" "$OUT/NecoBrowserMobile.apk" Android64/Debug/NecoBrowserMobile/bin/NecoBrowserMobile.apk
BAT="$(mktemp --suffix=.bat)"
cat > "$BAT" <<EOF
@echo off
call "$STUDIO\\bin\\rsvars.bat"
cd /d "$(cygpath -w "$P")"
msbuild NecoBrowserMobile.dproj /t:Build;Deploy /p:Config=Debug /p:Platform=Android64 /v:normal /nologo > "$(cygpath -w "$LOG")" 2>&1
exit /b %ERRORLEVEL%
EOF
cmd //c "$(cygpath -w "$BAT")"; RC=$?
rm -f "$BAT"
[ -s "$LOG" ] || { echo "FALHOU: o msbuild não rodou (sem log)"; exit 1; }

# Avisos e dicas do compilador (únicos), como no tools/build.sh.
AV=$(grep -a -E "\.(pas|dpr)\([0-9]+\).*(warning|hint|[Ww]arning|[Hh]int)" "$LOG" | sed -E 's/.*[\\/]([^\\/]+\.(pas|dpr))\(/\1(/' | sort -u)
NAV=$(printf "%s" "$AV" | grep -c . )
ERRS=$(grep -a -E "error (E|F)[0-9]+|: error |Fatal: " "$LOG" | sed -E 's/^ +//' | sort -u)
ERR=$(printf "%s" "$ERRS" | grep -c .)
APK="Android64/Debug/NecoBrowserMobile/bin/NecoBrowserMobile.apk"
echo "EXIT=$RC  erros=$ERR  avisos/dicas=$NAV  log=$LOG"
[ "$NAV" -gt 0 ] && printf "%s\n" "$AV"
[ "$ERR" -gt 0 ] && printf "%s\n" "$ERRS" | head -20
if [ $RC -ne 0 ] || [ ! -f "$APK" ]; then
  echo "FALHOU (sem APK)"; exit 1
fi
cp -f "$APK" "$OUT/NecoBrowserMobile.apk"
echo "APK: $OUT/NecoBrowserMobile.apk ($(du -k "$OUT/NecoBrowserMobile.apk" | cut -f1) KB)"

if [ "$2" = "--install" ]; then
  "$ADB" install -r "$(cygpath -w "$OUT/NecoBrowserMobile.apk")" || exit 1
  "$ADB" shell monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
  echo "instalado e aberto no aparelho"
fi
