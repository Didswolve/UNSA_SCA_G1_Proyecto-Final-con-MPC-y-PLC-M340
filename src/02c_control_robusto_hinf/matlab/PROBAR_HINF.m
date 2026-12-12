function PROBAR_HINF()
carpeta=fileparts(mfilename('fullpath'));cd(carpeta);addpath(carpeta);dest=fullfile(fileparts(carpeta),'resultados','Hinf');
try
 p=parametros_robusto(1);p.tf=24*3600;r=simular_proceso_hinf(p);v=metricas_proceso_hinf(r);save(fullfile(dest,'piloto.mat'),'r','v');
 fid=fopen(fullfile(dest,'piloto.json'),'w');fprintf(fid,'%s',jsonencode(v,PrettyPrint=true));fclose(fid);disp(v);
catch er
 fid=fopen(fullfile(dest,'ERROR_PILOTO.txt'),'w');fprintf(fid,'%s',getReport(er,'extended'));fclose(fid);disp(getReport(er,'extended'));
end

end
