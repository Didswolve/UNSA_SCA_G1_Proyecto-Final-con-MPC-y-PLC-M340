function p=parametros_robusto(caso)
if nargin<1,caso=1;end
p=parametros_bomba_hinf(1);root=fileparts(fileparts(mfilename('fullpath')));h=load(fullfile(root,'resultados','Hinf','controlador_hinf.mat'),'datos');p.h=h.datos;
p.Kp=150;p.Ki=.02;
p.caso_robusto=caso;p.Tg_ref=-20;p.Pmax=p.Pnom;p.dPmax=1;p.Qextra=0;
if caso==3,p.Ce=2*p.Ce;end
if caso==4,p.Ce=2*p.Ce;p.Ke=.8*p.Ke;p.eta=.8*p.eta;p.Cg=.81*p.Cg;p.Ta=30;end
if caso==5,p.Ce=.5*p.Ce;p.Cg=1.19*p.Cg;p.UAj=.8*p.UAj;p.mj=.8*p.mj;p.cp=.9*p.cp;end
p.x0(10)=p.x0(7)+273.15-100/p.Ke; % arranque preparado, gradiente termico de 100 W
p.memh=[p.mem0;zeros(p.h.nx,1);p.h.P0_W];
end
