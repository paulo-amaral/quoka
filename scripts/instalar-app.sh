#!/bin/zsh
# Compila o Quoka, monta o Quoka.app e instala em /Applications, substituindo a versão anterior.
# Rodar a cada release (ver docs/empacotamento.md).
set -euo pipefail

raiz=${0:A:h:h}
destino=${1:-/Applications}
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

cd "$raiz"
versao=$(sed -n 's/.*current = "\(.*\)".*/\1/p' Sources/QuokaCore/Version.swift)
for chave in CFBundleShortVersionString CFBundleVersion; do
    valor=$(plutil -extract $chave raw Resources/Info.plist)
    if [[ $valor != "$versao" ]]; then
        echo "Info.plist tem $chave=$valor, mas QuokaVersion.current é $versao. Acerte o Info.plist antes de instalar." >&2
        exit 1
    fi
done

swift build -c release --disable-sandbox

pacote=$(mktemp -d)/Quoka.app
mkdir -p "$pacote/Contents/MacOS" "$pacote/Contents/Resources"
cp .build/release/Quoka "$pacote/Contents/MacOS/"
cp Resources/Info.plist "$pacote/Contents/Info.plist"
cp Resources/Quoka.icns "$pacote/Contents/Resources/"
plutil -lint "$pacote/Contents/Info.plist"

osascript -e 'quit app id "app.quoka"' 2>/dev/null || true
if [[ -d "$destino/Quoka.app" ]]; then
    "$lsregister" -u "$destino/Quoka.app"
    rm -rf "$destino/Quoka.app"
fi
mv "$pacote" "$destino/Quoka.app"
"$lsregister" -f "$destino/Quoka.app"
/System/Library/CoreServices/pbs -update

echo "Instalado: $destino/Quoka.app $(defaults read "$destino/Quoka.app/Contents/Info" CFBundleShortVersionString)"
