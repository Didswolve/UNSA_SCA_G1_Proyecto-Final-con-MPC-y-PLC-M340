function R = resumir_parcial(caso, h_fin)
% RESUMIR_PARCIAL  Resumen y grafica de un lote de hil_mpc cortado antes de las 240 h.
%
%   resumir_parcial(1,150)   usa resultado_hil_caso_1_parcial.mat hasta las 150 h y crea
%                            resultado_hil_caso_1_150h.mat y .png
aqui = fileparts(mfilename('fullpath'));
copia = [tempname '.mat']; copyfile(fullfile(aqui, sprintf('resultado_hil_caso_%d_parcial.mat', caso)), copia);
S = load(copia, 'Rp'); delete(copia); R = S.Rp;
assert(R.t(end)/3600 >= h_fin, 'Solo hay %.1f h guardadas', R.t(end)/3600);
m = find(R.t <= h_fin*3600, 1, 'last');
for c = {'t','x','u','plc','latencia_s'}, R.(c{1}) = R.(c{1})(1:m,:); end
h = R.t/3600; e = R.x(:,6) - R.u(:,4); Ts = R.t(2) - R.t(1);
fprintf('Caso %d: %.1f h simuladas (tramo parcial), etapas vistas: %s\n', caso, h(end), mat2str(unique(R.plc(:,3))'));
fprintf('Error de cerveza: maximo %.4f C en t = %.1f h, RMSE %.5f C\n', max(abs(e)), h(find(abs(e) == max(abs(e)), 1)), sqrt(mean(e.^2)));
fprintf('Glicol %.2f a %.2f C | compresor %.2f kWh | cerveza final %.3f C\n', min(R.x(:,7)), max(R.x(:,7)), sum(R.u(1:end-1,2))*Ts/3.6e6, R.x(end,6));
fprintf('Respuesta del PLC: media %.0f ms, maxima %.0f ms\n', 1000*mean(R.latencia_s), 1000*max(R.latencia_s));
A = load(fullfile(fileparts(aqui), '04b_mpc_bomba', 'resultados_mpc_hinf.mat'), 'R'); a = A.R(caso).mpc;
fprintf('Frente a la simulacion solo MATLAB, mismo tramo: Tb %.4f C, Tg %.4f C, P %.1f W de diferencia maxima\n', ...
    max(abs(a.x(1:m,6)-R.x(:,6))), max(abs(a.x(1:m,7)-R.x(:,7))), max(abs(a.u(1:m,2)-R.u(:,2))));
base = fullfile(aqui, sprintf('resultado_hil_caso_%d_%gh', caso, h_fin)); save([base '.mat'], 'R');

g = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1000 800]);
tl = tiledlayout(g, 4, 1); title(tl, sprintf('MPC + H\\infty en el M340 simulado, planta en MATLAB, caso %d (%g h)', caso, h_fin));
nexttile; plot(h, R.x(:,6), h, R.u(:,4), '--'); grid on; ylabel('Cerveza (°C)'); legend('Medida', 'Referencia');
nexttile; plot(h, e); grid on; ylabel('Error (°C)');
nexttile; plot(h, R.x(:,7), h, R.u(:,5), '--'); grid on; ylabel('Glicol (°C)'); legend('Glicol', 'Consigna del MPC');
nexttile; plot(h, R.u(:,2)); grid on; ylabel('Compresor (W)'); xlabel('Tiempo simulado (h)');
exportgraphics(g, [base '.png'], 'Resolution', 130); close(g);
end
