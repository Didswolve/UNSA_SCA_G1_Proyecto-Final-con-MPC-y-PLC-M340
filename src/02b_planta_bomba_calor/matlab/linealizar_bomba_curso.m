function s=linealizar_bomba_curso(p)
% Subsistema Tg,Te en K. Entrada P mecanica; d carga constante en W.
Tg0=253.15;Te0=p.Te_diseno;P0=p.Pnom;
eta=p.factor_frio*p.eta;Q0=eta*P0*Te0/(p.Tc-Te0);
% Equilibrio del evaporador requiere Tg0=Te0+Q0/Ke.
Tg0=Te0+Q0/p.Ke;
d0=Q0-p.UAg*(p.Ta+273.15-Tg0);
a=p.Ke/p.Cg;b=p.Ke/p.Ce;c=p.UAg/p.Cg;
k=eta*Te0/(p.Ce*(p.Tc-Te0));kp=eta*p.Tc/(p.Ce*(p.Tc-Te0)^2);
A=[-a-c a;b -b-P0*kp];B=[0;-k];Bd=[1/p.Cg;0];C=[1 0];D=0;
f=@(x,u)[(d0+p.UAg*(p.Ta+273.15-x(1))-p.Ke*(x(1)-x(2)))/p.Cg;...
 (p.Ke*(x(1)-x(2))-eta*u*x(2)/(p.Tc-x(2)))/p.Ce];
x0=[Tg0;Te0];epsi=1e-3;An=zeros(2);for j=1:2,e=zeros(2,1);e(j)=epsi;An(:,j)=(f(x0+e,P0)-f(x0-e,P0))/(2*epsi);end
Bn=(f(x0,P0+epsi)-f(x0,P0-epsi))/(2*epsi);
% Escalamiento fisico para rangos, evitando mal condicionamiento por unidades.
bs=B/norm(B);O=[C;C*A/norm(A)];R=[bs A*bs/norm(A)];
s=struct('A',A,'B',B,'Bd',Bd,'C',C,'D',D,'x0_K',x0,'P0_W',P0,'d0_W',d0,...
 'polos',eig(A),'rango_controlabilidad',rank(R),'rango_observabilidad',rank(O),...
 'residuo_equilibrio',norm(f(x0,P0),inf),'error_jacobiano',max([abs(A-An),abs(B-Bn)],[],'all'),...
 'grado_relativo',2,'LgLfh',-a*k);
% Prueba local de la aproximacion lineal ante un cambio pequeno de potencia.
[t,xnl]=ode45(@(t,x)f(x,P0+1),[0 3600],x0,odeset('RelTol',1e-9,'AbsTol',1e-11));
[~,xl]=ode45(@(t,x)A*x+B,[0 3600],zeros(2,1),odeset('RelTol',1e-9,'AbsTol',1e-11));
% Reintegracion en la malla de salida no lineal para comparar sin extrapolar.
[~,xl]=ode45(@(t,x)A*x+B,t,zeros(2,1),odeset('RelTol',1e-9,'AbsTol',1e-11));
s.error_linealizacion_K=max(abs(xnl-(xl+x0')),[],'all');
s.cumple=s.residuo_equilibrio<1e-10&&s.error_jacobiano<1e-8&&s.rango_controlabilidad==2&&s.rango_observabilidad==2&&all(real(s.polos)<0)&&s.error_linealizacion_K<.01;
end
