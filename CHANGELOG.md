# Changelog

## 0.8.0 (em desenvolvimento)

- Menu Documento, imagens e otimização (tudo local, sem rede):
  - **Exportar como imagens…**: salva páginas selecionadas (ex.: `1-3, 5`) em PNG ou JPEG, com 72, 150 ou 300 dpi, numa pasta escolhida.
  - **Criar PDF a partir de imagens…**: reúne várias imagens na ordem escolhida em um PDF, no tamanho original da imagem ou ajustado para A4/Carta.
  - **Extrair imagens…**: extrai as imagens embutidas para uma pasta escolhida.
  - **Comprimir PDF…**: níveis Baixo, Médio e Alto com prévia do tamanho antes e depois, salvando como novo arquivo ou substituindo o atual após confirmação.
  - **Ajustar cores…**: tons de cinza e inverter cores por intervalo de páginas, com suporte a Desfazer (⌘Z).
- Lógica pura (intervalos, cálculo de pixels por dpi, enquadramento A4/Carta, níveis de compressão e formatação de tamanho) no `QuokaCore`, com testes.
- Limites conhecidos:
  - A extração de imagens renderiza a área de cada imagem XObject na página (mantém rotação e espaços de cor, mas inclui elementos sobrepostos na mesma área e não extrai imagens inline `BI/ID/EI`).
  - A compressão recomprime as páginas como JPEG: o texto deixa de ser selecionável e pesquisável, e notas, links e campos de formulário são perdidos. A folha avisa antes.
  - Ajustar cores transforma as páginas ajustadas em imagem: o texto delas deixa de ser selecionável e pesquisável (⌘Z desfaz). A folha avisa antes.

## 0.7.0 (em desenvolvimento)

- Menu Marcar, item "Números, marca d'água e carimbo…" (⇧⌘M). Uma folha com prévia da página atual, e tudo é aplicado de uma vez (⌘Z desfaz):
  - Números de página: 6 posições, formatos "1", "1 de N" e "Página 1", número inicial, tamanho e intervalo de páginas.
  - Marca d'água de texto ou imagem PNG/JPG: opacidade, ângulo, tamanho, centro ou mosaico, intervalo de páginas.
  - Cabeçalho e rodapé com {pagina}, {total}, {data} e {arquivo}.
  - Carimbo na página atual: APROVADO, RASCUNHO, CONFIDENCIAL, PAGO, data de hoje, ou texto livre. É uma anotação de carimbo: move e apaga como as outras.
- Arquivo > Propriedades…: título, autor, assunto e palavras-chave do PDF. Também desfaz com ⌘Z.
- Lógica pura (posições, formatos, intervalos, variáveis, mosaico, metadados) no Core, com testes.
- Limites conhecidos:
  - A marca d'água em páginas giradas segue o ângulo como visto na tela.
  - O carimbo é desenhado pelo app; depois de salvar e reabrir, confirme no app que a aparência se mantém.
  - Marcas e carimbo ainda não foram testados na interface aqui: confirme no app, incluindo ⌘Z e mover o carimbo.
  - Os cabeçalhos e rodapés usam Helvetica, sem escolha de fonte.

## 0.6.0 (em desenvolvimento)

- Reconhecer texto (OCR), no menu Documento: lê as páginas sem texto com o Vision, em português e inglês, com a opção de precisão alta. Mostra a barra de progresso e o botão "Cancelar". Páginas que já têm texto são puladas.
- A IA (perguntar ao PDF e resumir) usa o texto do OCR nas páginas que não tinham texto.
- Traduzir (menu Documento, macOS 15 ou mais novo): painel lateral com a seleção ou a página atual, e idioma de destino escolhido na lista. A tradução usa o tradutor do sistema, offline. O sistema pede permissão para baixar cada idioma. Em macOS mais antigo, o item aparece desligado com o motivo no rótulo.
- Ícone na barra de menus: abrir PDF, recentes (até 8), OCR de um PDF, resumir com IA, mostrar o Quoka e sair. Ligado por padrão; desligue em Ajustes (⌘,) > Geral (vale ao abrir o Quoka de novo). Com o ícone ligado, fechar a última janela não encerra o app.
- Finder: o Quoka aparece em "Abrir com" para PDFs, e há dois Serviços no menu de contexto: "Abrir no Quoka" e "OCR com o Quoka". Ainda não há extensão própria do Finder. O pacote é montado à mão (ver docs/empacotamento.md).
- Lógica pura do OCR (ordem de leitura, caixas, páginas sem texto, corte de texto para tradução) no Core, com testes.
- Limites conhecidos:
  - O ícone da barra de menus é um símbolo do sistema: o repositório ainda não tem o ícone do Quoka.
  - Os Serviços do Finder só valem depois de montar e registrar o pacote (ver docs/empacotamento.md). Se o Quoka estiver sem janela e o ícone da barra desligado, o arquivo abre quando a janela voltar.
  - O OCR grava uma camada de texto invisível no PDF: a busca e copiar do PDFKit encontram o texto reconhecido. Validado no app com um PDF só de imagem: depois do OCR, a busca encontra e destaca a palavra no lugar certo.
  - O texto do OCR some ao editar páginas ou abrir outro arquivo. Basta rodar o OCR de novo.
  - A troca de páginas feita pelo OCR deve entrar no desfazer (⌘Z). Ainda não testado no app.
  - A tradução e o OCR não foram rodados com a interface aqui: o build e os testes do Core passam, mas o uso no app ainda precisa de teste manual.

