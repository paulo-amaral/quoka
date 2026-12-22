# Quoka — regras para agentes

Leitor e editor de PDF nativo em Swift, com IA adaptativa. Dono: Paulo Amaral. Coordenação técnica: Gandalf.

## Arquitetura (ver docs/adr/0001)
- `Sources/QuokaCore`: lógica pura (modelos, notas, busca, sessão, IA por protocolo). **Proibido** importar SwiftUI, AppKit ou PDFKit. Base do port para Windows e Linux.
- `Sources/Quoka`: app macOS (SwiftUI + PDFKit). Só interface e adaptadores de sistema.
- Recursos dependentes de sistema/hardware passam por `Capabilities` e `if #available`; nunca quebrar no macOS 13.

## Regras
- macOS 13+ (Intel e Apple Silicon). Swift Package, sem projeto Xcode.
- Sem dependências externas sem aprovação do Paulo (registrar ADR).
- Simples primeiro: nada de camadas, injeção ou abstrações sem uso real na versão atual.
- Interface em pt-BR; textos curtos.
- Build e testes: `swift build --disable-sandbox` e `swift test --disable-sandbox`. Lógica nova no Core precisa de teste.
- Cada versão: atualizar `CHANGELOG.md` e `QuokaVersion.current`. Sem push na `main` sem revisão do Gandalf.
- Sem publicar release, enviar ou instalar nada sem autorização do Paulo.
- Ao fim de cada etapa (depois do QA), mostrar ao Paulo o app rodando com a versão nova, antes do merge em main.

## Roadmap
Ver docs/roadmap.md (fases v0.1 a v0.12, inspiradas em PDFgear e Stirling-PDF, sem copiar código).
