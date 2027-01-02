<p align="center"><img src="docs/logo.png" width="96" alt="ROdin"></p>

<h1 align="center">ROdin</h1>
<p align="center"><b>Central gratuita do seu PC, celular Android e TV</b><br>
Monitoramento, limpeza, otimização para jogos, conversão de arquivos, gravação de tela e muito mais. Em português, sem anúncios e sem coleta de dados.</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/rennanbarb0sa/Odin?label=vers%C3%A3o&color=2563eb" alt="Versão"></a>
  <a href="../../releases"><img src="https://img.shields.io/github/downloads/rennanbarb0sa/Odin/total?label=downloads&color=16a34a" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows" alt="Windows 10 e 11">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licen%C3%A7a-MIT-7c3aed" alt="Licença MIT"></a>
</p>

<p align="center"><a href="../../releases/latest"><b>⬇ Baixar a versão mais recente</b></a></p>

## Instalar

1. Abra a [última versão](../../releases/latest) e baixe o **ROdin-Setup-x.y.z.exe**.
2. Abra o instalador. Se o Windows mostrar *"O Windows protegeu o computador"*, clique em **Mais informações > Executar assim mesmo** (o programa ainda não tem assinatura digital).
3. Pronto: o ROdin fica no menu Iniciar. As próximas versões chegam sozinhas.

Prefere sem instalar? Baixe o **ROdin.zip**, extraia e abra o **ROdin.exe**.

## O que o ROdin faz

| Área | Recursos |
|---|---|
| **Início** | Painel com medidores, temperaturas, gráfico em tempo real e nota de saúde · Modo Partida · Overlay de FPS para jogos · Desempenho |
| **Meu PC** | Ficha do PC · Linha do tempo (ligou, desligou, telas azuis, drivers, atualizações e o que mudou antes de um problema) · Conta de luz (quanto o PC gasta em reais) · Limpeza · Central de jogos (capas, o que ajustar em cada jogo, FPS medido e tempo jogado) com Central Desfazer · Inicialização · Arquivos · Discos |
| **Mídia e documentos** | Converter (vídeo, áudio e imagem em mais de 50 formatos, H.264 até 720p para multimídia, cortar trechos com player) · Documentos (Word, planilhas, apresentações e PDF, com ferramentas de PDF) · Downloads (vídeos, músicas e torrents, com navegador para marcar vários e baixar de uma vez) · Gravar tela com webcam, som e Gravador rápido |
| **Programas** | Instalar e atualizar pelo winget · Desinstalador em lote · Remoção de bloatware |
| **Manutenção** | Drivers · Rede e internet (velocidade, diagnóstico) · Periféricos · Backup e formatação · Reparo e segurança |
| **Dispositivos Android** | Celular e TV pelo ADB: visão geral, backup, limpeza, fotos repetidas, apps sem uso, espelhar tela e controle remoto |
| **ROdin** | Visual de vidro (escuro, claro ou seguindo o Windows) · Central de avisos · Busca com Ctrl+K · Bandeja do Windows · Atualização automática conferida com SHA-256 |

## Requisitos

- Windows 10 (1809 ou mais novo) ou Windows 11, 64 bits.
- Pede permissão de administrador ao abrir (precisa dela para limpar, otimizar e ler os sensores).
- Para temperaturas detalhadas, o próprio ROdin oferece instalar o leitor de sensores (LibreHardwareMonitor) e o driver PawnIO.

## Se o ROdin não abrir

Depois de duas falhas seguidas, aparece o **modo seguro**: tentar de novo, voltar para a versão anterior, restaurar as configurações de fábrica ou abrir a pasta do log. Para abrir na hora, execute `ROdin.exe -Seguro` na pasta do programa.

## Desinstalar

Use **Configurações do Windows > Aplicativos**. O desinstalador pergunta se quer apagar também os dados e remove as tarefas agendadas, os atalhos e as exceções do antivírus que o ROdin criou. Os ajustes feitos no Windows continuam: desfaça antes em **Otimizar > Central Desfazer**, se quiser.

## Privacidade e conexões

O ROdin não tem servidor próprio, conta, anúncio nem telemetria: nada sobre você ou o seu PC é enviado para o autor. A exceção é se você clicar em relatar um problema: o navegador abre com o texto pronto, e você lê antes de enviar. Os dados do ROdin (configurações, histórico) ficam no seu computador, em `C:\ProgramData\Odin` e `%APPDATA%\Odin`. No modo portátil, ficam no pendrive.

Algumas funções precisam da internet. Como em qualquer site, o serviço acessado vê o seu endereço IP.

**Sem você pedir**

| Conexão | Para quê | Como evitar |
|---|---|---|
| `api.github.com` e `github.com` | Ver se há versão nova do ROdin (ao abrir e a cada hora com ele rodando) | Desligar a busca automática em Configurações |
| `nvidia.com` e `gfwsl.geforce.com` | Ver se há driver novo. Envia só o modelo da placa (uma vez por dia, só com placa NVIDIA) | Desmarcar "Verificar driver novo da NVIDIA uma vez por dia" em Configurações |
| `1.1.1.1` (Cloudflare) | Ping mostrado no Painel e no Overlay | Painel: desligar em Configurações > Internet e privacidade. Overlay: só mede com ele aberto |
| `google.com/s2/favicons` | Ícones da lista de programas para instalar. Baixa uma vez e guarda. A lista é fixa, não é a dos seus programas | Desligar em Configurações > Internet e privacidade |

