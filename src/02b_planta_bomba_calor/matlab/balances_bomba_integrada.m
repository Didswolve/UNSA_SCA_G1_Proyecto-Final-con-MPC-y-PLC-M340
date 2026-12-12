function [dx,z]=balances_bomba_integrada(t,x,u,p)
bio=zeros(5,1);if u(3)==0,bio=cinetica_cierre(x(1:5),x(6),p);end
Qfer=-p.Hfer*p.V_L*bio(4);
[Qj,Tin,Tr,mf]=chaqueta_mezcla_fisica(x(6),x(7),u(1),p.mj,p.cp,p.UAj);
[Qe,P,Qc]=bomba_potencia(x(10),u(2),p);
Qge=p.Ke*(x(7)+273.15-x(10));
qb=p.UAb*(p.Ta-x(6));qg=p.UAg*(p.Ta-x(7));
% Qge, distinto de Qe durante transitorios, cierra ambos almacenamientos.
dx=[bio;(Qfer+qb-Qj)/p.Cb;(Qj+qg+p.Qbombas-Qge)/p.Cg;Qfer;...
 Qfer+qb+qg+p.Qbombas-Qe;(Qge-Qe)/p.Ce];
z=[Qfer;Qj;Qe;P;Tin;Tr;mf;qb;qg;Qge;Qc];
end
