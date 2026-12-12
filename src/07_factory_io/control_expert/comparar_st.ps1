# Ejecuta el texto de Fermentador_M340.st (traducido mecanicamente a C#) junto al
# PLC virtual y compara TODAS las salidas y memorias en cada ciclo.
# Comprueba la logica; no sustituye a compilar en Control Expert.
param([int]$Ciclos = 2000000, [int]$Semilla = 1)
$ErrorActionPreference = 'Stop'
$ps = [IO.File]::ReadAllText("$PSScriptRoot\..\PLC_virtual_M340.ps1")
$ref = [regex]::Match($ps, "(?s)@'\r?\n(.*?)\r?\n'@").Groups[1].Value
$ref = ($ref -replace '\bStopwatch\b', 'Reloj').Replace('public class PlcVirtual', 'public partial class PlcVirtual')

$st = [IO.File]::ReadAllText("$PSScriptRoot\Fermentador_M340.st")
$c = [regex]::Replace($st, '(?s)\(\*.*?\*\)', '')
$c = $c.Replace('FlancoMarcha(CLK := Marcha);', 'flQ = Marcha && !flM; flM = Marcha;').Replace('FlancoMarcha.Q', 'flQ')
$c = [regex]::Replace($c, 'Vigila\(IN := (.*?), PT := T#5s\);', 'if ($1) { if (!tonOn) { tonOn = true; ton0 = Reloj.Ahora; } } else tonOn = false;').Replace('Vigila.Q', '(tonOn && Reloj.Ahora - ton0 >= 5000)')
$c = $c.Replace('%S13', 's13').Replace(':=', '@@').Replace('<>', '!=')
$c = [regex]::Replace($c, '(?<![<>!=])=(?!=)', '==')
# las lineas de FlancoMarcha y Vigila ya eran C#: deshacer ahi el doble signo
$c = $c.Replace('flQ == Marcha', 'flQ = Marcha').Replace('flM == Marcha', 'flM = Marcha').Replace('tonOn == ', 'tonOn = ').Replace('ton0 == ', 'ton0 = ')
$c = $c.Replace('@@', '=')
$c = [regex]::Replace($c, '(?s)\bIF\b(.*?)\bTHEN\b', 'if ($1) {') -replace '\bEND_IF;', '}'
$c = $c -creplace '\bAND\b', '&&' -creplace '\bOR\b', '||' -creplace '\bNOT\b', '!' -creplace '\bTRUE\b', 'true' -creplace '\bFALSE\b', 'false'
$c = $c -creplace '\bMAX\(', 'Math.Max(' -creplace '\bMIN\(', 'Math.Min('
$c = [regex]::Replace($c, '(?<![\w.])(\d+\.\d+)(?![\w.])', '$1f')

$src = $ref + @"

public class Reloj { public static long Ahora; long t0; public bool IsRunning;
  public void Restart() { t0 = Ahora; IsRunning = true; } public void Reset() { IsRunning = false; }
  public long ElapsedMilliseconds { get { return IsRunning ? Ahora - t0 : 0; } } }

