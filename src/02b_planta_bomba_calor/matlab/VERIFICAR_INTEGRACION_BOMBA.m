carpeta=fileparts(mfilename('fullpath'));addpath(carpeta);root=fileparts(carpeta);
dest=fullfile(root,'resultados','Verificacion_2026_11_24');if ~exist(dest,'dir'),mkdir(dest);end
diary(fullfile(dest,'ejecucion.log'));diary on;
try
 p=parametros_bomba(1);modelo=linealizar_bomba_curso(p);disp(modelo);save(fullfile(dest,'linealizacion.mat'),'modelo');
 for caso=1:5
  fprintf('INTEGRACION MATLAB %d\n',caso);p=parametros_bomba(caso);r=simular_bomba_integrada(p);
  x=r.x;z=r.z;u=r.u;
  v=struct('caso',caso,'error_Tb_C',max(abs(x(:,6)-u(:,4))),...
   'Tg_min_C',min(x(:,7)),'Tg_max_C',max(x(:,7)),'Te_min_C',min(x(:,10))-273.15,...
   'Te_max_C',max(x(:,10))-273.15,'Tb_final_C',x(end,6),'Pmax_W',max(z(:,4)),...
   'residuo_energia_J',max(abs(p.Cb*(x(:,6)-x(1,6))+p.Cg*(x(:,7)-x(1,7))+p.Ce*(x(:,10)-x(1,10))-x(:,9))),...
   'residuo_biologico_J',max(abs(p.Hfer*p.V_L*(p.S0-x(:,4))-x(:,8))),...
   'residuo_ciclo_W',max(abs(z(:,11)-z(:,3)-z(:,4))));
  trans=find(diff(u(:,2))~=0)+1;dur=diff(r.t(trans));tipo=u(trans(1:end-1),2);
  v.min_on_s=min(dur(tipo==1));v.min_off_s=min(dur(tipo==0));
  v.criterios=struct('finitos',all(isfinite(x),'all'),'dominio',all(x(:,10)>0&x(:,10)<p.Tc-1),...
   'concentraciones',min(x(:,1:5),[],'all')>=-1e-8,'seguimiento',v.error_Tb_C<.1,...
   'final',abs(v.Tb_final_C+1.5)<.1,'energia',v.residuo_energia_J<.01&&v.residuo_biologico_J<.01,...
   'ciclo',v.residuo_ciclo_W<1e-8,'glicol',v.Tg_min_C>-23&&v.Tg_max_C<-18,...
   'tiempos',v.min_on_s>=p.ton_min&&v.min_off_s>=p.toff_min);
  v.cumple=all(structfun(@logical,v.criterios));vv(caso)=v;save(fullfile(dest,sprintf('caso_%d.mat',caso)),'r','v');disp(v);drawnow;
 end
 load(fullfile(dest,'caso_1.mat'),'r');nominal=r;fino=simular_bomba_integrada(r.p,2);
 ref=struct('error_Tb_C',max(abs(r.x(:,6)-fino.x(:,6))),...
  'error_Tg_C',max(abs(r.x(:,7)-fino.x(:,7))),'error_Te_K',max(abs(r.x(:,10)-fino.x(:,10))));
 ref.cumple=ref.error_Tb_C<.01&&ref.error_Tg_C<.2&&ref.error_Te_K<1;
 nombre=construir_bomba_integrada();
 for caso=[1 4]
  fprintf('INTEGRACION SIMULINK %d\n',caso);load(fullfile(dest,sprintf('caso_%d.mat',caso)),'r');
  entrada=Simulink.SimulationInput(nombre);entrada=entrada.setVariable('p_bomba',r.p);out=sim(entrada);
  e=struct('caso',caso,'error_estados',max(abs(out.x_cierre.signals.values-r.x),[],'all'),...
   'error_mandos',max(abs(out.u_cierre.signals.values-r.u),[],'all'));
  e.cumple=e.error_estados<1e-6&&e.error_mandos<1e-9;ee(caso)=e;save(fullfile(dest,sprintf('simulink_%d.mat',caso)),'out','e');disp(e);
 end
 ee=ee([1 4]);resumen=struct('modelo',modelo,'escenarios',vv,'refinamiento',ref,'equivalencia',ee,...
  'parametros_dinamicos_identificados',false,'validacion_fisica',false,...
  'cumple_numerico',modelo.cumple&&all([vv.cumple])&&ref.cumple&&all([ee.cumple]));
 save(fullfile(dest,'resumen.mat'),'resumen');fid=fopen(fullfile(dest,'resumen.json'),'w');fprintf(fid,'%s',jsonencode(resumen,PrettyPrint=true));fclose(fid);
 f=figure('Visible','off');tiledlayout(4,1);nexttile;plot(nominal.t/3600,[nominal.x(:,6) nominal.u(:,4)]);ylabel('Cerveza C');legend('Tb','Ref');grid on;
 nexttile;plot(nominal.t/3600,nominal.x(:,7));ylabel('Glicol C');grid on;
 nexttile;plot(nominal.t/3600,nominal.x(:,10)-273.15);ylabel('Evaporador C');grid on;
 nexttile;plot(nominal.t/3600,nominal.z(:,[3 10]));ylabel('W');xlabel('h');legend('Qe ciclo','Qge glicol');grid on;exportgraphics(f,fullfile(dest,'proceso_bomba_dinamica.png'),'Resolution',160);close(f);
 disp(resumen);fprintf('INTEGRACION_FINALIZADA\n');
catch err
 fid=fopen(fullfile(dest,'ERROR.txt'),'w');fprintf(fid,'%s',getReport(err,'extended'));fclose(fid);disp(getReport(err,'extended'));
end
diary off;
