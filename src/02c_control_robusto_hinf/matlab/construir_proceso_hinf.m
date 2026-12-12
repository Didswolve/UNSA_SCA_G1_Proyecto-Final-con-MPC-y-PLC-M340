function nombre=construir_proceso_hinf()
% Planta discretizada por RK4. El controlador de prueba queda fuera de ella.
nombre='planta_fermentacion_bomba_hinf';
carpeta=fileparts(mfilename('fullpath'));addpath(carpeta);
if bdIsLoaded(nombre),close_system(nombre,0);end
new_system(nombre);assignin('base','p_robusto',parametros_robusto(1));
set_param(nombre,'SolverType','Fixed-step','Solver','FixedStepDiscrete','FixedStep','p_robusto.Ts',...
 'StopTime','p_robusto.tf','ReturnWorkspaceOutputs','on');
set_param(nombre,'InitFcn','if ~exist(''p_robusto'',''var''),p_robusto=parametros_robusto(1);end');
add_block('simulink/Discrete/Unit Delay',[nombre '/Estados fisicos y energias'],...
 'InitialCondition','p_robusto.x0','SampleTime','p_robusto.Ts','Position',[80 140 135 190]);
add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function',[nombre '/H infinito potencia y PI mezcla'],...
 'FunctionName','sfun_control_hinf','Parameters','p_robusto','Position',[220 55 420 110]);
add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function',[nombre '/Planta fermentacion tanque chaqueta deposito frigorifico'],...
 'FunctionName','sfun_paso_hinf','Parameters','p_robusto','Position',[490 140 740 215]);
add_line(nombre,'Estados fisicos y energias/1','H infinito potencia y PI mezcla/1','autorouting','on');
add_line(nombre,'Estados fisicos y energias/1','Planta fermentacion tanque chaqueta deposito frigorifico/1','autorouting','on');
add_line(nombre,'H infinito potencia y PI mezcla/1','Planta fermentacion tanque chaqueta deposito frigorifico/2','autorouting','on');
add_line(nombre,'Planta fermentacion tanque chaqueta deposito frigorifico/1','Estados fisicos y energias/1','autorouting','on');
add_block('simulink/Sinks/To Workspace',[nombre '/Registro estados'],'VariableName','x_cierre','SaveFormat','Structure With Time','Position',[245 270 365 300]);
add_block('simulink/Sinks/To Workspace',[nombre '/Registro mandos'],'VariableName','u_cierre','SaveFormat','Structure With Time','Position',[490 55 610 85]);
add_line(nombre,'Estados fisicos y energias/1','Registro estados/1','autorouting','on');
add_line(nombre,'H infinito potencia y PI mezcla/1','Registro mandos/1','autorouting','on');
add_block('simulink/Signal Routing/Demux',[nombre '/Separar estados'],'Outputs','10','Position',[170 350 175 560]);
add_line(nombre,'Estados fisicos y energias/1','Separar estados/1','autorouting','on');
for j=1:10
 if ismember(j,[4 5 6 7])
  titulos={'','','','Sustrato g por L','Etanol g por L','Temperatura cerveza C','Temperatura glicol C'};
  add_block('simulink/Sinks/Scope',[nombre '/' titulos{j}],'Position',[290+160*mod(j-4,2) 350+90*floor((j-4)/2) 350+160*mod(j-4,2) 390+90*floor((j-4)/2)]);
  add_line(nombre,['Separar estados/' num2str(j)],[titulos{j} '/1'],'autorouting','on');
 else
  bn=['Fin ' num2str(j)];add_block('simulink/Sinks/Terminator',[nombre '/' bn],'Position',[210 350+22*j 230 370+22*j]);
  add_line(nombre,['Separar estados/' num2str(j)],[bn '/1'],'autorouting','on');
 end
end
add_block('simulink/Sinks/Scope',[nombre '/Temperatura evaporador Kelvin'],'Position',[650 450 710 490]);
add_line(nombre,'Separar estados/10','Temperatura evaporador Kelvin/1','autorouting','on');
add_block('simulink/Signal Routing/Demux',[nombre '/Separar mandos'],'Outputs','5','Position',[790 45 795 200]);
add_line(nombre,'H infinito potencia y PI mezcla/1','Separar mandos/1','autorouting','on');
for j=1:5
 if j==2 || j==5
  nm='Potencia compresor W';if j==5,nm='Referencia glicol C';end
  add_block('simulink/Sinks/Scope',[nombre '/' nm],'Position',[880 70+35*j 950 100+35*j]);
  add_line(nombre,['Separar mandos/' num2str(j)],[nm '/1'],'autorouting','on');
 else
  nm=['Fin mando ' num2str(j)];add_block('simulink/Sinks/Terminator',[nombre '/' nm],'Position',[835 50+25*j 855 70+25*j]);
  add_line(nombre,['Separar mandos/' num2str(j)],[nm '/1'],'autorouting','on');
 end
end
an=Simulink.Annotation(nombre,sprintf('MODELO ACADEMICO - PRIMER AVANCE\n8 estados fisicos + 2 integrales de verificacion. RK4, Ts=30 s.\nBomba: evaporador termico dinamico + ley frigorifica no lineal; parametros efectivos de diseno.\nHinf fijo: potencia continua limitada. PI externo: mezcla de glicol. Incertidumbres academicas.'));
an.Position=[70 610];
save_system(nombre,fullfile(carpeta,[nombre '.slx']));
end
