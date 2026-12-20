# show_toggle.ps1
# Imprime el toggle que reporta xcrg para cada red de dut_x.
# 1 = todos los bits con esa transicion; 0 = ningun bit.
# Uso: powershell -File show_toggle.ps1 <dir codeCoverageReport>

param([Parameter(Mandatory = $true)][string]$ReportDir)

$ErrorActionPreference = 'Stop'
$seen = @{}
foreach ($f in Get-ChildItem -Path $ReportDir -Filter 'mod*.html') {
  $t = (Get-Content -Raw -Path $f.FullName) -replace '<[^>]*>', ' ' -replace '&nbsp;', ' ' -replace '&#\d+;', ' ' -replace '\s+', ' '
  # con bind, xsim nombra el modulo dut_x_default
  if ($t -notmatch 'Module Summary of dut_x(_default)? ') { continue }
  foreach ($m in [regex]::Matches($t, 'All bits of (n_\w+) (\d+) (\d+)')) {
    $n = $m.Groups[1].Value
    if ($seen.ContainsKey($n)) { continue }   # el reporte repite la tabla por instancia
    $seen[$n] = $true
    Write-Output ('[XCRG]  {0}: toggle 0->1 = {1}, 1->0 = {2}' -f $n, $m.Groups[2].Value, $m.Groups[3].Value)
  }
}
