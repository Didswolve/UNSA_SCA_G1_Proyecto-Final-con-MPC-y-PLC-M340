function p=parametros_base_hinf(escenario)
if nargin==0,escenario=1;end
root=fileparts(fileparts(mfilename('fullpath')));z=load(fullfile(root,'resultados','Dimensionamiento_2026_11_04','dimensionamiento.mat'));d=z.d;
p=struct('escenario',escenario,'Ts',30,'tf',240*3600,'S0',130,'Cb',400000,'Cg',d.Cg_JK,'V_L',100,...
 'cp',d.cp_efectivo_frio_JkgK,'mj',.2,'UAj',210,'UAb',2.2222222222,'UAg',1,'Ta',20,'Qbombas',30,...
 'Hfer',587,'factor_bio',1,'factor_frio',1,'rampa_arranque_s',0,'ton_min',600,'toff_min',300,...
 'Tg_on',-19,'Tg_off',-21,'Kp',100,'Ki',.01,'Tb_inicial',13,'fraccion_fin',.001);
p.AB=[33.82 -10033.28;108.31 -31934.09;-41.92 11654.64;3.27 -1267.24;130.16 -38313;30.72 -9501.54;-119.63 34203.95];
p.Tg_mapa=d.Tg_mapa_C(:);p.Q_mapa=d.Qon_mapa_W(:);
% Wcomp medido en los mismos ensayos de N=40 Hz y Av=50%.
a=jsondecode(fileread(fullfile(root,'resultados','Capacidad_2026_11_04','mapa_capacidad.json')));
b=jsondecode(fileread(fullfile(root,'resultados','Capacidad_Extremos_2026_11_04','mapa_capacidad.json')));
v=[a;b];sel=([v.N_Hz]==40)&([v.Av_pct]==50);vv=v(sel);[~,ix]=sort([vv.Tg_C]);p.W_mapa=[vv(ix).Wcomp_final]';
switch escenario
 case 2,p.Ta=30;
 case 3,p.S0=150;
 case 4,p.UAj=.8*p.UAj;p.mj=.8*p.mj;p.cp=.9*p.cp;p.Cg=.81*p.Cg;p.factor_frio=.8;p.rampa_arranque_s=120;p.Ta=30;
 case 5,p.factor_bio=1.2;p.Cb=1.2*p.Cb;p.Ta=30;
end
% Siete estados fisicos + dos acumuladores de energia de verificacion.
p.x0=[.08;1.92;2;p.S0;0;p.Tb_inicial;-20;0;0];
p.mem0=[0;-p.toff_min;-1;0;-p.Ts]; % on,ultima conmutacion,inicio frio,I,last_time
end
