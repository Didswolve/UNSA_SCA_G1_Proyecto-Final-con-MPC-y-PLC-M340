function salida = exportar_datos(origen)
% EXPORTAR_DATOS  Una carpeta de CSV independiente por cada llamada.
%   salida = exportar_datos(R)                   registro devuelto por hil_mpc
%   salida = exportar_datos(rutaMAT)             resultado R o parcial Rp
%   salida = exportar_datos()                    cinco casos calculados en MATLAB
raiz = fileparts(fileparts(mfilename('fullpath')));
utc = char(datetime('now','TimeZone','UTC','Format','yyyyMMdd''T''HHmmssSSS''Z'''));
salida = fullfile(fileparts(raiz), 'ensayos_locales', ...
    ['csv_' utc '_' char(java.util.UUID.randomUUID())]);
sal = fullfile(salida, 'datos');
resultados = fullfile(salida, 'resultados');
if nargin == 0
    archivo = fullfile(raiz, '04b_mpc_bomba', 'resultados_mpc_hinf.mat');
    assert(isfile(archivo), 'Falta el MAT. Ejecute probar_mpc_hinf(1:5).');
    S = load(archivo, 'R', 'T');
    assert(numel(S.R)==5 && all(arrayfun(@(r) ~isempty(r.mpc), S.R)) ...
        && height(S.T)==20, 'Se requieren los cinco casos y sus cuatro estrategias.');
    fprintf('Simulaciones de origen: %s\n', archivo);
    meta = struct('tipo','simulacion_matlab','exportacion_utc',utc);
else
    if isstruct(origen)
        r = origen;
    else
        assert(isfile(origen), 'El archivo de captura no existe.');
        fprintf('Captura de origen: %s\n', origen);
        captura = load(origen);
        assert(xor(isfield(captura,'R'),isfield(captura,'Rp')), ...
            'El MAT debe contener una unica captura R o Rp.');
        if isfield(captura,'R'), r = captura.R; else, r = captura.Rp; end
    end
    campos = {'caso','t','x','u','plc','latencia_s'};
    assert(isstruct(r) && isscalar(r) && all(isfield(r,campos)), 'Se necesita una captura HIL.');
    n = numel(r.t);
    assert(n > 0 && size(r.x,1)==n && size(r.u,1)==n && size(r.plc,2)==8 ...
        && size(r.plc,1)==n+(r.plc(end,3)==4) && numel(r.latencia_s)>=n, ...
        'Longitudes incompatibles entre la serie y las palabras del PLC.');
    meta = struct('tipo','captura_hil','exportacion_utc',utc,'caso',r.caso, ...
        'filas_termicas',n,'filas_plc',size(r.plc,1),'etapa_final',r.plc(end,3));
    if isfield(r, 'registro')
        meta.registro = r.registro;
        if isfield(meta.registro,'corte_k') && isinf(meta.registro.corte_k)
            meta.registro.corte_k = 'sin_corte';
        end
    else
        meta.registro = struct('equipo','sin_identificar','cliente_sha256','desconocido');
    end
    if isfield(r, 'motivo'), meta.motivo = r.motivo; else, meta.motivo = 'parcial'; end
    if isfield(r, 'duracion_real_s'), meta.duracion_real_s = r.duracion_real_s; end
end

nuevo = java.io.File(salida);
assert(nuevo.mkdirs(), 'No se pudo crear una carpeta exclusiva para la exportacion.');
mkdir(sal); mkdir(resultados);
if nargin == 0
    simulaciones(S, raiz, sal, resultados);
else
    captura_hil(r, sal);
end
% El manifiesto se escribe al final para reconocer una exportacion completa.
fid = fopen(fullfile(salida,'registro.json'),'w','n','UTF-8');
assert(fid ~= -1, 'No se pudo guardar la ficha de exportacion.');
cerrar = onCleanup(@() fclose(fid));
fprintf(fid,'%s\n',jsonencode(meta,'PrettyPrint',true));
fprintf('Exportacion guardada en %s\n', salida);
end

function captura_hil(r, sal)
n = numel(r.t);
lat = r.latencia_s(:);
A = [r.t(:)/3600, r.x(:,6), r.u(:,4), r.x(:,7), r.u(:,5), r.u(:,2), r.u(:,1), ...
    1000*lat(1:n), r.plc(1:n,3), r.plc(1:n,8)];
T = array2table(A,'VariableNames',{'t_h','Tb_C','ref_C','Tg_C','rg_C', ...
    'P_W','alpha','respuesta_ms','etapa','MAST_max_ms'});
W = array2table(r.plc,'VariableNames',{'Val100k','Pot10','Etapa','Ack', ...
    'Rg1000','Ref1000','Qd10','TMax'});
writetable(T,fullfile(sal,'captura.csv'));
writetable(W,fullfile(sal,'captura_palabras.csv'));
end

function simulaciones(S, raiz, sal, resultados)
R = S.R;
writetable(S.T,fullfile(resultados,'comparacion_mpc_hinf.csv'));
for c = 1:5
    a = R(c).pi; b = R(c).mpc; m = R(c).pi_medidas;
    T = table(b.t/3600, b.u(:,4), a.x(:,6), m.x(:,6), b.x(:,6), a.x(:,7), b.x(:,7), b.u(:,5), a.u(:,2), b.u(:,2), b.u(:,1), b.z(:,1), b.z(:,2), b.z(:,3), b.x(:,4), b.x(:,5), b.x(:,10)-273.15, b.z(:,5), b.z(:,13), ...
      'VariableNames', {'t_h','ref_C','Tb_PI_C','Tb_PImed_C','Tb_MPC_C','Tg_PI_C','Tg_MPC_C','rg_MPC_C','P_PI_W','P_MPC_W','alpha_MPC','Qfer_W','Qj_W','Qe_W','S_gL','E_gL','Te_C','Tin_C','Ta_C'});
    T{:,:} = round(T{:,:}, 8, 'significant'); writetable(T, fullfile(sal, sprintf('matlab_caso_%d.csv', c)));
end

datos = load(fullfile(raiz,'03b_identificacion_bomba','modelo_mpc_Qj.mat'),'R');
fid = fopen(fullfile(sal,'validacion_modelo.csv'),'w');
assert(fid ~= -1, 'No se pudo crear validacion_modelo.csv.');
cerrar = onCleanup(@() fclose(fid));
fprintf(fid,'punto,escalon,error_rel_pct,error_Tb_C,error_Tg_C\n');
for pn = {'maduracion','fermentacion'}
    M = datos.R.(pn{1});
    for j = 1:4
        v = M.validacion(j);
        fprintf(fid,'%s,%s,%.4f,%.5f,%.5f\n', pn{1}, v.escalon, 100*v.error_rel, ...
            v.error_Tb_C, v.error_Tg_C);
        if any(j == [1 3])
            cambios = [v.t_h, v.yn-v.yn(1,:), v.yl-v.yl(1,:)];
            tabla = array2table(cambios,'VariableNames', ...
                {'t_h','dTb_planta','dTg_planta','dTb_modelo','dTg_modelo'});
            writetable(tabla, fullfile(sal, sprintf('validacion_%s_%d.csv',pn{1},j)));
        end
    end
end
end
