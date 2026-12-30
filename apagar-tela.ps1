param([int]$Segundos = 30)
# Apaga o monitor depois de uma contagem regressiva e o mantem apagado. Ctrl+C cancela.
# Enquanto voce esta fora, o tempo de desligar a tela vai para 1 minuto (para o proprio
# Windows "assumir" a tela desligada). Quando voce volta, os tempos originais sao restaurados.
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class Tela {
  [DllImport("user32.dll")] static extern IntPtr PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  [StructLayout(LayoutKind.Sequential)] struct LI { public uint cb; public uint t; }
  [DllImport("user32.dll")] static extern bool GetLastInputInfo(ref LI l);
  public static void Apagar() { PostMessage((IntPtr)0xFFFF, 0x0112, (IntPtr)0xF170, (IntPtr)2); }
  public static double Ocioso() { var l = new LI(); l.cb = 8; GetLastInputInfo(ref l); return (unchecked((uint)Environment.TickCount - l.t)) / 1000.0; }
}
'@
$guardado = Join-Path $PSScriptRoot 'tempos-tela-originais.txt'
$registro = Join-Path $PSScriptRoot 'acendimentos-tela.txt'

function Get-TemposTela {
  $q = powercfg /q SCHEME_CURRENT SUB_VIDEO VIDEOIDLE
  $v = [regex]::Matches(($q -join "`n"), ':\s*0x([0-9a-fA-F]{8})\s*$', 'Multiline') | Select-Object -Last 2 | ForEach-Object { [Convert]::ToInt32($_.Groups[1].Value, 16) }
  @{ AC = $v[0]; DC = $v[1] }
}
function Set-TemposTela($ac, $dc) {
  powercfg /setacvalueindex SCHEME_CURRENT SUB_VIDEO VIDEOIDLE $ac
  powercfg /setdcvalueindex SCHEME_CURRENT SUB_VIDEO VIDEOIDLE $dc
  powercfg /setactive SCHEME_CURRENT
}

# Se uma execucao anterior foi interrompida, os tempos originais ficaram guardados: usa esses.
if (Test-Path $guardado) { $p = (Get-Content $guardado) -split ','; $orig = @{ AC = [int]$p[0]; DC = [int]$p[1] } }
else { $orig = Get-TemposTela; "$($orig.AC),$($orig.DC)" | Set-Content $guardado }

$Segundos..1 | ForEach-Object { Write-Host -NoNewline "`rApagando a tela em $_ s... (Ctrl+C cancela) "; Start-Sleep 1 }
try {
  Set-TemposTela 60 60
  [Tela]::Apagar()
  $apagouEm = Get-Date
  Start-Sleep 3
  $anterior = [Tela]::Ocioso()
  $ultimoReapagar = [datetime]::MinValue
  while ($true) {
    Start-Sleep 1
    $o = [Tela]::Ocioso()
    if ($o -lt $anterior) {
      # Chegou um sinal. Pessoa mexendo gera sinais seguidos; um sinal solto (aqui, vindo do
      # receptor USB do mouse) e seguido de silencio. Se ficar tudo parado, apaga de novo.
      # Segundo sinal em ate 30 s depois de reapagar = e voce tentando voltar.
      if (((Get-Date) - $ultimoReapagar).TotalSeconds -le 30) { break }
      Start-Sleep 4
      if ([Tela]::Ocioso() -lt 3.5) { break }   # voce voltou
      [Tela]::Apagar()
      $ultimoReapagar = Get-Date
      $min = ((Get-Date) - $apagouEm).TotalMinutes
      Add-Content $registro ("{0} | sinal solto {1:N1} min depois de apagar | apaguei de novo" -f (Get-Date -Format 'dd/MM HH:mm:ss'), $min) -Encoding utf8
      Start-Sleep 2
      $o = [Tela]::Ocioso()
    }
    $anterior = $o
  }
} finally {
  Set-TemposTela $orig.AC $orig.DC
  Remove-Item $guardado -ErrorAction SilentlyContinue
}
