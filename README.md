<p align="center"><img src="docs/logo.png" width="96" alt="ROdin"></p>

<h1 align="center">ROdin</h1>
<p align="center"><b>Central gratuita do seu PC, celular Android e TV</b><br>
Monitoramento, limpeza, ajustes para jogos, conversão de arquivos e gravação de tela num programa só.<br>
Em português, sem anúncios, sem conta e sem coleta de dados.</p>

<p align="center">
  <a href="../../releases/latest"><img src="https://img.shields.io/github/v/release/rennanbarb0sa/Odin?label=vers%C3%A3o&color=2563eb" alt="Versão"></a>
  <a href="../../releases"><img src="https://img.shields.io/github/downloads/rennanbarb0sa/Odin/total?label=downloads&color=16a34a" alt="Downloads"></a>
  <img src="https://img.shields.io/badge/Windows-10%20%7C%2011-0078D4?logo=windows" alt="Windows 10 e 11">
  <a href="LICENSE"><img src="https://img.shields.io/badge/licen%C3%A7a-MIT-7c3aed" alt="Licença MIT"></a>
</p>

<p align="center"><a href="../../releases/latest"><b>⬇ Baixar para Windows 10 e 11</b></a></p>

<p align="center"><img src="docs/telas/painel.jpg" width="900" alt="Painel do ROdin, com os medidores do computador"></p>

## Por que o ROdin existe

Cuidar de um PC costuma pedir vários programas: um para as temperaturas, outro para limpar, outro para converter um vídeo, outro para gravar a tela. Muitos estão em inglês, mostram anúncios ou pedem uma conta. O ROdin junta essas tarefas num lugar só, em português. O código é aberto: qualquer pessoa pode ler o que ele faz.

## Instalar

1. Abra a [última versão](../../releases/latest) e baixe o **ROdin-Setup-x.y.z.exe**.
2. Abra o instalador. O Windows pode mostrar o aviso *"O Windows protegeu o computador"*, porque o ROdin ainda não tem assinatura digital. Veja [como conferir o arquivo](#o-aviso-do-windows) antes de continuar.
3. Pronto: o ROdin fica no menu Iniciar. As próximas versões chegam sozinhas.

Prefere sem instalar? Baixe o **ROdin.zip**, extraia e abra o **ROdin.exe**.

### O aviso do Windows

O aviso aparece em programas sem assinatura digital ou ainda pouco baixados. Ele não diz que o arquivo tem vírus, mas também não diz que é seguro. Para conferir se o seu arquivo é igual ao publicado aqui:

1. Abra o **PowerShell** na pasta do download e rode `Get-FileHash .\ROdin-Setup-x.y.z.exe`, com o número da sua versão.
2. Compare o resultado com o arquivo `.sha256.txt` da mesma [versão](../../releases/latest). Maiúsculas e minúsculas não fazem diferença.

Se for igual e você quiser continuar, clique em **Mais informações > Executar assim mesmo**. Os arquivos são montados pelo próprio GitHub a partir deste código, e o [passo a passo](.github/workflows/release.yml) é público.

## Telas

<table>
<tr>
<td width="50%"><a href="docs/telas/limpeza.jpg"><img src="docs/telas/limpeza.jpg" alt="Limpeza: mostra quanto libera antes de apagar"></a><br><sub>Limpeza: mostra quanto libera antes de apagar</sub></td>
<td width="50%"><a href="docs/telas/gravar.jpg"><img src="docs/telas/gravar.jpg" alt="Gravar tela: vídeo, GIF e figurinha"></a><br><sub>Gravar tela: vídeo, GIF e figurinha</sub></td>
</tr>
<tr>
<td width="50%"><a href="docs/telas/converter.jpg"><img src="docs/telas/converter.jpg" alt="Converter: vídeo, áudio, imagem e documentos"></a><br><sub>Converter: vídeo, áudio, imagem e documentos</sub></td>
<td width="50%"><a href="docs/telas/dispositivos.jpg"><img src="docs/telas/dispositivos.jpg" alt="Dispositivos Android: celular e TV"></a><br><sub>Dispositivos Android: celular e TV</sub></td>
</tr>
<tr>
<td width="50%"><a href="docs/telas/overlay.jpg"><img src="docs/telas/overlay.jpg" alt="Overlay: FPS e uso do PC por cima do jogo"></a><br><sub>Overlay: FPS e uso do PC por cima do jogo</sub></td>
<td width="50%"><a href="docs/telas/linha-do-tempo.jpg"><img src="docs/telas/linha-do-tempo.jpg" alt="Linha do tempo: o que mudou no PC e quando"></a><br><sub>Linha do tempo: o que mudou no PC e quando</sub></td>
</tr>
</table>

<sub>Imagens feitas num computador de teste, com nomes e aparelhos de exemplo.</sub>

## O que o ROdin faz

| Área | Recursos |
|---|---|
| **Início** | Painel com medidores, temperaturas, gráfico em tempo real e nota de saúde · Modo Partida · Overlay de FPS para jogos · Desempenho |
| **Meu PC** | Ficha do PC · Linha do tempo (ligou, desligou, telas azuis, drivers, atualizações e o que mudou antes de um problema) · Conta de luz (quanto o PC gasta em reais) · Limpeza · Central de jogos (capas, o que ajustar em cada jogo, FPS medido e tempo jogado) com Central Desfazer · Inicialização · Arquivos · Discos |
| **Mídia e documentos** | Converter (vídeo, áudio, imagem, H.264 até 720p para multimídia, cortar trechos com player) · PDF · Downloads (vídeos e músicas) · Gravar tela com webcam, som e Gravador rápido |
| **Programas** | Instalar e atualizar pelo winget · Desinstalador em lote · Remoção de bloatware |
| **Manutenção** | Drivers · Rede e internet (velocidade, diagnóstico) · Periféricos · Backup e formatação · Reparo e segurança |
| **Dispositivos Android** | Celular e TV pelo ADB: visão geral, backup, limpeza, fotos repetidas, apps sem uso, espelhar tela e controle remoto |
| **ROdin** | Visual de vidro (escuro, claro ou seguindo o Windows) · Central de avisos · Busca com Ctrl+K · Bandeja do Windows · Atualização automática conferida com SHA-256 |

## Requisitos

- Windows 10 (1809 ou mais novo) ou Windows 11, 64 bits.
- O programa só existe em português.
- Pede permissão de administrador ao abrir (precisa dela para limpar, otimizar e ler os sensores).
- Para temperaturas detalhadas, o próprio ROdin oferece instalar o leitor de sensores (LibreHardwareMonitor) e o driver PawnIO.

## O que ainda falta testar

O ROdin é feito por uma pessoa só. As funções de **tablet** e **TV Box** são novas e, por enquanto, só foram testadas com aparelhos simulados. Se você tem um deles, [conte como foi](../../issues), dando certo ou não.

Antes de limpar, formatar ou mudar ajustes, tenha uma cópia do que é importante para você.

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
| `github.com`, `dl.google.com`, `install.speedtest.net` | Baixar os programas auxiliares da tabela abaixo |
| winget e Windows Update | Instalar e atualizar programas e drivers |
| Site do vídeo que você colar | Baixar vídeos. Os cookies do navegador só são usados se você ligar essa opção |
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
