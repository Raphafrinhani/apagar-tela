param([double]$Horas = 1)
# Registra QUAL dispositivo manda cada entrada (teclado, mouse, touchpad, botoes de midia/consumo).
# Nao grava teclas nem texto: so a hora, o tipo e o nome do dispositivo.
$log = Join-Path $PSScriptRoot 'log-entrada-dispositivo.txt'
Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System; using System.IO; using System.Text; using System.Collections.Generic;
using System.Runtime.InteropServices; using System.Windows.Forms;
public class RawLog : Form {
  [StructLayout(LayoutKind.Sequential)] struct RID { public ushort Page; public ushort Usage; public uint Flags; public IntPtr Target; }
  [StructLayout(LayoutKind.Sequential)] struct HDR { public uint Type; public uint Size; public IntPtr Device; public IntPtr wParam; }
  [DllImport("user32.dll")] static extern bool RegisterRawInputDevices(RID[] r, uint n, uint s);
  [DllImport("user32.dll")] static extern uint GetRawInputData(IntPtr h, uint cmd, IntPtr data, ref uint size, uint hs);
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] static extern uint GetRawInputDeviceInfo(IntPtr d, uint cmd, StringBuilder data, ref uint size);
  string path; DateTime fim; Dictionary<string, DateTime> ultimo = new Dictionary<string, DateTime>();
  public RawLog(string p, double horas) { path = p; fim = DateTime.Now.AddHours(horas); ShowInTaskbar = false; WindowState = FormWindowState.Minimized; Opacity = 0;
    var t = new Timer(); t.Interval = 10000; t.Tick += (s, e) => { if (DateTime.Now > fim) Close(); }; t.Start(); }
  protected override void OnHandleCreated(EventArgs e) { base.OnHandleCreated(e);
    const uint SINK = 0x100;
    var r = new RID[] {
      new RID { Page = 1, Usage = 2, Flags = SINK, Target = Handle },   // mouse
      new RID { Page = 1, Usage = 6, Flags = SINK, Target = Handle },   // teclado
      new RID { Page = 1, Usage = 5, Flags = SINK, Target = Handle },   // controle de jogo
      new RID { Page = 0x0C, Usage = 1, Flags = SINK, Target = Handle },// botoes de midia
      new RID { Page = 0x0D, Usage = 5, Flags = SINK, Target = Handle },// touchpad
      new RID { Page = 1, Usage = 0x80, Flags = SINK, Target = Handle } // controle de sistema (energia/sono)
    };
    bool ok = RegisterRawInputDevices(r, (uint)r.Length, (uint)Marshal.SizeOf(typeof(RID)));
    File.AppendAllText(path, "=== inicio " + DateTime.Now.ToString("dd/MM HH:mm:ss") + " registro=" + ok + Environment.NewLine);
  }
  protected override void OnFormClosed(FormClosedEventArgs e) { File.AppendAllText(path, "=== fim " + DateTime.Now.ToString("dd/MM HH:mm:ss") + Environment.NewLine); base.OnFormClosed(e); }
  protected override void WndProc(ref Message m) {
    if (m.Msg == 0x00FF) {
      uint hs = (uint)Marshal.SizeOf(typeof(HDR)); uint size = hs; IntPtr buf = Marshal.AllocHGlobal((int)hs);
      try {
        if (GetRawInputData(m.LParam, 0x10000005, buf, ref size, hs) != uint.MaxValue) {
          var h = (HDR)Marshal.PtrToStructure(buf, typeof(HDR));
          string tipo = h.Type == 0 ? "mouse" : h.Type == 1 ? "teclado" : "HID";
          string nome = "(sem nome: entrada simulada por software)";
          if (h.Device != IntPtr.Zero) { uint n = 512; var sb = new StringBuilder(512); GetRawInputDeviceInfo(h.Device, 0x20000007, sb, ref n); nome = sb.ToString(); }
          string chave = tipo + nome; DateTime agora = DateTime.Now; DateTime u;
          if (!ultimo.TryGetValue(chave, out u) || (agora - u).TotalSeconds > 2) {
            File.AppendAllText(path, agora.ToString("dd/MM HH:mm:ss.fff") + " | " + tipo + " | " + nome + Environment.NewLine);
          }
          ultimo[chave] = agora;
        }
      } finally { Marshal.FreeHGlobal(buf); }
    }
    base.WndProc(ref m);
  }
}
'@
[System.Windows.Forms.Application]::Run((New-Object RawLog $log, $Horas))

