function dy=cinetica_fermentacion_hinf(y,T,p)
% Cinco estados en g/L; salida por segundo. Parametros publicados en horas.
y=max(y,0);a=y(1);l=y(2);d=y(3);s=y(4);e=y(5);
r=exp(p.AB(:,1)+p.AB(:,2)/(T+273.15));
ux=r(2)*s/(.5*p.S0+e);usd=r(1)*(.5*p.S0)/(.5*p.S0+e);
us=r(3)*s/(r(7)+s);ue=r(4)*s/(r(7)+s);
dy=p.factor_bio/3600*[(ux-r(5))*a+r(6)*l;-r(6)*l;r(5)*a-usd*d;-us*a;max(0,1-e/(.5*p.S0))*ue*a];
end
