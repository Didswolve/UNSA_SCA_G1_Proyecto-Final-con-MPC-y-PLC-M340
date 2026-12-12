function sfun_control_bomba(b)
b.NumDialogPrms=1;b.NumInputPorts=1;b.NumOutputPorts=1;b.SetPreCompPortInfoToDefaults;
b.InputPort(1).Dimensions=10;b.InputPort(1).DirectFeedthrough=true;b.OutputPort(1).Dimensions=5;
p=b.DialogPrm(1).Data;b.SampleTimes=[p.Ts 0];b.SimStateCompliance='DefaultSimState';
b.RegBlockMethod('PostPropagationSetup',@memoria);b.RegBlockMethod('InitializeConditions',@iniciar);
b.RegBlockMethod('Outputs',@salida);b.RegBlockMethod('Update',@actualizar);
end
function memoria(b)
b.NumDworks=1;b.Dwork(1).Name='Supervisor';b.Dwork(1).Dimensions=5;b.Dwork(1).DatatypeID=0;b.Dwork(1).Complexity='Real';b.Dwork(1).UsedAsDiscState=true;
end
function iniciar(b)
b.Dwork(1).Data=b.DialogPrm(1).Data.mem0;
end
function salida(b)
u=control_cierre(b.CurrentTime,b.InputPort(1).Data,b.Dwork(1).Data,b.DialogPrm(1).Data);b.OutputPort(1).Data=u;
end
function actualizar(b)
[~,m]=control_cierre(b.CurrentTime,b.InputPort(1).Data,b.Dwork(1).Data,b.DialogPrm(1).Data);b.Dwork(1).Data=m;
end
