function [dx,z]=balances_cierre(t,x,u,p)
bio=zeros(5,1);if u(3)==0,bio=cinetica_cierre(x(1:5),x(6),p);end
qfer=-p.Hfer*p.V_L*bio(4);
[Qj,Tin,Tr,mf]=chaqueta_mezcla_fisica(x(6),x(7),u(1),p.mj,p.cp,p.UAj);
% Interpolacion lineal local. Se registran salidas del dominio, no se recorta Tg.
Qon=interp1(p.Tg_mapa,p.Q_mapa,x(7),'linear','extrap');
Won=interp1(p.Tg_mapa,p.W_mapa,x(7),'linear','extrap');
g=1;if p.rampa_arranque_s>0,g=min(1,max(0,(t-u(5))/p.rampa_arranque_s));end
Qe=u(2)*g*p.factor_frio*Qon;W=u(2)*Won;
qb=p.UAb*(p.Ta-x(6));qg=p.UAg*(p.Ta-x(7));
dx=[bio;(qfer+qb-Qj)/p.Cb;(Qj+qg+p.Qbombas-Qe)/p.Cg;qfer;qfer+qb+qg+p.Qbombas-Qe];
z=[qfer;Qj;Qe;W;Tin;Tr;mf;qb;qg];
end
