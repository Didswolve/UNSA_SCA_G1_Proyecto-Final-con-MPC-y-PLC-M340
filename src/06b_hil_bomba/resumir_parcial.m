function R = resumir_parcial(archivo, h_fin)
% RESUMIR_PARCIAL  Selecciona un intervalo en una copia parcial concreta.
% Ejemplo: resumir_parcial(fullfile(carpeta,'parcial_k01200.mat'), 5)
assert((ischar(archivo) || isstring(archivo)) && isfile(archivo), 'Indique la ruta de un MAT parcial.');
S = load(archivo, 'Rp');
assert(isfield(S,'Rp'), 'El archivo elegido no contiene una captura parcial Rp.');
R = S.Rp; caso = R.caso;
validateattributes(h_fin, {'numeric'}, {'scalar', 'positive', 'finite'});
assert(R.t(end)/3600 >= h_fin, 'Solo hay %.1f h guardadas', R.t(end)/3600);
m = find(R.t <= h_fin*3600, 1, 'last');
assert(m >= 2, 'El tramo debe abarcar al menos un intervalo de control.');
for c = {'t','x','u','plc','latencia_s'}, R.(c{1}) = R.(c{1})(1:m,:); end
h = R.t/3600; e = R.x(:,6) - R.u(:,4); Ts = R.t(2) - R.t(1);
fprintf('Caso %d: %.1f h simuladas (tramo parcial), etapas vistas: %s\n', caso, h(end), mat2str(unique(R.plc(:,3))'));
fprintf('Error de cerveza: maximo %.4f C en t = %.1f h, RMSE %.5f C\n', max(abs(e)), h(find(abs(e) == max(abs(e)), 1)), sqrt(mean(e.^2)));
fprintf('Glicol %.2f a %.2f C | compresor %.2f kWh | cerveza final %.3f C\n', min(R.x(:,7)), max(R.x(:,7)), sum(R.u(1:end-1,2))*Ts/3.6e6, R.x(end,6));
fprintf('Respuesta del PLC: media %.0f ms, maxima %.0f ms\n', 1000*mean(R.latencia_s), 1000*max(R.latencia_s));
referencia = fullfile(fileparts(fileparts(mfilename('fullpath'))), '04b_mpc_bomba', 'resultados_mpc_hinf.mat');
if isfile(referencia)
    fprintf('Referencia local para la comparacion: %s\n', referencia);
    A = load(referencia, 'R');
    if numel(A.R) >= caso && ~isempty(A.R(caso).mpc) && size(A.R(caso).mpc.x,1) >= m
        a = A.R(caso).mpc;
        fprintf('Frente a la simulacion solo MATLAB, mismo tramo: Tb %.4f C, Tg %.4f C, P %.1f W de diferencia maxima\n', ...
            max(abs(a.x(1:m,6)-R.x(:,6))), max(abs(a.x(1:m,7)-R.x(:,7))), max(abs(a.u(1:m,2)-R.u(:,2))));
    else
        warning('La referencia guardada no cubre este caso o tramo.');
    end
end
R.motivo = sprintf('tramo parcial hasta K=%d', m-1);
if ~isfield(R, 'registro')
    R.registro = struct('equipo','sin_identificar','caso',caso);
end
R.registro.k_fin_tramo = m-1;
raiz = fileparts(fileparts(fileparts(mfilename('fullpath'))));
salida = fullfile(raiz, 'ensayos_locales', ['tramo_' char(java.util.UUID.randomUUID())]);
directorio = java.io.File(salida);
assert(directorio.mkdirs(), 'No se pudo reservar una carpeta para el tramo.');
base = fullfile(salida, sprintf('tramo_c%d_k%d', caso, m-1));
save([base '.mat'], 'R');
fprintf('Tramo guardado en %s.mat\n', base);

g = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1000 800]);
tl = tiledlayout(g, 4, 1); title(tl, sprintf('MPC + H\\infty con planta en MATLAB, caso %d (%g h)', caso, h(end)));
nexttile; plot(h, R.x(:,6), h, R.u(:,4), '--'); grid on; ylabel('Cerveza (°C)'); legend('Medida', 'Referencia');
nexttile; plot(h, e); grid on; ylabel('Error (°C)');
nexttile; plot(h, R.x(:,7), h, R.u(:,5), '--'); grid on; ylabel('Glicol (°C)'); legend('Glicol', 'Consigna del MPC');
nexttile; plot(h, R.u(:,2)); grid on; ylabel('Compresor (W)'); xlabel('Tiempo simulado (h)');
exportgraphics(g, [base '.png'], 'Resolution', 130); close(g);
end
