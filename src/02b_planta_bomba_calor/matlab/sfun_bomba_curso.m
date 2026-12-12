function sfun_bomba_curso(b)
b.NumDialogPrms=1;b.NumInputPorts=2;b.NumOutputPorts=1;b.SetPreCompPortInfoToDefaults;
b.InputPort(1).Dimensions=2;b.InputPort(2).Dimensions=2;b.InputPort(1).DirectFeedthrough=true;b.InputPort(2).DirectFeedthrough=true;
b.OutputPort(1).Dimensions=2;b.SampleTimes=[0 0];b.RegBlockMethod('Outputs',@salida);
end
function salida(b)
v=b.InputPort(2).Data;b.OutputPort(1).Data=bomba_curso_rhs(b.InputPort(1).Data,v(1),v(2),b.DialogPrm(1).Data);
end
