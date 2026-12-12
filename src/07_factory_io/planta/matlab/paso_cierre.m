function xn=paso_cierre(t,x,u,p,h)
if nargin<5,h=p.Ts;end
k1=balances_cierre(t,x,u,p);k2=balances_cierre(t+h/2,x+h*k1/2,u,p);
k3=balances_cierre(t+h/2,x+h*k2/2,u,p);k4=balances_cierre(t+h,x+h*k3,u,p);
xn=x+h*(k1+2*k2+2*k3+k4)/6;
end
