function [Qe,P,Qc]=bomba_potencia(Te,on,p)
assert(Te>0 && Te<p.Tc-1,'Fuera de dominio termodinamico de la reduccion');
P=on*p.Pnom;
Qe=p.factor_frio*p.eta*P*Te/(p.Tc-Te);
Qc=Qe+P; % balance ideal del ciclo, potencia mecanica
end