**Quando você usa a função**

| Conexão | Para quê |
|---|---|
| `play.google.com` e `play-lh.googleusercontent.com` | Nome e ícone dos apps do celular e da TV conectados. Envia o nome do pacote de cada app mostrado (uma vez por app) |
| `speed.cloudflare.com` | Teste de velocidade |
| Servidores da Ookla | Teste de velocidade, se você escolher o Speedtest e aceitar os termos deles |
| Amazon Web Services (São Paulo, EUA, Frankfurt) | Medir a latência até regiões de servidores de jogos |
| `8.8.8.8`, `9.9.9.9`, OpenDNS | Diagnóstico de rede e comparação de DNS |
| `github.com`, `dl.google.com`, `install.speedtest.net`, `api.nuget.org` | Baixar os programas auxiliares da tabela abaixo |
| winget e Windows Update | Instalar e atualizar programas e drivers |
| Site do vídeo que você colar | Baixar vídeos. Os cookies do navegador só são usados se você ligar essa opção |
| Sites que você abrir no Navegador de Downloads | O navegador usa o WebView2, da Microsoft, que confere endereços perigosos com o SmartScreen. Contas e histórico ficam só no PC, e os cookies de um site só vão para o download daquele site, quando ele não baixa sem conta |
| Outros participantes do torrent, trackers do torrent e `router.bittorrent.com` | Baixar por torrent. Todos os participantes veem o seu endereço IP. Um torrent que ficou pela metade continua quando você abre Downloads |
| Sites dos fabricantes e Google | Abrem no navegador quando você clica em um link ou em pesquisar |

O ROdin também conversa com aparelhos da **sua rede local** (celular e TV pelo ADB, porta 5555 e a da Depuração por Wi-Fi).

## Segurança

- Os programas auxiliares são baixados da fonte oficial e conferidos antes de usar (hash SHA-256 ou SHA-1 publicado pela fonte, ou assinatura digital). O que não bate é apagado.
- A pasta de dados só pode ser alterada por administradores, e o ROdin não executa programas de pastas que um programa comum consegue trocar.
- A atualização do ROdin só é instalada se for igual à publicada aqui (SHA-256). Um pacote diferente, escolhido à mão, gera um alerta.
- No backup para formatar, as senhas do Wi-Fi e a chave do Windows vão num arquivo cifrado (AES-256) com a senha que você criar.

Achou uma falha de segurança? Abra uma [issue](../../issues) sem publicar os detalhes e peça um contato.

## Programas auxiliares

Não vêm dentro do ROdin: são baixados só quando você precisa. Cada um tem o próprio autor e a própria licença.

| Programa | Usado para | Licença |
|---|---|---|
| [FFmpeg](https://ffmpeg.org) ([compilação BtbN](https://github.com/BtbN/FFmpeg-Builds)) | Vídeo, áudio e gravação de tela | GPL |
| [yt-dlp](https://github.com/yt-dlp/yt-dlp) | Baixar vídeos | Unlicense |
| [Deno](https://github.com/denoland/deno) | Usado pelo yt-dlp | MIT |
| [aria2](https://github.com/aria2/aria2) | Modo turbo dos downloads e torrents (roda sem administrador) | GPL-2.0 |
| [Android platform-tools (ADB)](https://developer.android.com/tools/releases/platform-tools) | Celular e TV | Termos do Android SDK, do Google |
| [scrcpy](https://github.com/Genymobile/scrcpy) | Ver a tela do celular | Apache-2.0 |
| [WebView2](https://developer.microsoft.com/microsoft-edge/webview2/) | Navegador da página Downloads | Licença da Microsoft (BSD) |
| [PresentMon](https://github.com/GameTechDev/PresentMon) | Medir o FPS | MIT |
| [LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor) | Temperaturas e sensores | MPL-2.0 |
| [PawnIO](https://github.com/namazso/PawnIO) | Driver usado pelo leitor de sensores | GPL-2.0 |
| [Speedtest CLI](https://www.speedtest.net/apps/cli) | Teste de velocidade da Ookla (opcional) | Proprietária: só uso pessoal e não comercial |
| [ImageMagick](https://imagemagick.org) | Imagens | ImageMagick License |
| [LibreOffice](https://www.libreoffice.org) | Documentos | MPL-2.0 |
| [qpdf](https://github.com/qpdf/qpdf) | PDF | Apache-2.0 |
| [Ghostscript](https://www.ghostscript.com) | Comprimir PDF | AGPL-3.0 |
| [Tesseract](https://github.com/tesseract-ocr/tesseract) | OCR | Apache-2.0 |

## Novidades

Veja o [histórico de versões](CHANGELOG.md).

## Licença

[MIT](LICENSE). Feito por Rennan.
