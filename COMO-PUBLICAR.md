# Como publicar o Odin no GitHub (passo a passo)

Tudo pelo navegador, sem precisar instalar o Git.

## 1. Preparar os arquivos (5 min)
1. Extraia o `Odin-GitHub.zip` numa pasta, por exemplo `Documentos\Odin-GitHub`.
2. Seu usuário (`rennanbarb0sa`) já está configurado no `Odin.ps1`, no `README.md` e no instalador.
3. Os 4 prints já estão na pasta `docs` (pode trocar quando quiser, mantendo os nomes).

## 2. Criar a conta e o repositório (3 min)
1. Entre em https://github.com e crie a conta (ou faça login).
2. No canto superior direito, clique em **+ > New repository**.
3. Preencha:
   - **Repository name:** `Odin`
   - **Description:** `Central gratuita do seu PC, celular Android e TV`
   - Marque **Public**
   - **Não** marque "Add a README", ".gitignore" nem "license" (você já tem os seus).
4. Clique em **Create repository**.

## 3. Enviar os arquivos (3 min)
1. Na página do repositório vazio, clique no link **uploading an existing file**.
2. Abra a pasta `Odin-GitHub` no Explorador, selecione **tudo** (Ctrl+A, inclusive as pastas `docs` e `instalador`) e arraste para a página.
   - O `.gitignore` é um arquivo oculto: se ele não aparecer, ative em Explorador > Exibir > Mostrar > Itens ocultos.
3. Espere terminar o upload, escreva em **Commit changes**: `Odin 1.0.0` e clique em **Commit changes**.
4. Pronto: a página do repositório já mostra o README com o logo.

## 4. Gerar o instalador (5 min)
1. Instale o Inno Setup pelo PowerShell:
   `winget install --id JRSoftware.InnoSetup -e`
   (ou baixe em https://jrsoftware.org/isdl.php)
2. Abra `instalador\odin-setup.iss` (duplo clique abre no Inno Setup).
3. Menu **Build > Compile** (ou Ctrl+F9).
4. O arquivo `Odin-Setup-1.0.0.exe` aparece em `instalador\Output`. Teste instalar e desinstalar.

## 5. Gerar a versão portátil (1 min)
1. Na pasta `Odin-GitHub`, selecione `Odin.ps1`, `Iniciar Odin.bat`, `odin.ico` e `LICENSE`.
2. Botão direito > **Compactar para arquivo ZIP** (ou Enviar para > Pasta compactada).
3. Renomeie para `Odin.zip`.
   - Importante: a atualização automática do Odin baixa este `.zip`, então mantenha o `Odin.ps1` direto dentro dele (sem pasta no meio).

## 6. Criar a Release (3 min)
1. No repositório, na coluna da direita, clique em **Releases > Create a new release** (ou **Draft a new release**).
2. **Choose a tag:** digite `v1.0.0` e clique em **Create new tag: v1.0.0 on publish**.
3. **Release title:** `Odin 1.0.0`
4. **Descrição:** cole o texto abaixo.
5. Arraste para "Attach binaries" os arquivos `Odin-Setup-1.0.0.exe` e `Odin.zip`.
6. Se for a fase de testes com amigos, marque **Set as a pre-release** (e use a tag `v1.0.0-beta`). Para a oficial, deixe **Set as the latest release** marcado.
7. Clique em **Publish release**.

Texto para a descrição da Release:

```
Primeira versão do Odin! 🎉

**Baixe o Odin-Setup-1.0.0.exe** (instalador) ou o **Odin.zip** (portátil: extraia e abra o Iniciar Odin.bat).

Novidades:
- Painel com medidores, gráfico em tempo real e nota de saúde
- Modo Partida (liga sozinho quando o jogo abre), overlay e benchmark
- Limpeza, otimizações para jogos com botão Desfazer, desinstalador e kits de programas
- Teste de velocidade, monitor do provedor com relatório e diagnóstico de rede
- Odin Mobile e Odin TV (via ADB): diagnóstico, limpeza, bloatware, arquivos e controle remoto
- Bandeja do Windows, alertas de temperatura, manutenção semanal e atualização automática

O Windows pode mostrar "O Windows protegeu o computador": clique em Mais informações > Executar assim mesmo.
```

## 7. Deixar o repositório caprichado (2 min)
1. Na página inicial do repositório, clique na engrenagem ⚙ ao lado de **About**.
2. Em **Topics**, adicione: `windows` `powershell` `gamer` `otimizacao` `android` `adb` `android-tv` `speedtest` `portugues`
3. Opcional: envie o `Odin-Setup-1.0.0.exe` para https://www.virustotal.com e cole o link do resultado no README.

## 8. Próximas versões
1. Troque a versão em `Odin.ps1` (`$OdinVersion = '1.0.1'`) e em `instalador\odin-setup.iss` (`MyAppVersion`).
2. Anote as mudanças no `CHANGELOG.md`.
3. Envie os arquivos alterados (Add file > Upload files, substituindo).
4. Gere o instalador e o `Odin.zip` de novo e crie uma Release com a tag nova (`v1.0.1`).
5. Quem já tem o Odin recebe o aviso de atualização em até 1 dia.
