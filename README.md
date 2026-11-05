<p align="center"><img src="docs/logo.png" width="96" alt="Odin"></p>

<h1 align="center">Odin</h1>
<p align="center"><b>Central gratuita do seu PC, celular Android e TV</b><br>
Monitoramento, limpeza, otimização para jogos, programas, internet e muito mais. Em português, sem anúncios e sem coleta de dados.</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/rennanbarb0sa/Odin?label=vers%C3%A3o&color=2563eb" alt="Versão"></a>
  <a href="../../releases"><img src="https://img.shields.io/github/downloads/rennanbarb0sa/Odin/total?label=downloads&color=16a34a" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows" alt="Windows 10 e 11">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licen%C3%A7a-MIT-7c3aed" alt="Licença MIT"></a>
</p>

<p align="center"><a href="../../releases/latest"><b>⬇ Baixar a versão mais recente</b></a></p>

## Telas

| Painel | Modo Partida |
|---|---|
| ![Painel](docs/painel.png) | ![Modo Partida](docs/partida.png) |
| **Teste de velocidade** | **Odin Mobile** |
| ![Teste de velocidade](docs/velocidade.png) | ![Odin Mobile](docs/mobile.png) |

## O que o Odin faz

| Área | Recursos |
|---|---|
| **Início** | Painel com medidores de CPU, GPU, RAM e temperatura · Modo Partida (fecha programas, energia máxima, overlay; liga sozinho quando o jogo abre) · Desempenho (sessões gravadas, benchmark, latência) |
| **Meu PC** | Hardware e dicas (XMP/EXPO, dual channel, Hz do monitor, bateria do notebook) · Limpeza · Otimizar (Gamer) com nível de risco e Central Desfazer · Inicialização · Mapa do disco e duplicados |
| **Programas** | Instalação/atualização pelo winget com ícones e kits prontos (Gamer, Pós-formatação, Streamer) · Desinstalador em lote · Remoção de bloatware · Backup para formatar |
| **Manutenção** | DISM, SFC, chkdsk, pontos de restauração · Teste de velocidade com velocímetro · Monitor do provedor com relatório · Diagnóstico de rede · Drivers e aviso de driver NVIDIA · Teste de periféricos |
| **Dispositivos** | **Odin Mobile**: diagnóstico e histórico da bateria, limpeza, apps menos usados, bloatware, arquivos, backup de apps · **Odin TV**: controle remoto, diagnóstico, limpeza, debloat e loja de apps |
| **Automação** | Bandeja do Windows, alertas de temperatura, manutenção semanal, atualização automática |

## Como instalar

1. Baixe o **Odin-Setup.exe** em [Releases](../../releases/latest) e execute.
2. O Windows pode mostrar **"O Windows protegeu o computador"** (SmartScreen). Isso acontece com programas gratuitos sem assinatura digital paga. Clique em **Mais informações → Executar assim mesmo**.
3. Na primeira abertura, o Odin pede permissão de administrador (ele altera configurações do Windows) e mostra a tela de boas-vindas.

**Versão portátil:** baixe o `Odin.zip`, extraia a pasta inteira e abra `Iniciar Odin.bat`.

### Requisitos
- Windows 10 (1809 ou mais novo) ou Windows 11, 64 bits
- Para celular e TV: depuração USB/ADB ativada no aparelho (o Odin baixa o ADB oficial do Google)

## Perguntas frequentes

**O antivírus reclamou. É vírus?**
Não. O Odin é um script PowerShell aberto: todo o código está neste repositório para quem quiser conferir. Alguns antivírus desconfiam de ferramentas que mexem no sistema.

**Dá para desfazer as otimizações?**
Sim. Em **Otimizar (Gamer)**, cada ajuste tem o botão Desfazer, e **Desfazer tudo** volta aos valores originais. Recomendamos criar um ponto de restauração antes (o Odin oferece isso na primeira abertura).

**O Odin coleta meus dados?**
Não. Ele só acessa a internet para: teste de velocidade (Cloudflare ou Ookla), ícones dos programas, verificação de driver NVIDIA, download do ADB e procura de atualizações no GitHub.

**Onde ficam as configurações?**
Em `C:\ProgramData\Odin` (ajustes, histórico, sessões e log).

## Aviso
Use por sua conta. O Odin altera configurações do Windows e de aparelhos Android; crie um ponto de restauração antes de mudanças grandes.

## Problemas e sugestões
Em **Configurações → Reportar problema**, o Odin junta o log e abre uma issue aqui já preenchida. Sugestões também são bem-vindas em [Issues](../../issues).

## Créditos
Inspirado no [HUB Pro](https://github.com/mestresdainformatica/HUB-Pro), do canal Mestres da Informática.

## Licença
[MIT](LICENSE)
