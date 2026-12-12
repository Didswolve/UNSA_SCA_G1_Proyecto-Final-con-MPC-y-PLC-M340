# PLC_virtual_M340.ps1 - Emulador para ENSAYAR sin Control Expert ni M340.
# NO sustituye al PLC: traduce las 38 redes (Segmentos 00-37) de
# Fermentador_M340_Circuito_Ladder y atiende Modbus TCP en 127.0.0.1.
# Uso:  powershell -File PLC_virtual_M340.ps1 [-Puerto 502]
# Cerrar antes de usar el simulador de Control Expert (ocupa el mismo puerto).
param([int]$Puerto = 502, [int]$Segundos = 0)

Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Net;
using System.Net.Sockets;
using System.Threading;

public class PlcVirtual {
  public bool[] M = new bool[512];
  public short[] MW = new short[1024];
  readonly object cerrojo = new object();
  TcpListener srv; volatile bool vivo = true;

  // Variables internas (pag. 7)
  bool marchaAnt, Inicio, Paso, Vencio, Circula, VioFlujo, F1, F2, F3, Dem, OnAnt, Calc, Integrar, s13 = true;
  short K0, Ult, Kv;
  float Pend, Ref, Tb, Tg, Ta, Qf, Err, TinMin, D, Qmax, FF, Qraw, Integ, Q, Alfa, G;
  const float Cd = 674.07434f, Ef = 0.26768047f;
  Stopwatch ton = new Stopwatch(); string causa = "";

  public void Scan() { lock (cerrojo) { Ladder(); } }

