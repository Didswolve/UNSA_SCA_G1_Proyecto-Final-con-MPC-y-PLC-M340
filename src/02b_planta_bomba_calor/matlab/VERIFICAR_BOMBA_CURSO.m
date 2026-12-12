carpeta=fileparts(mfilename('fullpath'));addpath(carpeta);dest=fullfile(fileparts(carpeta),'resultados','Verificacion_2026_11_24');
try
 construir_bomba_integrada();
 nombre=construir_bomba_curso();out_curso=sim(nombre);p=parametros_bomba(1);s=linealizar_bomba_curso(p);
 ts=out_curso.x_bomba_curso.time;xs=out_curso.x_bomba_curso.signals.values;
 % Solucion independiente del esquema Simulink, con eventos de entrada explicitos.
 breaks=[0 600 1800 3600];xx=s.x0_K;err=0;
 for j=1:3
  P=s.P0_W+(j>=2);d=s.d0_W+10*(j>=3);sel=ts>=breaks(j)&ts<=breaks(j+1);tt=unique([breaks(j);ts(sel);breaks(j+1)]);
  [tm,ym]=ode45(@(t,x)bomba_curso_rhs(x,P,d,p),tt,xx,odeset('RelTol',1e-10,'AbsTol',1e-12));
  err=max(err,max(abs(interp1(tm,ym,ts(sel))-xs(sel,:)),[],'all'));xx=ym(end,:)';
 end
 v=struct('error_max_K',err,'criterio_K',1e-4,'cumple',err<1e-4);save(fullfile(dest,'bomba_curso_simulink.mat'),'out_curso','s','v');
 fid=fopen(fullfile(dest,'bomba_curso_simulink.json'),'w');fprintf(fid,'%s',jsonencode(v,PrettyPrint=true));fclose(fid);disp(v);
catch er
 fid=fopen(fullfile(dest,'ERROR_CURSO.txt'),'w');fprintf(fid,'%s',getReport(er,'extended'));fclose(fid);disp(getReport(er,'extended'));
end
