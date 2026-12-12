function ABRIR_PROCESO_HINFINITO(caso)
if nargin<1,caso=1;end
carpeta=fileparts(mfilename('fullpath'));cd(carpeta);addpath(carpeta);
p_robusto=parametros_robusto(caso);assignin('base','p_robusto',p_robusto);
nombre='planta_fermentacion_bomba_hinf';archivo=fullfile(carpeta,[nombre '.slx']);
if bdIsLoaded(nombre)&&~strcmpi(get_param(nombre,'FileName'),archivo)
 assert(strcmp(get_param(nombre,'Dirty'),'off'),'Guarde o cierre cambios del mismo modelo abierto desde otra carpeta.');close_system(nombre,0);
end
if ~exist(archivo,'file'),construir_proceso_hinf();assignin('base','p_robusto',p_robusto);end
open_system(archivo);fprintf('Hinf potencia continua; escenario %d; horizonte 240 h. Pulse Run.\n',caso);
end
