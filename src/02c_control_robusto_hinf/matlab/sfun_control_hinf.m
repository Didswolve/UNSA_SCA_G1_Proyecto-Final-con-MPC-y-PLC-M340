function sfun_control_hinf(b)
b.NumDialogPrms=1;b.NumInputPorts=1;b.NumOutputPorts=1;b.SetPreCompPortInfoToDefaults;
b.InputPort(1).Dimensions=10;b.InputPort(1).DirectFeedthrough=true;b.OutputPort(1).Dimensions=5;
p=b.DialogPrm(1).Data;b.SampleTimes=[p.Ts 0];b.SimStateCompliance='DefaultSimState';
b.RegBlockMethod('PostPropagationSetup',@memoria);b.RegBlockMethod('InitializeConditions',@iniciar);
b.RegBlockMethod('Outputs',@salida);b.RegBlockMethod('Update',@actualizar);
end
function memoria(b)
b.NumDworks=1;b.Dwork(1).Name='Supervisor';b.Dwork(1).Dimensions=6+b.DialogPrm(1).Data.h.nx;b.Dwork(1).DatatypeID=0;b.Dwork(1).Complexity='Real';b.Dwork(1).UsedAsDiscState=true;
end
function iniciar(b)
b.Dwork(1).Data=b.DialogPrm(1).Data.memh;
end
function salida(b)
u=control_hinf_proceso(b.CurrentTime,b.InputPort(1).Data,b.Dwork(1).Data,b.DialogPrm(1).Data);b.OutputPort(1).Data=u;
end
function actualizar(b)
[~,m]=control_hinf_proceso(b.CurrentTime,b.InputPort(1).Data,b.Dwork(1).Data,b.DialogPrm(1).Data);b.Dwork(1).Data=m;
end
