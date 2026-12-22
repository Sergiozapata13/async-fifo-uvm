# make_playground.ps1
# Genera los archivos para EDA Playground a partir del codigo del repo:
#   design.sv    los 5 modulos de rtl\
#   testbench.sv interfaces, SVA, bind, fifo_pkg (con sus include) y tb_top
#   run.bash     copia de sim\xcelium\run.bash
# No hay que editar los archivos generados: se cambia el repo y se regenera.
# Uso (desde cualquier carpeta):
#   powershell -ExecutionPolicy Bypass -File sim\xcelium\make_playground.ps1

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$out  = Join-Path $root 'sim\out\playground'
New-Item -ItemType Directory -Force $out | Out-Null

function Expand-Source([string]$rel) {
  $path = Join-Path $root $rel
  $res  = @("// ===== $($rel -replace '\\','/') =====")
  foreach ($line in ([IO.File]::ReadAllText($path) -split "\r?\n")) {
    # Los include de fifo_pkg son relativos a tb\; uvm_macros.svh queda como esta
    if ($line -match '^\s*`include\s+"([^"]+\.sv)"') {
      $res += Expand-Source (Join-Path 'tb' ($Matches[1] -replace '/', '\'))
    } else { $res += $line }
  }
  return $res
}

function Write-Bundle([string]$name, [string[]]$files) {
  $lines = @("// Generado por sim/xcelium/make_playground.ps1. No editar.")
  # Xcelium no aplica -timescale a los package: sin esta linea, fifo_pkg queda
  # en 1ns/1ns y los literales 1ps se redondean a 0
  $lines += '`timescale 1ns/1ps'
  foreach ($f in $files) { $lines += Expand-Source $f }
  $text = ($lines -join "`n") + "`n"
  [IO.File]::WriteAllText((Join-Path $out $name), $text, (New-Object Text.UTF8Encoding $false))
  Write-Output ("{0}: {1} caracteres" -f $name, $text.Length)
}

Write-Bundle 'design.sv' @('rtl\sync_2ff.sv', 'rtl\fifo_mem.sv', 'rtl\wptr_full.sv',
  'rtl\rptr_empty.sv', 'rtl\async_fifo.sv')
Write-Bundle 'testbench.sv' @('tb\if\fifo_wr_if.sv', 'tb\if\fifo_rd_if.sv',
  'sva\async_fifo_sva.sv', 'sva\bind_async_fifo.sv', 'tb\fifo_pkg.sv', 'tb\tb_top.sv')

$run = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'run.bash')) -replace "`r`n", "`n"
[IO.File]::WriteAllText((Join-Path $out 'run.bash'), $run, (New-Object Text.UTF8Encoding $false))
Write-Output "Listo: $out"
