function [pa,rg,ruido]=condiciones_tiempo_robusto(t,p)
pa=p;h=t/3600;rg=p.Tg_ref;ruido=0;
switch p.caso_robusto
 case 2
  pa.Ta=20+10*(h>=48)-6*(h>=96);pa.Qextra=80*(h>=60 && h<84);
  rg=rg+.5*(h>=160 && h<180);
 case 3
  pa.Ke=p.Ke*(1+.2*sin(2*pi*h/24));pa.eta=p.eta*(1-.2*(1+tanh((h-72)/2))/2);
  pa.Tc=p.Tc+5*sin(2*pi*h/48);ruido=.02*sin(2*pi*t/300)+.005*sin(2*pi*t/120);
 case 4
  pa.Qextra=120*(h>=128 && h<136);pa.Tc=p.Tc+5;
 case 5
  pa.Ta=25+5*sin(2*pi*h/24);pa.Ke=p.Ke*(1-.2*(1+tanh((h-96)/2))/2);
  pa.eta=p.eta*(1+.2*sin(2*pi*h/36));pa.Tc=p.Tc+5*sin(2*pi*h/48);
  pa.Qextra=100*(h>=130 && h<138);ruido=.02*sin(2*pi*t/300);
end
end
