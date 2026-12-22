# ADR 0002: Provedores de assinatura (ChatGPT e Claude via Claude Code)

Status: revisto (Paulo, 2026-12-23) · ChatGPT por OAuth; Claude pelo Claude Code do usuário. Ver "Revisão" no fim.

Relacionado: QUOKA-UX-V07-003, seção 2B (P1 a P8)

## Contexto

O painel "Perguntar ao PDF" hoje usa três modos: Apple Intelligence no aparelho, Ollama neste Mac e chave de API própria. A spec pede que o usuário possa usar a própria assinatura: ChatGPT (login) e Claude (conexão via Claude Code). Isso cria dependência externa nova e exige tokens de acesso.

## Decisão proposta

1. O seletor de provedor (um clique) já usa os modos atuais. ChatGPT e Claude aparecem como "em breve".
2. Os cartões de estado de cada conta são apenas visuais. O botão "Conectar" fica desativado pela flag `RecursosIA.loginAssinatura = false` (QuokaCore/IA/RecursosIA.swift).
3. Tokens só no Keychain (`Chaveiro.swift`). Nunca em UserDefaults nem em texto simples.
4. Consentimento na primeira vez que o texto sai do Mac, por provedor.
5. Cada resposta mostra "Respondido por" e o aviso "saiu do Mac" quando couber.

## Verificações abertas (bloqueiam o login real)

| # | Verificação | Dono | Estado |
|---|---|---|---|
| 1 | Termos de uso da OpenAI permitem este uso (login de assinatura num app de terceiros) | Paulo, com fonte oficial | Não verificado |
| 2 | Termos de uso da Anthropic permitem conectar a assinatura via Claude Code num app de terceiros | Paulo, com fonte oficial | Não verificado |
| 3 | Entitlements: executar o CLI (Process) e abrir o navegador (NSWorkspace) com App Sandbox e Hardened Runtime | Desenvolvimento | Não verificado |
| 4 | Revisão de segurança dos tokens e do fluxo de login | Gandalf | Pendente |
| 5 | Aprovação do ADR | Paulo | Pendente |

## Riscos

- Termos de uso podem proibir o uso da assinatura fora do produto oficial. Se proibirem, a opção sai do roteiro.
- Mudança de API ou de CLI pode quebrar o login sem aviso.
- Tokens vazados dão acesso à conta do usuário. Mitigação: Keychain, sem log, sem envio a terceiros além do provedor escolhido.
- Sandbox pode bloquear o CLI ou o navegador. Precisa de teste no app empacotado.

## Opções consideradas

- A. Só chave de API própria (já existe). Sem risco de termos de assinatura, mas o usuário paga em separado.
- B. Login com assinatura via fluxo oficial, se os termos permitirem. Melhor experiência, depende dos termos.
- C. Ler tokens de outro app instalado. Rejeitado: viola a separação de credenciais e é frágil.

Recomendação: manter A ativa e seguir para B só depois das verificações 1 a 5.

## Consequências

- Até a aprovação, o código de login não é executado. Os cartões e o seletor ficam ligados.
- Ao aprovar, a flag muda para `true` e o fluxo entra em commit próprio com testes.

## Decisão final (2026-12-22)

Paulo aprovou usar assinatura e pediu provedores por SDK, como o LM Studio. A verificação dos termos mudou o caminho:

- Anthropic, na documentação oficial do Agent SDK (https://code.claude.com/docs/en/agent-sdk/overview): "Unless previously approved, Anthropic does not allow third party developers to offer claude.ai login or rate limits for their products, including agents built on the Claude Agent SDK. Use the API key authentication methods [...] instead." O login com assinatura do Claude fica **fora**.
- OpenAI: não achamos fluxo oficial de "Sign in with ChatGPT" para apps de terceiros (a página antiga redireciona para a doc do Codex CLI). Sem fonte oficial, o login com assinatura do ChatGPT fica **fora** até haver uma.

Provedores do painel de IA:

| Provedor | Onde roda | Autenticação |
|---|---|---|
| Apple Intelligence (macOS 26+) | no Mac | nenhuma |
| Ollama | no Mac (localhost) | nenhuma |
| LM Studio | no Mac, servidor compatível com OpenAI (`http://localhost:1234/v1`) | nenhuma |
| OpenAI (API) | nuvem | chave de API no Keychain |
| Anthropic (API) | nuvem | chave de API no Keychain |
| Compatível com OpenAI (URL própria) | qualquer | chave opcional no Keychain |

Regras: chamadas HTTP diretas com URLSession (sem SDK de terceiros, sem dependência nova); chave só no Keychain; consentimento por provedor na primeira vez que o texto sai do Mac; "Respondido por" em cada resposta. Os cartões de assinatura saem da interface. A flag `RecursosIA.loginAssinatura` é removida.

## Revisão (2026-12-23): assinaturas de volta, por caminhos diferentes

Paulo pediu "sign in with Claude and ChatGPT". Os dois entram, cada um pelo caminho que os termos permitem.

### Claude: o Quoka roda o Claude Code do próprio usuário

A Anthropic proíbe que um app de terceiros ofereça login do Claude.ai ou guarde credenciais da assinatura (https://code.claude.com/docs/en/legal-and-compliance):

- "Anthropic does not permit third-party developers to offer Claude.ai login into their own applications, or to route requests through Free, Pro, Max, or Ultra plan credentials on behalf of their users."
- "developers may not collect, store, or intermediate Claude.ai credentials or session tokens"

A mesma página abre uma exceção: "Nor does it prevent an end user from signing in to the unmodified Claude Code binary with their own Claude subscription". Ver também https://support.claude.com/en/articles/15036540-use-the-claude-agent-sdk-with-your-claude-plan.

Como o Quoka faz:

- Procura o `claude` instalado pelo usuário (`~/.local/bin`, `~/.claude/local`, `/opt/homebrew/bin`, `/usr/local/bin`). Não embute nem modifica o binário.
- O login acontece no Terminal com `claude auth login --claudeai`, pelo fluxo da Anthropic. O Quoka nunca vê senha nem token.
- O estado vem de `claude auth status --json` (campos `loggedIn` e `subscriptionType`).
- Cada pergunta roda `claude -p --output-format text --tools "" --no-session-persistence --strict-mcp-config --system-prompt …`, sem ferramentas e sem sessão salva, numa pasta temporária. O texto vai pela entrada padrão.
- `--bare` não serve: só aceita `ANTHROPIC_API_KEY`.
- O nome na interface é "Claude (sua assinatura)". O Quoka não usa "Claude Code" nem "Anthropic" no nome ou no logo do produto.

### ChatGPT: login OAuth com PKCE no navegador

É o mesmo fluxo que o Capy usa. O cliente é registrado de forma dinâmica (`dynamic_agent_client`) com o escopo `chatgpt.tokens.use.direct`. O retorno chega num servidor local em `127.0.0.1`, e as perguntas vão para a Responses API com `store: false`. Os tokens ficam só no Keychain (`sessao-chatgpt`), e Sair revoga o token de renovação.

Verificação ainda aberta: não achamos uma página da OpenAI que autorize por escrito esse uso por apps de terceiros. Se a OpenAI publicar uma restrição, a opção sai.

### Regras que continuam valendo

Consentimento por provedor na primeira vez que o texto sai do Mac. Os dois provedores contam como "sai do Mac". Nenhuma dependência nova.
