function VERIFICAR_HINF_PROCESO()
carpeta=fileparts(mfilename('fullpath'));cd(carpeta);addpath(carpeta);root=fileparts(carpeta);dest=fullfile(root,'resultados','Hinf');
diary(fullfile(dest,'verificacion.log'));diary on;
try
 for caso=1:5
  fprintf('HINF MATLAB CASO %d\n',caso);p=parametros_robusto(caso);r=simular_proceso_hinf(p);v=metricas_proceso_hinf(r);vv(caso)=v;
  save(fullfile(dest,sprintf('caso_%d.mat',caso)),'r','v');disp(v);drawnow;
 end
 load(fullfile(dest,'caso_5.mat'),'r');fino=simular_proceso_hinf(r.p,2);
 ref=struct('error_Tb_C',max(abs(r.x(:,6)-fino.x(:,6))),'error_Tg_C',max(abs(r.x(:,7)-fino.x(:,7))),'error_Te_K',max(abs(r.x(:,10)-fino.x(:,10))));
 ref.cumple=ref.error_Tb_C<.01&&ref.error_Tg_C<.01&&ref.error_Te_K<.05;
 nombre=construir_proceso_hinf();
 for caso=[1 5]
  fprintf('HINF SIMULINK CASO %d\n',caso);load(fullfile(dest,sprintf('caso_%d.mat',caso)),'r');entrada=Simulink.SimulationInput(nombre);entrada=entrada.setVariable('p_robusto',r.p);out=sim(entrada);
  e=struct('caso',caso,'error_estados',max(abs(out.x_cierre.signals.values-r.x),[],'all'),'error_mandos',max(abs(out.u_cierre.signals.values-r.u),[],'all'));
  e.cumple=e.error_estados<1e-6&&e.error_mandos<1e-8;ee(caso)=e;save(fullfile(dest,sprintf('simulink_%d.mat',caso)),'e');disp(e);
 end
 ee=ee([1 5]);h=load(fullfile(dest,'controlador_hinf.mat'),'datos');
 resumen=struct('escenarios',vv,'refinamiento',ref,'equivalencia',ee,'gamma',h.datos.gamma,...
  'margen_robusto_lineal_inferior',h.datos.margen_estabilidad_inferior,...
  'cumple_desempeno_robusto_lineal',h.datos.margen_desempeno_inferior>1,...
  'garantia_variacion_temporal_arbitraria',false,'validacion_fisica',false,...
  'cumple_pruebas',all([vv.cumple])&&ref.cumple&&all([ee.cumple])&&h.datos.cumple_lineal);
 save(fullfile(dest,'resumen.mat'),'resumen');fid=fopen(fullfile(dest,'resumen.json'),'w');fprintf(fid,'%s',jsonencode(resumen,PrettyPrint=true));fclose(fid);
 for caso=[1 5]
  load(fullfile(dest,sprintf('caso_%d.mat',caso)),'r');f=figure('Visible','off');tiledlayout(4,1);
  nexttile;plot(r.t/3600,[r.x(:,6) r.u(:,4)]);ylabel('Cerveza C');legend('Tb','Ref');grid on;
  nexttile;plot(r.t/3600,[r.x(:,7) r.u(:,5)]);ylabel('Glicol C');legend('Tg','Ref');grid on;
  nexttile;plot(r.t/3600,r.u(:,2));ylabel('Potencia W');grid on;
  nexttile;plot(r.t/3600,r.z(:,[1 2 12]));ylabel('Carga W');xlabel('Tiempo h');legend('Qfer','Qj','Qextra');grid on;
  exportgraphics(f,fullfile(dest,sprintf('resultado_caso_%d.png',caso)),'Resolution',150);close(f);
 end
 disp(resumen);fprintf('HINF_ENSAYOS_TERMINADOS cumple=%d\n',resumen.cumple_pruebas);
catch er
 fid=fopen(fullfile(dest,'ERROR_VERIFICACION.txt'),'w');fprintf(fid,'%s',getReport(er,'extended'));fclose(fid);disp(getReport(er,'extended'));
end
diary off;

end
