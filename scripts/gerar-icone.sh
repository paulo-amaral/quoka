#!/bin/zsh
# Monta Resources/Quoka.icns a partir dos PNGs prontos em assets/ (quokka_pdf_icon_<lado>x<lado>.png).
# Uso, na raiz do repositório: scripts/gerar-icone.sh
set -euo pipefail

raiz=${0:A:h:h}
origem="$raiz/assets/quokka_pdf_icon"
pasta=$(mktemp -d)/Quoka.iconset
mkdir -p "$pasta"

# Nome no iconset e lado em pixels do PNG que ele usa.
for nome lado in \
    icon_16x16 16      icon_16x16@2x 32 \
    icon_32x32 32      icon_32x32@2x 64 \
    icon_128x128 128   icon_128x128@2x 256 \
    icon_256x256 256   icon_256x256@2x 512 \
    icon_512x512 512   icon_512x512@2x 1024; do
  cp "${origem}_${lado}x${lado}.png" "$pasta/$nome.png"
done

iconutil -c icns "$pasta" -o "$raiz/Resources/Quoka.icns"
echo "Resources/Quoka.icns gerado a partir de assets/"
