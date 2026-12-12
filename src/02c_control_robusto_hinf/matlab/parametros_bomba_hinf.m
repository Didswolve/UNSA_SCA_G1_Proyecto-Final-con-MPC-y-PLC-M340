function p=parametros_bomba_hinf(caso)
if nargin<1,caso=1;end
p=parametros_base_hinf(caso);
% REDUCCION ACADEMICA: Ce, Te0 y Tc NO identificados experimentalmente.
p.Ce=10000;p.Tc=40+273.15;p.Te_diseno=-30+273.15;
p.Pnom=505.670073795377;p.Qnom=474.43343629370139;
p.Ke=p.Qnom/(253.15-p.Te_diseno);
p.eta=(p.Qnom/p.Pnom)*(p.Tc-p.Te_diseno)/p.Te_diseno;
p.Ts=30;p.rampa_arranque_s=0; % la inercia se representa con Ce
if caso==4,p.Ce=2*p.Ce;p.Ke=.8*p.Ke;end
if caso==5,p.Ce=.5*p.Ce;p.Tc=p.Tc+5;end
% Te se conserva como estado 10 en K. Tb y Tg siguen en grados C.
p.x0=[p.x0;253.15]; % evaporador inicialmente equilibrado con deposito
end
