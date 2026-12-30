# Política de assinatura de código (Code signing policy)

**Situação: o ROdin ainda não é assinado digitalmente.** Nenhum arquivo publicado até agora tem assinatura. Se alguém oferecer um "ROdin assinado", desconfie. Quando a assinatura começar, esta página dirá quem emite o certificado.

## O que será assinado

- `ROdin.exe` e `ROdin-Setup-x.y.z.exe`, compilados pelo GitHub Actions a partir do código deste repositório ([release.yml](.github/workflows/release.yml)).
- Os programas auxiliares (FFmpeg, ADB e outros) não vêm no ROdin e não serão assinados por ele. Cada um tem o próprio autor.

## Funções

| Função | Quem |
|---|---|
| Autor (altera o código) | [rennanbarb0sa](https://github.com/rennanbarb0sa) |
| Revisor (confere mudanças enviadas por outras pessoas) | [rennanbarb0sa](https://github.com/rennanbarb0sa) |
| Aprovador (autoriza cada assinatura) | [rennanbarb0sa](https://github.com/rennanbarb0sa) |

## Privacidade

O ROdin não tem telemetria. As conexões que ele faz, e como desligar as automáticas, estão em [Privacidade e conexões](README.md#privacidade-e-conexões).

## Como conferir um arquivo hoje

Baixe só em [Releases](../../releases). Cada arquivo tem ao lado um `.sha256.txt`. No PowerShell, `Get-FileHash .\ROdin-Setup-x.y.z.exe` deve mostrar o mesmo código.

## Achou um problema?

Abra uma [issue](../../issues) sem publicar detalhes de falhas de segurança e peça um contato.
