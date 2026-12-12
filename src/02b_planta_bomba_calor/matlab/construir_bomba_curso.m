function nombre=construir_bomba_curso()
nombre='bomba_curso_no_lineal';carpeta=fileparts(mfilename('fullpath'));p_bomba=parametros_bomba(1);eq_bomba=linealizar_bomba_curso(p_bomba);
assignin('base','p_bomba',p_bomba);assignin('base','eq_bomba',eq_bomba);
if bdIsLoaded(nombre),close_system(nombre,0);end
new_system(nombre);set_param(nombre,'Solver','ode45','RelTol','1e-8','AbsTol','1e-10','MaxStep','5','StopTime','3600','ReturnWorkspaceOutputs','on');
set_param(nombre,'InitFcn','if ~exist(''p_bomba'',''var''),p_bomba=parametros_bomba(1);end; eq_bomba=linealizar_bomba_curso(p_bomba);');
add_block('simulink/Sources/Step',[nombre '/Potencia compresor W'],'Time','600','Before','eq_bomba.P0_W','After','eq_bomba.P0_W+1','Position',[40 55 100 90]);
add_block('simulink/Sources/Step',[nombre '/Carga termica W'],'Time','1800','Before','eq_bomba.d0_W','After','eq_bomba.d0_W+10','Position',[40 150 100 185]);
add_block('simulink/Signal Routing/Mux',[nombre '/P y carga'],'Inputs','2','Position',[160 65 165 170]);
add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function',[nombre '/Balances no lineales glicol evaporador'],'FunctionName','sfun_bomba_curso','Parameters','p_bomba','Position',[290 65 525 165]);
add_block('simulink/Continuous/Integrator',[nombre '/Estados Tg Te Kelvin'],'InitialCondition','eq_bomba.x0_K','Position',[610 65 665 115]);
add_block('simulink/Sinks/To Workspace',[nombre '/Registro estados'],'VariableName','x_bomba_curso','SaveFormat','Structure With Time','Position',[780 65 900 100]);
add_block('simulink/Sinks/Scope',[nombre '/Temperaturas Kelvin'],'Position',[780 170 850 220]);
add_line(nombre,'Potencia compresor W/1','P y carga/1');add_line(nombre,'Carga termica W/1','P y carga/2');
add_line(nombre,'P y carga/1','Balances no lineales glicol evaporador/2');add_line(nombre,'Balances no lineales glicol evaporador/1','Estados Tg Te Kelvin/1');
add_line(nombre,'Estados Tg Te Kelvin/1','Balances no lineales glicol evaporador/1','autorouting','on');
add_line(nombre,'Estados Tg Te Kelvin/1','Registro estados/1');add_line(nombre,'Estados Tg Te Kelvin/1','Temperaturas Kelvin/1','autorouting','on');
a=Simulink.Annotation(nombre,'MODELO REDUCIDO ACADEMICO - NO IDENTIFICADO DINAMICAMENTE. Estados Tg y Te en K. Entrada P mecanica. Condensacion a Tc fija.');a.Position=[70 300];
save_system(nombre,fullfile(carpeta,[nombre '.slx']));
end