  void Ladder() {
    bool Marcha=M[100], Paro=M[101], FinS=M[102], FlujoOK=M[103], PermFrio=M[104], FbVent=M[105], FbBomba=M[106], SegOK=M[107];
    bool Comp=M[110], Activo=M[111], VentCond=M[112], Fallo=M[114];
    short Tb100=MW[300], Tg100=MW[301], Ta100=MW[302], Qfer10=MW[303], K=MW[304];
    short Val1000=MW[310], Ref100=MW[311], Etapa=MW[312], Ack=MW[313];
    bool flanco = Marcha && !marchaAnt; marchaAnt = Marcha;

    if (s13) { Activo=false; Dem=false; OnAnt=false; Fallo=false; Etapa=0; Val1000=0; Ack=-1; }         // 00
    Inicio = flanco && !s13 && !Activo && !Paro && SegOK && PermFrio && K==0;                           // 01
    if (Inicio) { Activo=true; Fallo=false; Etapa=1; Ack=-1; Ult=-10; K0=0; Kv=0; Dem=false;            // 02
                  OnAnt=false; VioFlujo=false; Integ=0f; Ref=13f; Val1000=0; }
    Paso = Activo && !Paro && K==Ack+1;                                                                 // 03
    if (Activo && !Paso) { if (!ton.IsRunning) ton.Restart(); } else ton.Reset();                       // 04
    Vencio = ton.IsRunning && ton.ElapsedMilliseconds >= 5000;
    Circula = FbBomba && FlujoOK;                                                                       // 05
    if (Paso && Circula) VioFlujo=true;                                                                 // 06
    F1 = Activo && (!SegOK || !PermFrio || Vencio);                                                     // 07
    F2 = (Activo && VioFlujo && !Circula) || (Paso && !Circula && K>=2);                                // 08
    F3 = (Activo && OnAnt && !FbVent) || (Paso && Dem && !FbVent && K-Kv>=2);                           // 09
    if (F1||F2||F3) { causa=string.Format("K={0} F1={1}(SegOK={2} Perm={3} Vencio={4} ton={5}ms) F2={6}(Vio={7} Circ={8}) F3={9}(OnAnt={10} FbVent={11} Dem={12})",K,F1,SegOK,PermFrio,Vencio,ton.ElapsedMilliseconds,F2,VioFlujo,Circula,F3,OnAnt,FbVent,Dem); Fallo=true; Etapa=5; Activo=false; }                                              // 10
    if (Paro && !Fallo) { Etapa=0; Activo=false; }                                                      // 11
    if (Paso && Activo && K>=28800) { Etapa=4; Activo=false; }                                          // 12
    M[113] = Activo;                                                                                    // 13
    if (Paso && Activo && Circula && !Dem && Tg100>=-1900 && K-Ult>=10) { Dem=true; Kv=K; }             // 14
    if (Paso && Activo && Dem && OnAnt && Tg100<=-2100 && K-Ult>=20) Dem=false;                         // 15
    VentCond = Activo && Circula && PermFrio && Dem;                                                    // 16
    Comp = VentCond && FbVent;                                                                          // 17
    if (Activo && Comp!=OnAnt) Ult=K;                                                                   // 18
    OnAnt = Comp;                                                                                       // 19
    if (Paso && Activo && Etapa==1 && K>=14400 && FinS) { K0=K; Etapa=2; }                              // 20
    if (Paso && Activo && Etapa==2 && K-K0>=2880) Etapa=3;                                              // 21
    if (Paso && Activo) { Pend=0f; Ref=13f; }                                                           // 22
    if (Paso && Activo && Etapa==2) { Pend=-14.5f/86400f; Ref=13f-14.5f*(float)(K-K0)/2880f; }          // 23
    if (Paso && Activo && Etapa==3) Ref=-1.5f;                                                          // 24
    Calc = Paso && Activo && Circula;                                                                   // 25
    if (Calc) { Tb=Tb100/100f; Tg=Tg100/100f; Ta=Ta100/100f; Qf=Qfer10/10f; }                           // 26
    if (Calc && Etapa!=1) Qf=0f;                                                                        // 27
    if (Calc) { Err=Tb-Ref; TinMin=Math.Max(-3f,Tb-5f);                                                 // 28
                D=Math.Max(0f,Math.Min(Tb-TinMin,Tb-Tg)); Qmax=Cd*Ef*D;
                FF=Qf+2.222222f*(Ta-Tb)-400000f*Pend; Qraw=FF+100f*Err+0.01f*Integ; }
    Integrar = (Qraw>0f && Qraw<Qmax) || (Qraw<=0f && Err>0f) || (Qraw>=Qmax && Err<0f);                // 29
    if (Calc && Integrar) Integ=Integ+30f*Err;                                                          // 30
    if (Calc) { Q=Math.Min(Qmax,Math.Max(0f,FF+100f*Err+0.01f*Integ)); Alfa=0f; }                       // 31
    if (Calc && Q>0f && Tb>Tg) { G=Q/(Cd*(Tb-Tg));                                                      // 32
                Alfa=Math.Min(1f,Math.Max(0f,G*Ef/(Ef-G*(1f-Ef)))); }
    if (Calc) Val1000=(short)Math.Round(1000f*Alfa);                                                    // 33
    if (!Activo || !Circula) Val1000=0;                                                                 // 34
    if (Paso && Activo) Ref100=(short)Math.Round(100f*Ref);                                             // 35
    if (!Activo) { Dem=false; Ref100=0; }                                                               // 36
    if (Paso) Ack=K;                                                                                    // 37

    s13=false;
    M[110]=Comp; M[111]=Activo; M[112]=VentCond; M[114]=Fallo;
    MW[310]=Val1000; MW[311]=Ref100; MW[312]=Etapa; MW[313]=Ack;
  }

  public string Estado() { lock (cerrojo) {
    return string.Format("K={0} Ack={1} Etapa={2} Activo={3} Fallo={4} Tb={5:F2} Tg={6:F2} Ref={7:F2} V1={8} KM1={9}",
      MW[304],MW[313],MW[312],M[111],M[114],MW[300]/100.0,MW[301]/100.0,MW[311]/100.0,MW[310],M[110]) + (M[114] ? "  CAUSA: "+causa : ""); } }

