function sfun_paso_bomba(b)
b.NumDialogPrms=1;b.NumInputPorts=2;b.NumOutputPorts=1;b.SetPreCompPortInfoToDefaults;
b.InputPort(1).Dimensions=10;b.InputPort(2).Dimensions=5;
b.InputPort(1).DirectFeedthrough=true;b.InputPort(2).DirectFeedthrough=true;b.OutputPort(1).Dimensions=10;
p=b.DialogPrm(1).Data;b.SampleTimes=[p.Ts 0];b.SimStateCompliance='DefaultSimState';b.RegBlockMethod('Outputs',@salida);
end
function salida(b)
b.OutputPort(1).Data=paso_bomba_integrada(b.CurrentTime,b.InputPort(1).Data,b.InputPort(2).Data,b.DialogPrm(1).Data);
end
