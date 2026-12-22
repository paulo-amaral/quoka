# ADR 0002: Provedores de assinatura (ChatGPT e Claude via Claude Code)

Status: aceito com mudança (Paulo, 2026-12-22) · login com assinatura descartado; provedores por chave de API e locais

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
