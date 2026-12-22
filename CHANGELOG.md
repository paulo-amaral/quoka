# Changelog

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
