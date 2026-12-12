function dx=bomba_curso_rhs(x,u,d,p)
% x=[Tg;Te] en K; u=P mecanica en W; d=carga externa en W.
Qge=p.Ke*(x(1)-x(2));
Qe=p.factor_frio*p.eta*u*x(2)/(p.Tc-x(2));
dx=[(d+p.UAg*(p.Ta+273.15-x(1))-Qge)/p.Cg;(Qge-Qe)/p.Ce];
end
