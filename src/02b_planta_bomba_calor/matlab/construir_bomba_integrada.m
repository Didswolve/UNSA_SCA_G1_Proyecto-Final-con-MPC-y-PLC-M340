function nombre=construir_bomba_integrada()
% Planta discretizada por RK4. El controlador de prueba queda fuera de ella.
nombre='planta_bomba_dinamica_integrada';
carpeta=fileparts(mfilename('fullpath'));addpath(carpeta);
if bdIsLoaded(nombre),close_system(nombre,0);end
new_system(nombre);assignin('base','p_bomba',parametros_bomba(1));
set_param(nombre,'SolverType','Fixed-step','Solver','FixedStepDiscrete','FixedStep','p_bomba.Ts',...
 'StopTime','p_bomba.tf','ReturnWorkspaceOutputs','on');
set_param(nombre,'InitFcn','if ~exist(''p_bomba'',''var''),p_bomba=parametros_bomba(1);end');
add_block('simulink/Discrete/Unit Delay',[nombre '/Estados fisicos y energias'],...
 'InitialCondition','p_bomba.x0','SampleTime','p_bomba.Ts','Position',[80 140 135 190]);
add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function',[nombre '/PI de prueba y supervisor de ciclos'],...
 'FunctionName','sfun_control_bomba','Parameters','p_bomba','Position',[220 55 420 110]);
add_block('simulink/User-Defined Functions/Level-2 MATLAB S-Function',[nombre '/Planta fermentacion tanque chaqueta deposito frigorifico'],...
 'FunctionName','sfun_paso_bomba','Parameters','p_bomba','Position',[490 140 740 215]);
add_line(nombre,'Estados fisicos y energias/1','PI de prueba y supervisor de ciclos/1','autorouting','on');
add_line(nombre,'Estados fisicos y energias/1','Planta fermentacion tanque chaqueta deposito frigorifico/1','autorouting','on');
add_line(nombre,'PI de prueba y supervisor de ciclos/1','Planta fermentacion tanque chaqueta deposito frigorifico/2','autorouting','on');
add_line(nombre,'Planta fermentacion tanque chaqueta deposito frigorifico/1','Estados fisicos y energias/1','autorouting','on');
add_block('simulink/Sinks/To Workspace',[nombre '/Registro estados'],'VariableName','x_cierre','SaveFormat','Structure With Time','Position',[245 270 365 300]);
add_block('simulink/Sinks/To Workspace',[nombre '/Registro mandos'],'VariableName','u_cierre','SaveFormat','Structure With Time','Position',[490 55 610 85]);
add_line(nombre,'Estados fisicos y energias/1','Registro estados/1','autorouting','on');
add_line(nombre,'PI de prueba y supervisor de ciclos/1','Registro mandos/1','autorouting','on');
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
an=Simulink.Annotation(nombre,sprintf('MODELO ACADEMICO - PRIMER AVANCE\n8 estados fisicos + 2 integrales de verificacion. RK4, Ts=30 s.\nBomba: evaporador termico dinamico + ley frigorifica no lineal; parametros efectivos de diseno.\nPI solo para ensayos. MPC/PLC/HIL corresponden a la siguiente etapa.'));
an.Position=[70 610];
save_system(nombre,fullfile(carpeta,[nombre '.slx']));
end
