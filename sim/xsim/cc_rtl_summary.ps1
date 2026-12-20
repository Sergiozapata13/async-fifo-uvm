# cc_rtl_summary.ps1
# Tabla de cobertura de codigo solo para los modulos de rtl\, leida del
# reporte HTML de xcrg (codeCoverageReport\mod*.html).
# El filtro es solo de reporte: xelab instrumenta todo el diseno y el reporte
# HTML completo de xcrg queda sin filtrar. No hay exclusiones.
# El total del RTL suma conteos cubiertos y totales; no promedia porcentajes.
# Uso: powershell -File cc_rtl_summary.ps1 <dir codeCoverageReport>

param([Parameter(Mandatory = $true)][string]$ReportDir)

$ErrorActionPreference = 'Stop'

function Get-Text([string]$path) {
  $t = Get-Content -Raw -Path $path
  $t = $t -replace '<[^>]*>', ' ' -replace '&nbsp;', ' ' -replace '&#\d+;', ' '
  return ($t -replace '\s+', ' ')
}

function Get-Pair([string]$text, [string]$pattern) {
  $m = [regex]::Match($text, $pattern)
  if ($m.Success) { return @([int]$m.Groups[1].Value, [int]$m.Groups[2].Value) }
  return @(0, 0)   # el modulo no tiene elementos de este tipo
}

$types = 'Statement', 'Branch', 'Condition', 'Toggle'
$rows = @()
foreach ($f in Get-ChildItem -Path $ReportDir -Filter 'mod*.html' | Where-Object { $_.Name -match '^mod\d+\.html$' }) {
  $t = Get-Text $f.FullName
  $def = [regex]::Match($t, 'Module definition in File : \d+ (\S+\.sv)')
  if (-not $def.Success -or $def.Groups[1].Value -notmatch '[\\/]rtl[\\/]') { continue }
  $name = [regex]::Match($t, 'Module Summary of (\S+)').Groups[1].Value
  $s = Get-Pair $t 'Statement Coverage Summary for Module : \S+ Total Lines Total Statements Covered Statements Uncovered Statements Statement Coverage Score \d+ (\d+) (\d+)'
  $b = Get-Pair $t 'Branch Coverage Summary for Module : \S+ Total Branches Covered Branches Uncovered Branches Branch Coverage Score (\d+) (\d+)'
  $c = Get-Pair $t 'Condition Coverage Summary for Module : \S+ Total Conditions Covered Conditions Uncovered Conditions Condition Coverage Score (\d+) (\d+)'
  $g = Get-Pair $t 'Toggle Coverage Summary for Module : \S+ .*? Total Bits (\d+) (\d+)'
  $rows += [pscustomobject]@{ Mod = $name; File = Split-Path $def.Groups[1].Value -Leaf
    Statement = $s; Branch = $b; Condition = $c; Toggle = $g }
}

if ($rows.Count -eq 0) { Write-Output "cc_rtl_summary: no hay modulos de rtl\ en $ReportDir"; exit 1 }

function Format-Cell($pair) {
  # $pair = (total, cubiertos)
  if ($pair[0] -eq 0) { return 'n/a (0/0)' }
  return ('{0,6:N2} % ({1}/{2})' -f (100.0 * $pair[1] / $pair[0]), $pair[1], $pair[0])
}

Write-Output '== Cobertura de codigo del RTL (45 corridas combinadas) =='
Write-Output '   Filtro solo de reporte: modulos de rtl\. El reporte completo de xcrg queda sin filtrar.'
Write-Output '   Total RTL = suma de cubiertos / suma de totales de los modulos (no promedio de %).'
Write-Output ('{0,-20} {1,-24} {2,-24} {3,-24} {4,-24}' -f 'modulo', 'statement', 'branch', 'condition', 'toggle (bits 0->1 y 1->0)')
$tot = @{}
foreach ($ty in $types) { $tot[$ty] = @(0, 0) }
foreach ($r in ($rows | Sort-Object Mod)) {
  Write-Output ('{0,-20} {1,-24} {2,-24} {3,-24} {4,-24}' -f $r.Mod, (Format-Cell $r.Statement), (Format-Cell $r.Branch), (Format-Cell $r.Condition), (Format-Cell $r.Toggle))
  foreach ($ty in $types) { $tot[$ty] = @(($tot[$ty][0] + $r.$ty[0]), ($tot[$ty][1] + $r.$ty[1])) }
}
Write-Output ('{0,-20} {1,-24} {2,-24} {3,-24} {4,-24}' -f 'TOTAL RTL', (Format-Cell $tot.Statement), (Format-Cell $tot.Branch), (Format-Cell $tot.Condition), (Format-Cell $tot.Toggle))
