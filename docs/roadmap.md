# Roadmap do Quoka

Releases pequenas e regulares. Cada fase só começa quando a anterior passou no QA.
Referências de recursos: PDFgear e Stirling-PDF (só ideias; nenhum código copiado).
Tudo local, sem servidor: o Quoka é um app de desktop, não um serviço.

| Versão | Tema | Recursos |
|---|---|---|
| 0.1 ✓ | Leitor | abrir, miniaturas, sumário, busca, zoom, girar, recentes, última página |
| 0.2 | Notas | destaque, sublinhado, nota adesiva, aba Notas, salvar no PDF, desfazer |
| 0.3 | Organizar páginas | reordenar, apagar, girar, extrair, inserir páginas; juntar PDFs; dividir (por intervalo, a cada N páginas, por marcador); remover páginas em branco |
| 0.4 | Assinar e proteger | assinatura desenhada/imagem, formulários, senha (adicionar/remover), permissões, achatar (flatten) |
| 0.5 | IA | perguntar ao PDF, resumo (Foundation Models no macOS 26; senão Ollama ou chave do usuário) |
| 0.6 | OCR, tradução e acesso rápido | OCR com Vision (PDF pesquisável), tradução offline (macOS 15+), ícone na barra de menus, "Abrir com" e Serviços no menu do Finder |
| 0.7 | Marcar e carimbar | números de página, marca d'água (texto/imagem), carimbo, cabeçalho/rodapé, editar metadados |
| 0.8 ✓ | Imagens e otimização | PDF→imagens, imagens→PDF, extrair imagens, comprimir, ajustar cores (tons de cinza, inverter) |
| 0.9 | Formulários inteligentes | detectar campos em PDF sem campos (texto, linhas, caixas e quadrados, como o "Preparar formulário" do Acrobat), revisar campos (mover, apagar, renomear), preencher com dados do Contatos (AutoFill), ler tabelas no OCR |
| 0.10 | Privacidade | tarja (redact) manual, por busca/padrão (CPF, e-mail, telefone) e sugerida pela IA, limpar (sanitize: JS, metadados, anexos), remover anotações |
| 0.11 | Layout | cortar (crop), várias páginas por folha, livreto, escalar, sobrepor PDFs, anexos |
| 0.12 | Comparar e reparar | comparar dois PDFs (texto), reparar, informações do PDF, PDF/A |
| 0.13 | Automação | fluxos sem código: encadear ferramentas e rodar em lote numa pasta |
| depois | Converter | Office/HTML/Markdown/EPUB ↔ PDF (precisa de biblioteca externa: decisão do Paulo) |

Fora de escopo por enquanto: servidor, API REST, SSO e auditoria corporativa do Stirling-PDF.
Assinatura com certificado digital (ICP-Brasil) entra só se o Paulo pedir.
