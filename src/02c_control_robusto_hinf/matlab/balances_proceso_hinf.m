function [dx,z]=balances_proceso_hinf(t,x,u,p)
[pa,rg,ruido]=condiciones_tiempo_robusto(t,p);
bio=zeros(5,1);if u(3)==0,bio=cinetica_fermentacion_hinf(x(1:5),x(6),pa);end
Qfer=-pa.Hfer*pa.V_L*bio(4);
[Qj,Tin,Tr,mf]=chaqueta_mezcla_hinf(x(6),x(7),u(1),pa.mj,pa.cp,pa.UAj);
assert(x(10)>0&&x(10)<pa.Tc-1,'Fuera del dominio de la bomba reducida');
Qe=pa.eta*u(2)*x(10)/(pa.Tc-x(10));Qge=pa.Ke*(x(7)+273.15-x(10));
qb=pa.UAb*(pa.Ta-x(6));qg=pa.UAg*(pa.Ta-x(7));
dx=[bio;(Qfer+qb-Qj)/pa.Cb;(Qj+qg+pa.Qbombas+pa.Qextra-Qge)/pa.Cg;...
 Qfer;Qfer+qb+qg+pa.Qbombas+pa.Qextra-Qe;(Qge-Qe)/pa.Ce];
z=[Qfer;Qj;Qe;u(2);Tin;Tr;mf;qb;qg;Qge;Qe+u(2);pa.Qextra;pa.Ta;pa.Ke;pa.eta;pa.Tc;ruido;rg];
end