  public void Iniciar(int puerto) {
    srv = new TcpListener(IPAddress.Loopback, puerto); srv.Start();
    Thread a = new Thread(Aceptar); a.IsBackground=true; a.Start();
    Thread c = new Thread(delegate() { while (vivo) { Scan(); Thread.Sleep(5); } }); c.IsBackground=true; c.Start();
  }
  public void Detener() { vivo=false; srv.Stop(); }
  void Aceptar() { while (vivo) { try { TcpClient cl=srv.AcceptTcpClient(); cl.NoDelay=true;
      Thread t=new Thread(delegate() { Atender(cl); }); t.IsBackground=true; t.Start(); } catch { return; } } }
  static bool Leer(NetworkStream s, byte[] b, int n) { int p=0; while (p<n) { int r=s.Read(b,p,n-p); if (r<=0) return false; p+=r; } return true; }

  void Atender(TcpClient cl) {
    try { using (cl) { NetworkStream s=cl.GetStream(); byte[] h=new byte[7];
      while (vivo && Leer(s,h,7)) { int n=(h[4]<<8|h[5])-1; if (n<1||n>260) return; byte[] p=new byte[n]; if (!Leer(s,p,n)) return;
        byte[] r; lock (cerrojo) { r=Pdu(p); }
        byte[] o=new byte[7+r.Length]; Array.Copy(h,o,7); int l=r.Length+1; o[4]=(byte)(l>>8); o[5]=(byte)l; Array.Copy(r,0,o,7,r.Length); s.Write(o,0,o.Length); }
    } } catch { }
  }
  static byte[] Ex(byte f, byte c) { return new byte[]{(byte)(f|0x80),c}; }
  byte[] Pdu(byte[] p) {
    byte f=p[0]; if (p.Length<5) return Ex(f,3); int a=p[1]<<8|p[2], q=p[3]<<8|p[4];
    if (f==1||f==2) { if (q<1||a+q>M.Length) return Ex(f,2); int nb=(q+7)/8; byte[] r=new byte[2+nb]; r[0]=f; r[1]=(byte)nb;
      for (int i=0;i<q;i++) if (M[a+i]) r[2+i/8]|=(byte)(1<<(i%8)); return r; }
    if (f==3||f==4) { if (q<1||q>125||a+q>MW.Length) return Ex(f,2); byte[] r=new byte[2+2*q]; r[0]=f; r[1]=(byte)(2*q);
      for (int i=0;i<q;i++) { r[2+2*i]=(byte)(MW[a+i]>>8); r[3+2*i]=(byte)MW[a+i]; } return r; }
    if (f==5) { if (a>=M.Length) return Ex(f,2); M[a]=(q==0xFF00); return p; }
    if (f==6) { if (a>=MW.Length) return Ex(f,2); MW[a]=(short)q; return p; }
    if (f==15) { if (a+q>M.Length) return Ex(f,2); if (p.Length<6+(q+7)/8) return Ex(f,3); for (int i=0;i<q;i++) M[a+i]=(p[6+i/8]>>(i%8)&1)==1; return new byte[]{f,p[1],p[2],p[3],p[4]}; }
    if (f==16) { if (a+q>MW.Length) return Ex(f,2); if (p.Length<6+2*q) return Ex(f,3); for (int i=0;i<q;i++) MW[a+i]=(short)(p[6+2*i]<<8|p[7+2*i]); return new byte[]{f,p[1],p[2],p[3],p[4]}; }
    return Ex(f,1);
  }
}
'@

$plc = New-Object PlcVirtual
try { $plc.Iniciar($Puerto) } catch { Write-Host "No se pudo abrir el puerto ${Puerto}: $($_.Exception.Message)"; exit 1 }
Write-Host "PLC virtual en 127.0.0.1:$Puerto (Ctrl+C para salir)"
$t0 = Get-Date
try { while ($Segundos -eq 0 -or ((Get-Date) - $t0).TotalSeconds -lt $Segundos) { Start-Sleep -Seconds 5; Write-Host $plc.Estado() } }
finally { $plc.Detener() }
