# Quoka

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-blue)](https://www.apple.com/macos/) [![Swift](https://img.shields.io/badge/Swift-orange?logo=swift&logoColor=white)](https://swift.org/) [![License: MIT](https://img.shields.io/badge/License-MIT-green)](LICENSE)

A lightweight, privacy-focused native PDF reader and editor for macOS with on-device AI.

Leitor e editor de PDF nativo para macOS, leve e privado, com IA que roda no próprio Mac.

![Quoka displaying NIST SP 800-30 Rev. 1](assets/quoka-screenshot.png)

Example document: [NIST SP 800-30 Rev. 1](https://nvlpubs.nist.gov/nistpubs/Legacy/SP/nistspecialpublication800-30r1.pdf).

## Requirements / Requisitos

macOS 13 or later and Swift. / macOS 13 ou mais recente e Swift.

## Run / Rodar

From the repository directory, run `swift run --disable-sandbox Quoka`.

No diretório do repositório, execute `swift run --disable-sandbox Quoka`.

## Contributing / Como contribuir

Open an issue to discuss bugs, ideas or external dependencies. For a pull request, describe the change and add tests for new Core logic. Run `swift build --disable-sandbox` and `swift test --disable-sandbox`.

Abra uma issue para discutir problemas, ideias ou dependências externas. Em um pull request, descreva a alteração e adicione testes para novas lógicas do Core. Execute `swift build --disable-sandbox` e `swift test --disable-sandbox`.

See [AGENTS.md](AGENTS.md) for repository guidance. / Consulte [AGENTS.md](AGENTS.md) para orientações do repositório.

## License / Licença

[MIT](LICENSE)
