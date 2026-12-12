function [Qj,Tin,Tr,mfrio] = chaqueta_mezcla_hinf(Tb,Tg,alpha,mj,cp,UA)
% Propuesta de arquitectura, no sustitucion del modelo activo.
% alpha: fraccion de flujo frio del deposito, resto recirculacion de retorno.
% Estados termicos uniformes; chaqueta cuasiestacionaria; mismo cp constante.
validateattributes(alpha,{'numeric'},{'scalar','>=',0,'<=',1});
validateattributes(mj,{'numeric'},{'scalar','nonnegative'});
validateattributes(cp,{'numeric'},{'scalar','positive'});
validateattributes(UA,{'numeric'},{'scalar','positive'});
if mj==0 || alpha==0
 Qj=0;Tin=Tb;Tr=Tb;mfrio=0;return
end
Cd=mj*cp;ef=-expm1(-UA/Cd);
efglobal=alpha*ef/(alpha+(1-alpha)*ef);
Qj=Cd*efglobal*(Tb-Tg);
Tin=Tb-Qj/(Cd*ef);Tr=Tin+Qj/Cd;mfrio=alpha*mj;
end
