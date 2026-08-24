# Windows — prompt de adaptação

Este repositório publica e valida a implementação macOS. O texto abaixo é um
brief para um agente Codex executar a adaptação nativa no Windows; ele não é uma
implementação Windows testada por este projeto.

```text
Configure um watchdog permanente para o host nativo do Codex/ChatGPT Chrome no
Windows 10/11.

Objetivo: evitar perda de controle de cliques, navegação e salvamento causada
por manifesto antigo, sidecar ausente, extensão desabilitada ou host travado.

Requisitos:

1. Detecte dinamicamente o usuário, %USERPROFILE%\\.codex, arquitetura x64/arm64,
   instalação do ChatGPT/Codex, plugin Chrome em chrome\\latest, node
   distribuído, node_repl, browser-client, codex CLI, extension host e
   extension-ids.json.
2. Crie %USERPROFILE%\\.codex\\bin\\codex-chrome-guard.ps1.
3. Registre a tarefa Codex Chrome Guard no Task Scheduler para iniciar no logon,
   com privilégios limitados e reinício automático em caso de falha.
4. A cada 30 segundos valide Chrome em execução, extensão instalada/habilitada,
   HKCU\\Software\\Google\\Chrome\\NativeMessagingHosts\\com.openai.codexextension,
   o manifesto apontado pelo registro, extension-host-config.json e binários.
5. Leia os IDs oficiais de extension-ids.json; nunca fixe IDs no código.
6. Para reparar, use o installManifest.mjs oficial e o node distribuído pelo
   ChatGPT/Codex. Atualize HKCU com escrita segura e nunca inicie o host fora
   do Native Messaging.
7. Limite reparos a três por hora, use arquivos temporários e substituição
   atômica, mantenha logs em %USERPROFILE%\\.codex\\chrome-native-host-guard-logs.
8. Nunca feche Chrome, apague perfis/cookies/sessões ou altere páginas e
   campanhas.
9. Diferencie falha do host, erro JavaScript da página e erro de streaming da
   conversa do Codex.
10. Teste sintaxe PowerShell, tarefa registrada/em execução, manifesto,
    reinício pelo Task Scheduler e reparo de um sidecar inválido. Restaure o
    estado saudável ao final.
```

Antes de usar em produção, revise o script com a política de segurança da
empresa e valide em uma máquina de teste.
