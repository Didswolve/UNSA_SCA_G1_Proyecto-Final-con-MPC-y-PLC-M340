function [u,m2]=control_hinf_proceso(t,x,m,p)
% PI exterior nominal para mezcla; Hinf fijo para potencia, sin parametros reales.
[uo,mo]=control_mezcla_hinf(t,x,m(1:5),p);
[~,rg,ruido]=condiciones_tiempo_robusto(t,p);H=p.h;xx=m(6:5+H.nx);Pprev=m(end);
e=(rg-x(7)-ruido)/H.Tscale;
v=H.Ck*xx+H.Dk*e;Praw=H.P0_W+H.Pscale*v;
P=min(p.Pmax,max(0,Praw));P=min(Pprev+p.dPmax*p.Ts,max(Pprev-p.dPmax*p.Ts,P));
xn=H.Ak*xx+H.Bk*e;
% Correccion de seguimiento del actuador solo cuando se activa algun limite.
if abs(P-Praw)>1e-9
 ca=H.Ck';xn=xn+.2*ca/(H.Ck*ca+eps)*((P-Praw)/H.Pscale);
end
u=[uo(1);P;uo(3);uo(4);rg];m2=[mo;xn;P];
end
