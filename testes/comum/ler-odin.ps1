# Usado pelos testes: devolve o código do Odin.ps1 com as partes (modulos) no lugar em que são carregadas.
function Get-TextoOdin([string]$Raiz) {
    $t = [IO.File]::ReadAllText((Join-Path $Raiz 'Odin.ps1'))
    foreach ($p in @(Get-PartesOdin $t)) {
        $linha = ". (Join-Path `$OdinDir 'modulos\$p.ps1')"; $i = $t.IndexOf($linha)
        if ($i -lt 0) { throw "A parte $p não é carregada pelo Odin.ps1" }
        $t = $t.Substring(0, $i) + [IO.File]::ReadAllText((Join-Path (Join-Path $Raiz 'modulos') "$p.ps1")).TrimEnd() + $t.Substring($i + $linha.Length)
    }
    $t
}
function Get-PartesOdin([string]$Texto) {
    $m = [regex]::Match($Texto, '(?s)\$script:Partes = @\((.*?)\)'); if (-not $m.Success) { throw 'Não achei a lista de partes no Odin.ps1' }
    foreach ($x in [regex]::Matches($m.Groups[1].Value, "'(\w+)'")) { $x.Groups[1].Value }
}
