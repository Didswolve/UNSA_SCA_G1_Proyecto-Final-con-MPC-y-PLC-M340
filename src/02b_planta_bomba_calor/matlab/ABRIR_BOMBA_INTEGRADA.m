carpeta=fileparts(mfilename('fullpath'));cd(carpeta);addpath(carpeta);
p_bomba=parametros_bomba(1);nombre='planta_bomba_dinamica_integrada';archivo=fullfile(carpeta,[nombre '.slx']);
if bdIsLoaded(nombre) && ~strcmpi(get_param(nombre,'FileName'),archivo)
 assert(strcmp(get_param(nombre,'Dirty'),'off'),'Guarde o cierre primero los cambios del modelo abierto desde otra carpeta.');close_system(nombre,0);
end
if ~exist(archivo,'file'),construir_bomba_integrada();end
open_system(archivo);
