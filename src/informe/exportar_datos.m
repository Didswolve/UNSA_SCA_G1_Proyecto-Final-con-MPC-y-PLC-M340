% EXPORTAR_DATOS  Pasa a CSV los resultados guardados en .mat (no recalcula nada).
raiz = fileparts(fileparts(mfilename('fullpath'))); sal = fullfile(fileparts(raiz),'datos');
% Ejecutar probar_mpc_hinf(1:5) antes de exportar las trayectorias.
archivo = fullfile(raiz,'04b_mpc_bomba','resultados_mpc_hinf.mat');
if isfile(archivo)
S = load(archivo); R = S.R;
assert(numel(R)==5 && all(arrayfun(@(r) ~isempty(r.mpc), R)), 'Ejecute probar_mpc_hinf(1:5)');
writetable(S.T,fullfile(fileparts(raiz),'resultados','comparacion_mpc_hinf.csv'));
for c = 1:5
    a = R(c).pi; b = R(c).mpc; m = R(c).pi_medidas;
    T = table(b.t/3600, b.u(:,4), a.x(:,6), m.x(:,6), b.x(:,6), a.x(:,7), b.x(:,7), b.u(:,5), a.u(:,2), b.u(:,2), b.u(:,1), b.z(:,1), b.z(:,2), b.z(:,3), b.x(:,4), b.x(:,5), b.x(:,10)-273.15, b.z(:,5), b.z(:,13), ...
      'VariableNames', {'t_h','ref_C','Tb_PI_C','Tb_PImed_C','Tb_MPC_C','Tg_PI_C','Tg_MPC_C','rg_MPC_C','P_PI_W','P_MPC_W','alpha_MPC','Qfer_W','Qj_W','Qe_W','S_gL','E_gL','Te_C','Tin_C','Ta_C'});
    T{:,:} = round(T{:,:}, 8, 'significant'); writetable(T, fullfile(sal, sprintf('matlab_caso_%d.csv', c)));
end
else
    fprintf('Se conservan las trayectorias CSV existentes. Falta el MAT de los cinco casos.\n');
end
% Las capturas del banco se distribuyen en CSV. Solo se reexportan si existe el MAT.
h = fullfile(raiz,'06b_hil_bomba');
arch = {'lote_240h_simulador\lote_240h_caso_1.mat','plc_simulado_240h'; 'pruebas_plc_real\prueba_corta_3h.mat','plc_real_3h'; ...
        'pruebas_plc_real\corte_caudal.mat','plc_real_corte_caudal'; 'pruebas_plc_real\intento_1_cortado_30h.mat','plc_real_intento_1'; 'pruebas_plc_real\intento_2_cortado_30h.mat','plc_real_intento_2'};
d = dir(fullfile(h,'prueba_corte_caudal','*.mat')); for i=1:numel(d), arch(end+1,:) = {['prueba_corte_caudal\' d(i).name], ['plc_simulado_corte_caudal_' num2str(i)]}; end
for i = 1:size(arch,1)
    archivo = fullfile(h,strrep(arch{i,1},char(92),filesep));
    if ~isfile(archivo), continue; end
    q = load(archivo); f = fieldnames(q); r = q.(f{1}); n = numel(r.t);
    nw = size(r.plc,1); A = [r.t/3600, r.x(:,6), r.u(:,4), r.x(:,7), r.u(:,5), r.u(:,2), r.u(:,1), 1000*r.latencia_s(1:n), r.plc(1:n,3), r.plc(1:n,8)];
    T = array2table(A,'VariableNames',{'t_h','Tb_C','ref_C','Tg_C','rg_C','P_W','alpha','respuesta_ms','etapa','MAST_max_ms'});
    writetable(T, fullfile(sal,[arch{i,2} '.csv']));
    writetable(array2table(r.plc,'VariableNames',{'Val100k','Pot10','Etapa','Ack','Rg1000','Ref1000','Qd10','TMax'}), fullfile(sal,[arch{i,2} '_palabras.csv']));
    fprintf('%s: muestras %d, filas plc %d, campos %s\n', arch{i,2}, n, nw, strjoin(fieldnames(r)',','));
    if isfield(r,'duracion_real_s'), fprintf('   duracion real %.1f s, motivo %s, lat max(todas) %.1f media %.2f\n', r.duracion_real_s, r.motivo, 1000*max(r.latencia_s), 1000*mean(r.latencia_s)); end
end
V = load(fullfile(raiz,'03b_identificacion_bomba','modelo_mpc_Qj.mat')); V = V.R; fid = fopen(fullfile(sal,'validacion_modelo.csv'),'w'); fprintf(fid,'punto,escalon,error_rel_pct,error_Tb_C,error_Tg_C\n');
for pn = {'maduracion','fermentacion'}, M = V.(pn{1}); fprintf('%s x0 %s u0 %s tau_h %s\n A %s\n B %s\n Bd %s\n Qjmax %g\n', pn{1}, mat2str(M.x0',7), mat2str(M.u0',7), mat2str(-1./real(eig(M.A))'/3600,5), mat2str(M.A,5), mat2str(M.B,5), mat2str(M.Bd,5), M.Qj_max);
  for j=1:4, v = M.validacion(j); fprintf(fid,'%s,%s,%.4f,%.5f,%.5f\n', pn{1}, v.escalon, 100*v.error_rel, v.error_Tb_C, v.error_Tg_C);
    if any(j==[1 3]), writetable(array2table([v.t_h, v.yn-v.yn(1,:), v.yl-v.yl(1,:)],'VariableNames',{'t_h','dTb_planta','dTg_planta','dTb_modelo','dTg_modelo'}), fullfile(sal, sprintf('validacion_%s_%d.csv',pn{1},j))); end
  end, end; fclose(fid); type(fullfile(sal,'validacion_modelo.csv'));
fprintf('coherencia %g cumple %d\n', V.coherencia, V.cumple);
D = load(fullfile(raiz,'04b_mpc_bomba','mpc_hinf.mat')); D = D.D;
fprintf('pred %g Qj %g rg %g condH %g\n', D.error_prediccion, D.error_qp_Qj_W, D.error_qp_rg_C, cond(D.H)); disp(D.peso); disp(D.bloques); disp(D.L); disp(D.polos_observador');
