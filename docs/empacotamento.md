# Montar o Quoka.app

O projeto é um Swift Package, sem projeto Xcode. O `Info.plist` que liga o app ao Finder (Abrir com, Serviços) fica em `Resources/Info.plist` e é copiado à mão para o pacote.

## Instalar em /Applications (a cada release)

`scripts/instalar-app.sh` faz os passos abaixo de uma vez. Ele fecha o Quoka aberto, substitui `/Applications/Quoka.app` e registra o app de novo. Para instalar em outra pasta, passe o caminho: `scripts/instalar-app.sh ~/Applications`.

## Passos (manuais)

1. Compilar: `swift build -c release --disable-sandbox`
2. Criar a estrutura:
   - `mkdir -p Quoka.app/Contents/MacOS Quoka.app/Contents/Resources`
3. Copiar o executável: `cp .build/release/Quoka Quoka.app/Contents/MacOS/`
4. Copiar o plist: `cp Resources/Info.plist Quoka.app/Contents/Info.plist`
5. Copiar o ícone: `cp Resources/Quoka.icns Quoka.app/Contents/Resources/`
6. Validar: `plutil -lint Quoka.app/Contents/Info.plist`
7. Registrar no Launch Services: `/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f Quoka.app`
8. Atualizar os Serviços: `/System/Library/CoreServices/pbs -update` (ou reiniciar o Finder).

## Antes de distribuir

- `CFBundleIdentifier` é `app.quoka`.
- Manter `CFBundleShortVersionString` e `CFBundleVersion` iguais a `QuokaVersion.current`.
- Assinar o pacote (ainda não feito neste projeto).
- Ícone: `Resources/Quoka.icns` sai de `scripts/gerar-icone.swift`, que desenha o quokka em vetor no estilo do Capy e do Boto. Para mudar o desenho, edite o script e rode `swift scripts/gerar-icone.swift`.

## Serviços do Finder

- Depois de registrar, os itens aparecem no botão direito de um PDF, em Serviços: "Abrir no Quoka" e "OCR com o Quoka".
- O macOS pode pedir para ativar os Serviços em Ajustes do Sistema > Teclado > Atalhos > Serviços.
- Não há extensão Finder Sync nesta versão.
