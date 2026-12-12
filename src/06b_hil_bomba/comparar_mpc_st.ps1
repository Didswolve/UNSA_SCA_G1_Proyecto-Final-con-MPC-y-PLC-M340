# Ejecuta MPC_Datos.st + MPC_Control.st (traducidos mecanicamente a C#, REAL = 32 bits)
# con las medidas de los 5 casos de MATLAB y compara los mandos muestra a muestra.
# Comprueba el calculo; no sustituye a compilar en Control Expert.
# -Doble repite el calculo con 64 bits, para separar el redondeo del PLC de un error de traduccion.
param([switch]$Doble)
$ErrorActionPreference = 'Stop'
function Convertir($ruta) {
  $c = [regex]::Replace([IO.File]::ReadAllText($ruta), '(?s)\(\*.*?\*\)', '')
  $c = $c.Replace('FlancoMarcha(CLK := Marcha);', 'FlancoMarcha.Paso(Marcha);')
  $c = [regex]::Replace($c, '(Vigila|Espera)\(IN := (.*?), PT := T#(\d)s\);', '$1.Paso($2, ${3}000);')
  $c = $c.Replace('%S13', 's13').Replace('%SW31', '0')
  $c = [regex]::Replace($c, '\bFOR (\w+) := (.*?) TO (.*?) DO', 'for ($1 @@ $2; $1 <= $3; $1++) {') -replace '\bEND_FOR;', '}'
  $c = $c.Replace(':=', '@@').Replace('<>', '!=')
  $c = [regex]::Replace($c, '(?<![<>!=])=(?!=)', '==').Replace('for (', 'for(').Replace('@@', '=')
  $c = [regex]::Replace($c, '(?s)\bIF\b(.*?)\bTHEN\b', 'if ($1) {') -replace '\bEND_IF;', '}'
  $c = $c -creplace '\bAND\b', '&&' -creplace '\bOR\b', '||' -creplace '\bNOT\b', '!' -creplace '\bTRUE\b', 'true' -creplace '\bFALSE\b', 'false' -creplace '\bMOD\b', '%'
  $c = $c -creplace '\bMAX\(', 'Math.Max(' -creplace '\bMIN\(', 'Math.Min('
  [regex]::Replace($c, '(?<![\w.])(\d+\.\d+(E[+-]\d+)?)(?![\w.])', '$1f')
}
$src = @"
using System; using System.IO;
public class Ton { public static long Ahora; long t0; bool on; public bool Q;
  public void Paso(bool i, int pt) { if (!i) on = false; else if (!on) { on = true; t0 = Ahora; } Q = on && Ahora - t0 >= pt; } }
