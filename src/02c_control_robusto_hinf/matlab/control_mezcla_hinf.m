function [u,m2]=control_mezcla_hinf(t,x,m,p)
% Regulador PI de prueba con compensacion; NO es MPC ni controlador PLC.
on=m(1);last=m(2);cold=m(3);I=m(4);dt=max(0,t-m(5));
if cold<0 && t>=120*3600 && x(4)<=p.fraccion_fin*p.S0,cold=t;end
if cold<0,r=13;rdot=0;fase=0;
else,h=t-cold;rdot=0;r=max(-1.5,13-14.5*h/(24*3600));fase=1;
 if h<24*3600,rdot=-14.5/(24*3600);end
end
if on==0 && x(7)>=p.Tg_on && t-last>=p.toff_min,on=1;last=t;
elseif on==1 && x(7)<=p.Tg_off && t-last>=p.ton_min,on=0;last=t;
end
bio=zeros(5,1);if fase==0,bio=cinetica_fermentacion_hinf(x(1:5),x(6),p);end
qfer=-p.Hfer*p.V_L*bio(4);err=x(6)-r;
Cd=p.mj*p.cp;ef=-expm1(-p.UAj/Cd);Tinmin=max(-3,x(6)-5);
qmax=max(0,min(Cd*ef*(x(6)-Tinmin),Cd*ef*(x(6)-x(7))));
ff=qfer+p.UAb*(p.Ta-x(6))-p.Cb*rdot;
qraw=ff+p.Kp*err+p.Ki*I;
if (qraw>0 && qraw<qmax)||(qraw<=0&&err>0)||(qraw>=qmax&&err<0),I=I+err*dt;end
q=min(qmax,max(0,ff+p.Kp*err+p.Ki*I));
a=0;if q>0 && x(6)>x(7)
 g=q/(Cd*(x(6)-x(7)));a=g*ef/(ef-g*(1-ef));
end
a=min(1,max(0,a));u=[a;on;fase;r;last];m2=[on;last;cold;I;t];
end
