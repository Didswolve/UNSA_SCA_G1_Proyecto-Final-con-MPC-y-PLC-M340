function r=simular_proceso_hinf(p,sub)
if nargin<2,sub=1;end
t=(0:p.Ts:p.tf)';n=numel(t);x=zeros(n,10);u=zeros(n,5);z=zeros(n,18);x(1,:)=p.x0';mem=p.memh;
for k=1:n
 [uk,mem]=control_hinf_proceso(t(k),x(k,:)',mem,p);u(k,:)=uk';[~,zz]=balances_proceso_hinf(t(k),x(k,:)',uk,p);z(k,:)=zz';
 if k<n
  xx=x(k,:)';for j=1:sub,xx=paso_proceso_hinf(t(k)+(j-1)*p.Ts/sub,xx,uk,p,p.Ts/sub);end
  x(k+1,:)=xx';
 end
end
r=struct('t',t,'x',x,'u',u,'z',z,'p',p);
end
