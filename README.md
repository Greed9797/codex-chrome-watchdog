# Codex Chrome Watchdog

Um watchdog comunitário para macOS que mantém a integração de controle do
Chrome usada pelo Codex/ChatGPT saudável quando o problema é manifesto nativo,
sidecar, instalação incompleta ou extensão desabilitada.

> Este projeto não é oficial nem afiliado à OpenAI. Ele não substitui o
> Codex, o ChatGPT, o Chrome ou qualquer componente distribuído por eles.

## Para que serve

O controle do Chrome depende de várias peças locais: extensão, host nativo,
manifesto Native Messaging, sidecar, Node distribuído e arquivos do plugin.
Uma atualização interrompida ou uma instalação parcialmente antiga pode deixar
a página visível, mas impedir cliques, digitação, navegação ou salvamento.

Este watchdog:

- inicia no login do usuário com um `LaunchAgent` do macOS;
- verifica a cada 30 segundos se o Chrome está em execução e se a extensão está
  instalada e habilitada;
- valida o manifesto `com.openai.codexextension`, o sidecar e os binários do
  pacote local;
- usa o `installManifest.mjs` já instalado pelo plugin para reparar a
  integração;
- limita reparos automáticos a três tentativas por hora;
- registra estado e logs privados em `~/.codex`;
- nunca fecha o Chrome, apaga perfis/cookies ou altera páginas e campanhas.

## O que ele não resolve

O watchdog não corrige todos os erros que parecem “controle indisponível”. Em
particular, ele não corrige:

- `Error creating chat — Conversation ... is not being streamed`;
- uma conversa do Codex que ficou presa no servidor;
- erro JavaScript da página ou do site;
- queda de rede, indisponibilidade do serviço ou sessão expirada;
- políticas corporativas que bloqueiam extensões ou Native Messaging.

Quando aparecer um erro de streaming da conversa, abra uma conversa nova do
Codex e recarregue a extensão, se necessário. Não reutilize o ID da conversa
que ficou preso.

## Requisitos

- macOS com `zsh` e `launchd`;
- ChatGPT/Codex instalado no caminho padrão `/Applications/ChatGPT.app`, ou
  o caminho configurado por `CODEX_APP_ROOT`;
- plugin Chrome do Codex instalado em `~/.codex/plugins/cache/.../chrome/latest`;
- `jq` disponível no `PATH` (por exemplo, `brew install jq`);
- Chrome instalado e a extensão autorizada pelo usuário.

O projeto não baixa binários, não instala uma extensão e não inicia o host
nativo manualmente. Ele somente usa os arquivos oficiais já presentes na
máquina.

## Instalação rápida

Clone o repositório e execute o instalador na sua conta de usuário:

```bash
git clone https://github.com/Greed9797/codex-chrome-watchdog.git
cd codex-chrome-watchdog
brew install jq                 # se o jq ainda não estiver instalado
./macos/install.sh
./macos/diagnose.sh
```

O instalador:

1. copia o guard para `~/.codex/bin`;
2. gera um `LaunchAgent` com o caminho do usuário atual;
3. valida o plist;
4. habilita e inicia o serviço no domínio `gui/<UID>`.

Para remover o serviço sem apagar os logs e o estado de diagnóstico:

```bash
./macos/uninstall.sh
```

Depois de instalar, o serviço sobe automaticamente quando o usuário entra no
macOS. Esse é o mecanismo correto para um processo que precisa acessar a
sessão gráfica do Chrome; ele não roda antes da tela de login.

## Diagnóstico

```bash
./macos/diagnose.sh
launchctl print gui/$(id -u)/com.openai.codex-chrome-guard
```

Arquivos locais:

| Item | Caminho |
| --- | --- |
| Script instalado | `~/.codex/bin/codex-chrome-guard.sh` |
| LaunchAgent | `~/Library/LaunchAgents/com.openai.codex-chrome-guard.plist` |
| Log principal | `~/.codex/chrome-native-host-guard-logs/guard.log` |
| Saída do launchd | `~/.codex/chrome-native-host-guard-logs/launchd.out.log` |
| Erros do launchd | `~/.codex/chrome-native-host-guard-logs/launchd.err.log` |
| Estado | `~/.codex/chrome-native-host-guard.state.json` |

Status comuns no log:

- `healthy`: todas as verificações passaram;
- `chrome-not-running`: o Chrome não está aberto;
- `extension-not-ready`: extensão ausente ou desabilitada;
- `host-config-invalid`: manifesto, sidecar ou binários inconsistentes;
- `repair-incomplete`: o reparo oficial não conseguiu deixar tudo saudável;
- `repair-throttled`: o limite de três reparos na hora foi atingido.

## Como a reparação funciona

O guard valida os caminhos do pacote e os valores do manifesto. Se encontrar
uma inconsistência, chama o instalador oficial do plugin usando o Node e o
`node_repl` distribuídos no aplicativo. Após a instalação, solicita o
encerramento gracioso dos processos nativos que usam o binário específico para
que o Native Messaging os recrie quando necessário.

Ele não executa o host nativo como um daemon independente. Isso é importante:
o Native Messaging precisa ser iniciado pelo Chrome com a extensão correta.

## Portabilidade

O script usa `HOME` e não fixa o nome do usuário. Também aceita estes overrides
para instalações diferentes:

```bash
CODEX_APP_ROOT="/Applications/ChatGPT.app" ./macos/install.sh
CODEX_PLUGIN_ROOT="$HOME/.codex/plugins/cache/openai-bundled/chrome/latest" ./macos/install.sh
```

O pacote publicado contém a implementação validada para macOS. O arquivo
[`docs/windows-prompt.md`](docs/windows-prompt.md) descreve a adaptação para
Windows, mas não afirma suporte Windows testado por este repositório.

## Verificação local do projeto

```bash
./macos/tests/test-static.sh
```

O teste verifica sintaxe do zsh, validade do template plist e ausência de
caminhos privados ou padrões comuns de segredo no código publicado.

## Privacidade

Os logs e o estado ficam somente na máquina do usuário, com `umask 077`. Não há
telemetria, servidor remoto, upload de arquivos ou leitura de cookies. Antes de
compartilhar um log para suporte, remova caminhos de usuário, IDs de sessão e
dados das contas do Chrome.

## Licença

MIT. Consulte [`LICENSE`](LICENSE).
