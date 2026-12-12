function r=simular_cierre_matlab(p,subpasos)
if nargin<2,subpasos=1;end
t=(0:p.Ts:p.tf)';n=numel(t);x=zeros(n,9);u=zeros(n,5);z=zeros(n,9);x(1,:)=p.x0';m=p.mem0;
for k=1:n
 [uk,m]=control_cierre(t(k),x(k,:)',m,p);u(k,:)=uk';[~,zk]=balances_cierre(t(k),x(k,:)',uk,p);z(k,:)=zk';
 if k<n
  xx=x(k,:)';for j=1:subpasos,xx=paso_cierre(t(k)+(j-1)*p.Ts/subpasos,xx,uk,p,p.Ts/subpasos);end
  x(k+1,:)=xx';
 end
end
r=struct('t',t,'x',x,'u',u,'z',z,'p',p);
end