## 0.5.0 (em desenvolvimento)

- Perguntar ao PDF (⌘J): painel lateral. A resposta cita a página, como "(p. 12)", e clicar na citação leva até ela. Responde só com base no texto do documento; se não encontrar, diz isso.
- Resumir documento, ou só as páginas selecionadas no modo Organizar (⌥⌘O). O resumo sai em tópicos com a página citada. Documentos grandes são resumidos em partes.
- Provedores de IA, em ordem automática: Apple Intelligence no aparelho (macOS 26 ou mais novo, com a função ligada), Ollama rodando neste Mac e, por último, chave de API própria (endereço compatível com OpenAI).
- Preferências de IA (⌘,): escolher o provedor, o modelo do Ollama, o endereço, o modelo e a chave da API, com o botão "Testar conexão". O teste envia só uma frase de teste.
- Privacidade: Apple Intelligence e Ollama não enviam nada para fora do Mac. Antes de enviar texto do PDF pela chave de API, o app pede permissão ("Permitir" ou "Cancelar"). A permissão vale para o endereço escolhido e é lembrada. A chave fica no Keychain do macOS, nunca em arquivos ou preferências comuns.
- Sem nenhum provedor pronto, o painel explica como ativar um. O resto do app funciona como antes.
- Limites conhecidos: PDF só de imagem (sem OCR) não tem texto para responder. O Ollama foi testado só com um servidor falso neste Mac, não com o Ollama real. O Apple Intelligence não foi testado em execução. O texto de todas as páginas é lido a cada pedido. O resumo aparece de uma vez, sem ir chegando em partes.

## 0.4.0 (em desenvolvimento)

- Assinatura: desenhar com mouse ou trackpad, ou importar PNG/JPG (PNG mantém o fundo transparente). Até 3 assinaturas salvas em Application Support, nunca na nuvem.
- Colocar a assinatura na página: arrastar para posicionar e puxar o canto para redimensionar. Gravada como anotação de imagem no PDF.
- Formulários: preencher campos existentes (texto, caixa de seleção, opção, lista) e "Limpar formulário".
- Senha: abrir PDF protegido (pede a senha), adicionar senha de abertura e remover senha de um PDF que você conseguiu abrir. Senhas não são gravadas no app.
- Permissões ao proteger: imprimir, copiar texto e editar (com senha de dono).
- Achatar: anotações e campos preenchidos viram conteúdo fixo, salvo em arquivo novo.
- Janela abre em 1100×750, com tamanho mínimo de 800×600.

## 0.3.0

- Limite conhecido: uma edição de páginas é um marco no desfazer. Anotações feitas antes dela não se desfazem uma a uma; voltam juntas ao desfazer a edição de páginas. O desfazer guarda até 20 passos.
- Modo Organizar (⌥⌘O): grade de miniaturas com seleção múltipla (clique, ⌘-clique e ⇧-clique).
- Reordenar arrastando; apagar (⌘⌫), girar 90° para a esquerda (⌘[) e direita (⌘]), duplicar (⌘D).
- Extrair as páginas selecionadas para um PDF novo (⇧⌘E).
- Inserir páginas de outro PDF antes ou depois da seleção.
- Juntar PDFs: escolher arquivos, ordenar a lista e gerar um PDF só. O documento aberto não muda.
- Dividir por intervalos ("1-3, 5, 8-10"), a cada N páginas, ou um arquivo por capítulo do sumário. Os arquivos vão para a pasta escolhida.
- Remover páginas em branco (sem texto e quase sem tinta), com prévia das páginas antes de apagar.
- Todas as mudanças de páginas entram no ⌘Z e no ⇧⌘Z, marcam "•" e são salvas com ⌘S.

## 0.2.0 (em desenvolvimento)

- Destaque de texto selecionado em amarelo (padrão) ou em verde, rosa e azul (menu Anotar).
- Sublinhado do texto selecionado (⌥⌘U).
- Nota adesiva com texto (⌥⌘N), colocada no canto superior esquerdo da página atual. A posição não pode ser escolhida com o mouse ainda.
- Aba Notas na barra lateral: lista em ordem de leitura, clique leva à página e à anotação, e botão de lixeira apaga.
- Anotações salvas dentro do PDF como anotações padrão, visíveis no Preview.
- Salvar (⌘S) e Salvar como… (⇧⌘S). Marca "•" no nome do documento quando há alterações não salvas.
- Aviso ao fechar a janela ou sair (⌘Q) com alterações não salvas: Salvar, Descartar ou Cancelar.
- Desfazer (⌘Z) e refazer (⇧⌘Z) para criar e apagar anotações.

## 0.1.0 (em desenvolvimento)

- Abrir PDF por ⌘O ou arrastando o arquivo para a janela.
- Barra lateral recolhível com abas Páginas (miniaturas clicáveis, página atual destacada) e Sumário (índice do PDF; aviso quando não há sumário).
- Barra superior com nome do documento, botão para mostrar/ocultar a barra lateral e botão de busca.
- Busca (⌘F) com contador "1 de N", anterior/próximo e Esc para fechar; resultados destacados no documento.
- Barra inferior flutuante: página anterior/próxima, campo "N de total" editável, zoom −/+ com percentual e girar página (⌘R).
- Atalhos ⌘+ e ⌘− para zoom.
- Modo escuro seguindo o sistema.
- Menu Arquivo > Abrir recente, com a última página lida de cada documento (lógica em QuokaCore).
