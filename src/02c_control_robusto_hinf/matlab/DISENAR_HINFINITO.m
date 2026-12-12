function DISENAR_HINFINITO()
carpeta=fileparts(mfilename('fullpath'));cd(carpeta);addpath(carpeta);root=fileparts(carpeta);dest=fullfile(root,'resultados','Hinf');if ~exist(dest,'dir'),mkdir(dest);end
diary(fullfile(dest,'sintesis.log'));diary on;
try
 assert(license('test','Robust_Toolbox'),'Se necesita Robust Control Toolbox para sintetizar, no para ejecutar el controlador guardado.');
 p=parametros_bomba_hinf(1);Ts=p.Ts;Tg0=253.15;Q0=200;Te0=Tg0-Q0/p.Ke;
 P0=Q0*(p.Tc-Te0)/(p.eta*Te0);d0=Q0-p.UAg*(p.Ta+273.15-Tg0);
 a=p.Ke/p.Cg;b=p.Ke/p.Ce;c=p.UAg/p.Cg;k=p.eta*Te0/(p.Ce*(p.Tc-Te0));kp=p.eta*p.Tc/(p.Ce*(p.Tc-Te0)^2);
 A=[-a-c a;b -b-P0*kp];B=[0;-k];C=[1 0];G=ss(A,B,C,0);
 Pscale=200;Tscale=1;Gs=G*Pscale/Tscale;s=tf('s');
 % Rechazo lento de carga y atenuacion a alta frecuencia, variables escaladas.
 W1=(s/2+1/1200)/(s+.001/1200);W2=.10;W3=(s/.002+.1)/(s/.02+1);
 fprintf('SINTETIZANDO HINF\n');
 [K,CL,gamma]=mixsyn(Gs,W1,W2,W3);K=ss(K);Kd=c2d(K,Ts,'tustin');fprintf('SINTESIS LISTA gamma=%.6f\n',gamma);
 [Ak,Bk,Ck,Dk]=ssdata(Kd);
 % Familia de Jacobianos en la misma referencia; offsets se tratan como carga.
 Ce=ureal('Ce',p.Ce,'Range',[.5*p.Ce 2*p.Ce]);Ke=ureal('Ke',p.Ke,'Percentage',20);
 eta=ureal('eta',p.eta,'Percentage',20);Tc=ureal('Tc',p.Tc,'PlusMinus',5);Cg=ureal('Cg',p.Cg,'Percentage',19);
 au=Ke/Cg;bu=Ke/Ce;cu=p.UAg/Cg;ku=eta*Te0/(Ce*(Tc-Te0));kpu=eta*Tc/(Ce*(Tc-Te0)^2);
 Gu=ss([-au-cu au;bu -bu-P0*kpu],[0;-ku],C,0)*Pscale/Tscale;
 Su=feedback(1,Gu*K);Tu=1-Su;M=[W1*Su;W2*K*Su;W3*Tu];
 fprintf('ESTABILIDAD ROBUSTA\n');[stab,wcu,stabinfo]=robuststab(Su);fprintf('MARGEN ESTABILIDAD %.6f\n',stab.LowerBound);fprintf('DESEMPENO ROBUSTO\n');[perf,wcp,perfinfo]=robustperf(M);
 % Familia discreta: 100 muestras aleatorias (no garantia exhaustiva), planta ZOH.
 rng(2411);familia=usample(Gu,100);pmax=-Inf;
 for j=1:100,gd=c2d(familia(:,:,j),Ts,'zoh');pmax=max(pmax,max(abs(pole(feedback(gd*Kd,1)))));end
 datos=struct('Ts',Ts,'Tg0_K',Tg0,'Te0_K',Te0,'P0_W',P0,'d0_W',d0,'Pscale',Pscale,'Tscale',Tscale,...
 'Ak',Ak,'Bk',Bk,'Ck',Ck,'Dk',Dk,'nx',size(Ak,1),'gamma',gamma,'A',A,'B',B,'C',C,...
 'margen_estabilidad_inferior',stab.LowerBound,'margen_estabilidad_superior',stab.UpperBound,...
 'margen_desempeno_inferior',perf.LowerBound,'margen_desempeno_superior',perf.UpperBound,...
 'radio_polos_100_muestras_discretas',pmax,'Pmin',0,'Pmax',p.Pnom,'dPmax_Ws',1,...
 'formula','P=P0+Pscale*K(z)*(Tg_ref-Tg_medida)/Tscale');
 datos.cumple_lineal=stab.LowerBound>1&&pmax<1;
 save(fullfile(dest,'controlador_hinf.mat'),'datos','K','Kd','G','Gs','W1','W2','W3','Gu','stab','perf','wcu','wcp');
 fid=fopen(fullfile(dest,'controlador_hinf.json'),'w');fprintf(fid,'%s',jsonencode(datos,PrettyPrint=true));fclose(fid);disp(datos);fprintf('SINTESIS_HINF_TERMINADA\n');
catch er
 fid=fopen(fullfile(dest,'ERROR_SINTESIS.txt'),'w');fprintf(fid,'%s',getReport(er,'extended'));fclose(fid);disp(getReport(er,'extended'));
end
diary off;

end
