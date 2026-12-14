# Como publicar uma versão nova do ROdin

O GitHub monta tudo sozinho (ROdin.exe, instalador e ROdin.zip) numa máquina Windows dele.

1. Troque a versão no `Odin.ps1` (`$OdinVersion = '1.2.12'`) e escreva as novidades no topo do `NOVIDADES.txt` (`ROdin 1.2.12 (dd/mm/aaaa)` e uma linha `- ...` por novidade).
2. Envie os arquivos para o repositório (commit na `main`). Só isso: quando a versão do `Odin.ps1` é nova, o GitHub cria a tag `v1.2.12` e a Release sozinho.
3. Em uns 3 minutos a versão aparece em **Releases** com o `ROdin-Setup-1.2.12.exe` e o `ROdin.zip`. Acompanhe em **Actions > Publicar versão**.
4. Quem já tem o ROdin recebe o aviso de atualização sozinho (ele procura a versão marcada como *Latest*).

Se a versão do `Odin.ps1` não mudou, o workflow não publica nada (só confere). Para publicar por tag também funciona: a tag `v1.2.12` precisa bater com a versão do `Odin.ps1`.
