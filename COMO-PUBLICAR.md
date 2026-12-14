# Como publicar uma versão nova do ROdin

O GitHub monta tudo sozinho (ROdin.exe, instalador e ROdin.zip) numa máquina Windows dele.

1. Troque a versão no `Odin.ps1` (`$OdinVersion = '1.2.12'`) e escreva as novidades no topo do `NOVIDADES.txt` (`ROdin 1.2.12 (dd/mm/aaaa)` e uma linha `- ...` por novidade).
2. Envie os arquivos para o repositório (commit na `main`).
3. Crie a tag da versão: `git tag v1.2.12` e `git push origin v1.2.12`
   (ou pelo site: **Releases > Draft a new release > Choose a tag > v1.2.12 > Create new tag**, e publique; o workflow completa os arquivos).
4. Em uns 3 minutos a versão aparece em **Releases** com o `ROdin-Setup-1.2.12.exe` e o `ROdin.zip`. Acompanhe em **Actions > Publicar versão**.
5. Quem já tem o ROdin recebe o aviso de atualização sozinho (ele procura a versão marcada como *Latest*).

A tag precisa bater com a versão do `Odin.ps1`: se não bater, o workflow para e não publica nada.