public class ProgST {
  public bool s13 = true, flM, flQ, tonOn; long ton0;
  public bool Marcha,Paro,FinS,FlujoOK,PermFrio,FbVent,FbBomba,SegOK,Comp,Activo,VentCond,BombaGlicol,Fallo;
  public int Tb100,Tg100,Ta100,Qfer10,K,Val1000,Ref100,Etapa,Ack;
  bool Inicio,Paso,Vencio,Circula,VioFlujo,F1,F2,F3,Dem,OnAnt,Calcula,Integrar; int K0,Ult,Kv;
  float Pend,Ref,Tb,Tg,Ta,Qf,Err,TinMin,D,Qmax,FF,Qraw,Integ,Q,Alfa,G,Cd=674.07434f,Ef=0.26768047f;
  static float INT_TO_REAL(int v) { return (float)v; }
  static int REAL_TO_INT(float v) { return (int)Math.Round(v); }
  static float LIMIT(float a, float v, float b) { return Math.Min(b, Math.Max(a, v)); }
  public void Scan() {
$c
    s13 = false; }
}
public partial class PlcVirtual {
  public static string Comparar(int n, int semilla) {
    Random r = new Random(semilla); PlcVirtual a = null; ProgST b = null; int[] etapas = new int[6]; int f1 = 0, lotes = 0; bool act = false;
    double tb = 13, tg = -20;
    for (int i = 0; i < n; i++) {
      if (i % 100000 == 0) { a = new PlcVirtual(); b = new ProgST(); act = false; Reloj.Ahora = 0; }
      Reloj.Ahora += r.Next(6000) == 0 ? r.Next(4000, 7000) : 5;
      bool raro = r.Next(4000) == 0;
      bool[] e = { r.Next(4) == 0, r.Next(5000) == 0, r.Next(3) == 0, true, true, r.Next(3000) != 0 ? a.M[112] : !a.M[112], true, true };
      if (raro) e[r.Next(3, 8)] = false;
      // En reposo K = 0; en marcha K = Ack+1, a veces repetido, a veces un salto cerca de las transiciones
      int k = a.M[111] ? (r.Next(3) == 0 ? a.MW[313] : a.MW[313] + 1) : (r.Next(20) == 0 ? 7 : 0);
      if (a.M[111] && r.Next(80) == 0 && a.MW[313] > 5) { // adelantar el reloj virtual en ambos por igual
        short s = (short)Math.Min(28790, a.MW[313] + r.Next(1, 3000)); a.MW[313] = s; b.Ack = s; k = s + 1; }
      if (k < 0) k = 0;
      tb = Math.Max(-4, Math.Min(16, tb + (r.NextDouble() - 0.5) * 0.6)); tg = Math.Max(-24, Math.Min(16, tg + (r.NextDouble() - 0.5) * 2));
      short[] w = { (short)(100 * tb), (short)(100 * tg), (short)r.Next(1500, 3000), (short)r.Next(0, 900), (short)k };
      for (int j = 0; j < 8; j++) a.M[100 + j] = e[j];
      for (int j = 0; j < 5; j++) a.MW[300 + j] = w[j];
      b.Marcha=e[0]; b.Paro=e[1]; b.FinS=e[2]; b.FlujoOK=e[3]; b.PermFrio=e[4]; b.FbVent=e[5]; b.FbBomba=e[6]; b.SegOK=e[7];
      b.Tb100=w[0]; b.Tg100=w[1]; b.Ta100=w[2]; b.Qfer10=w[3]; b.K=w[4];
      a.Scan(); b.Scan();
      if (a.M[110]!=b.Comp || a.M[111]!=b.Activo || a.M[112]!=b.VentCond || a.M[113]!=b.BombaGlicol || a.M[114]!=b.Fallo ||
          a.MW[310]!=b.Val1000 || a.MW[311]!=b.Ref100 || a.MW[312]!=b.Etapa || a.MW[313]!=b.Ack || Math.Abs(a.Integ - b.Volcar()) > 1e-3*Math.Max(1,Math.Abs(a.Integ)))
        return "DIFERENCIA en el ciclo " + i + ": " + a.Estado() + " / ST: etapa " + b.Etapa + " V1 " + b.Val1000 + " Ref " + b.Ref100 + " Ack " + b.Ack;
      if (a.M[111] && !act) lotes++; act = a.M[111]; etapas[b.Etapa]++; if (b.Fallo) f1++;
    }
    return "Sin diferencias en " + n + " ciclos. Lotes: " + lotes + ". Ciclos por etapa 0-5: " + string.Join(", ", etapas);
  }
}
"@
$src = $src.Replace('  static float INT_TO_REAL', "  public float Volcar() { return Integ; }`n  static float INT_TO_REAL")
Add-Type -TypeDefinition $src
[PlcVirtual]::Comparar($Ciclos, $Semilla)