public class Flanco { bool m; public bool Q; public void Paso(bool c) { Q = c && !m; m = c; } }
public class MpcST {
  public bool s13 = true, Marcha, Paro, FinS, FlujoOK, PermFrio, FbVent, FbBomba, SegOK, Comp, Activo, VentCond, BombaGlicol, Fallo;
  public int Tb1000, Tg1000, K, Val100k, Pot10, Rg1000, Ref1000, Etapa, Ack, Qd10, TMax;
  bool DatosOK, Inicio, Ocupado, VioCampo, Circula, CampoOK, Nueva, F1, F2, F3; int TbAnt, TgAnt, K0, KRampa, Barrido, i, j, b;
  Flanco FlancoMarcha = new Flanco(); Ton Vigila = new Ton(), Espera = new Ton();
  float Tb, Tg, Ref, e1, e2, Qmax, suma, Qj, QjObj, Rg, RgObj, Praw, Pot, PotN, Alfa, Gm;
  float hDk, cPh0, cPs, cPmax, cDP, cHuQ, cHuR, cDRg, cTb0, cTg0, cQj0, cPm0, cCd, cEf;
  float[] xo = new float[5], xt = new float[5], xd = new float[5], xk = new float[4], xn = new float[4], xp = new float[10], z = new float[10], mf = new float[10], li = new float[10], ls = new float[10], rf = new float[24];
  float[] mFe = new float[10], mDi = new float[10], hBk = new float[4], hCk = new float[4], hAw = new float[4];
  float[,] mH = new float[10,10], mHx = new float[10,10], mHr = new float[10,24], oA = new float[5,5], oB = new float[5,2], oL = new float[5,2], hAk = new float[4,4];
  static float INT_TO_REAL(int v) { if (v < -32768 || v > 32767) throw new Exception("INT desbordado " + v); return (float)v; }
  static int REAL_TO_INT(float v) { int r = (int)Math.Round(v); if (r < -32768 || r > 32767) throw new Exception("REAL_TO_INT fuera de rango " + v); return r; }
  static float LIMIT(float a, float v, float c) { return Math.Min(c, Math.Max(a, v)); }
  public void Scan() {
$(Convertir "$PSScriptRoot\MPC_Datos.st")
$(Convertir "$PSScriptRoot\MPC_Control.st")
    s13 = false; Ton.Ahora += 20; FbBomba = FlujoOK = BombaGlicol; FbVent = VentCond; }
  static MpcST Arrancar() { MpcST p = new MpcST(); p.PermFrio = p.SegOK = true; p.Tb1000 = 13000; p.Tg1000 = -20000;
    p.Scan(); p.Scan(); p.Marcha = true; p.Scan(); p.Marcha = false; if (!p.Activo) throw new Exception("No arranca"); return p; }
  public static string Comparar(string csv) {
    string s = ""; MpcST p = null; int caso = 0, peorCiclos = 0; long nm = 0, sum = 0, mas3 = 0; double peorW = 0; int[] peor = new int[5]; string[] n = { "V1 (1e-5)", "P (0,1 W)", "consigna glicol (mC)", "referencia (mC)", "fase" };
    foreach (string l in File.ReadLines(csv)) {
      string[] t = l.Split(','); int c = int.Parse(t[0]), k = int.Parse(t[1]);
      if (c != caso) { if (caso > 0) s += Fila(caso, n, peor); caso = c; peor = new int[5]; p = Arrancar(); }
      p.Tb1000 = int.Parse(t[2]); p.Tg1000 = int.Parse(t[3]); p.FinS = t[4] == "1"; p.K = k;
      int q = 0;
      while (p.Ack != k) { p.Scan(); if (p.Fallo || ++q > 60) return s + "DETENIDO caso " + c + " K=" + k + " etapa " + p.Etapa; }
      if (q > peorCiclos && k > 0) peorCiclos = q;
      if (k == 28800) { if (p.Etapa != 4 || p.Activo || p.Pot10 != 0) return s + "Final incorrecto"; continue; }
      int[] a = { p.Val100k, p.Pot10, p.Rg1000, p.Ref1000, p.Etapa >= 2 ? 1 : 0 };
      int dv = Math.Abs(a[0] - int.Parse(t[5])); nm++; sum += dv; if (dv > 3) mas3++; peorW = Math.Max(peorW, dv * 1e-5 * 674.07434 * (p.Tb1000 - p.Tg1000) / 1000);
      for (int m = 0; m < 5; m++) peor[m] = Math.Max(peor[m], Math.Abs(a[m] - int.Parse(t[5 + m])));
    }
    return s + Fila(caso, n, peor) + "V1: diferencia media " + (sum / (double)nm).ToString("F3") + " cienmilesimas; mas de 3 en " + mas3 + " de " + nm + " muestras; la peor equivale a " + peorW.ToString("F2") + " W de frio\nCiclos del PLC por muestra, como maximo: " + peorCiclos;
  }
  static string Fila(int c, string[] n, int[] d) { string s = "Caso " + c + ", mayor diferencia:"; for (int i = 0; i < 5; i++) s += "  " + n[i] + " = " + d[i]; return s + "\n"; }
  static MpcST EnMarcha() { MpcST p = Arrancar(); for (int k = 0; k < 25; k++) { p.K = k; for (int q = 0; q < 12; q++) p.Scan(); } if (p.Ack != 24 || p.Pot10 == 0) throw new Exception("No avanza"); return p; }
  static string Ver(string t, bool ok) { return (ok ? "OK     " : "FALLA  ") + t + "\n"; }
  public static string Protecciones() {
    string s = ""; MpcST p;
    p = EnMarcha(); p.Paro = true; p.Scan(); s += Ver("Paro: etapa 0, sin fallo, salidas a cero", p.Etapa == 0 && !p.Fallo && !p.Activo && p.Pot10 == 0 && p.Val100k == 0 && !p.Comp && !p.BombaGlicol);
    p = EnMarcha(); p.SegOK = false; p.Scan(); s += Ver("Emergencia: etapa 5 y salidas a cero en el mismo ciclo", p.Etapa == 5 && p.Fallo && p.Pot10 == 0 && p.Val100k == 0 && !p.Comp);
    p = EnMarcha(); p.PermFrio = false; p.Scan(); s += Ver("Sin permiso frigorifico: etapa 5", p.Etapa == 5 && p.Pot10 == 0);
    p = EnMarcha(); p.FlujoOK = false; p.Scan(); s += Ver("Corte de caudal: etapa 5", p.Etapa == 5 && p.Pot10 == 0 && p.Val100k == 0);
    p = EnMarcha(); p.FbVent = false; p.Scan(); s += Ver("Ventilador caido: etapa 5", p.Etapa == 5 && p.Pot10 == 0);
    p = EnMarcha(); p.K = 25; while (p.Ack != 25) p.Scan(); long t0 = Ton.Ahora; while (p.Activo && Ton.Ahora - t0 < 9000) p.Scan(); long dt = Ton.Ahora - t0; s += Ver("PC muda: etapa 5 a los " + dt + " ms de la ultima muestra", dt >= 5000 && dt <= 5060 && p.Etapa == 5 && p.Pot10 == 0);
    p = EnMarcha(); p.K = 30; for (int q = 0; q < 30; q++) p.Scan(); s += Ver("Salto de muestra: no se acepta", p.Ack == 24);
    p = EnMarcha(); p.SegOK = false; p.Scan(); p.SegOK = true; p.Marcha = true; p.Scan(); s += Ver("Tras fallo con K distinto de 0 no rearranca", !p.Activo); p.Marcha = false; p.K = 0; p.Scan(); p.Marcha = true; p.Scan(); s += Ver("Con K = 0 y Marcha vuelve a arrancar", p.Activo && p.Etapa == 1 && !p.Fallo);
    return s;
  }
}
"@
if ($Doble) { $src = [regex]::Replace($src.Replace('float', 'double'), '(?<![\w.])(\d+\.\d+(E[+-]\d+)?)f\b', '$1') }
Add-Type -TypeDefinition $src
[MpcST]::Comparar("$PSScriptRoot\repeticion_casos.csv")
[MpcST]::Protecciones()
