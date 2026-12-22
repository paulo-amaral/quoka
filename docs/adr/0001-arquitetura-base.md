# ADR 0001 — Arquitetura base do Quoka

Status: aceito · 2026-12-22

## Decisão
- App nativo em Swift: SwiftUI + PDFKit, Swift Package, macOS 13+.
- Dois módulos: `QuokaCore` (lógica pura e portável) e `Quoka` (app macOS).
- IA atrás de um protocolo único; implementações: Foundation Models (macOS 26 + Apple Intelligence), modelo local (Ollama) e chave de API. Escolha automática pela `Capabilities`.
- Releases pequenas e regulares (uma fase por versão).

## Motivo
App leve (MBs em vez de centenas), offline e privado; o Core sem dependências da Apple permite trocar só a interface ao portar para Windows e Linux.

## Consequências
- PDFKit não existe fora da Apple: o port exigirá outra biblioteca de PDF (decisão futura, novo ADR).
- Conversão para Office exige biblioteca extra: decidir na v0.7.
