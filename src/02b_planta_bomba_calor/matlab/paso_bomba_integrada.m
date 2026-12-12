function xn=paso_bomba_integrada(t,x,u,p,h)
if nargin<5,h=p.Ts;end
f=@(tt,xx)balances_bomba_integrada(tt,xx,u,p);
k1=f(t,x);k2=f(t+h/2,x+h*k1/2);k3=f(t+h/2,x+h*k2/2);k4=f(t+h,x+h*k3);xn=x+h*(k1+2*k2+2*k3+k4)/6;
end
