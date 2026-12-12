function T = probar_mpc_hinf(casos)
% PROBAR_MPC_HINF  MPC + H infinito frente a PI + H infinito en la misma planta no lineal.
%
%   Planta, escenarios y criterios: los de 02c_control_robusto_hinf, SIN CAMBIOS.
%   Las dos estrategias usan el mismo H infinito para el compresor.
%   Diferencias de informacion (a favor del PI): el PI conoce los estados biologicos y los
%   parametros del escenario; el MPC solo recibe Tb y Tg medidas (redondeadas a 0,001 C,
%   como llegaran al PLC) y el aviso de azucar agotado.
%   La consigna de glicol es fija (la del escenario) con PI; con MPC la decide el MPC.
if nargin < 1, casos = 1:5; end
aqui = fileparts(mfilename('fullpath'));
addpath(fullfile(fileparts(aqui), '02c_control_robusto_hinf', 'matlab'));
S = load(fullfile(aqui, 'mpc_hinf.mat'), 'D'); D = S.D;
assert(D.cumple, 'El diseno del MPC no paso sus comprobaciones');

T = table();
for caso = casos
    p = parametros_robusto(caso);
    a = simular_proceso_hinf(p);                      % PI + H infinito, codigo original
    b = simular_mpc(p, D);
    % Dos controles para interpretar la comparacion:
    c = simular_pi_medidas(p);                        % PI con la MISMA informacion que el MPC
    q = p; q.Tg_ref = -19; d = simular_proceso_hinf(q);   % PI original con glicol a -19 C
    T = [T; fila(caso, "PI + Hinf", a); fila(caso, "PI + Hinf, solo medidas", c); ...
         fila(caso, "PI + Hinf, glicol -19", d); fila(caso, "MPC + Hinf", b)]; %#ok<AGROW>
    R(caso).pi = a; R(caso).pi_medidas = c; R(caso).pi_19 = d; R(caso).mpc = b; %#ok<AGROW>
    if caso == casos(1), dibujar(a, b, fullfile(aqui, sprintf('mpc_hinf_caso_%d.png', caso))); end
end
disp(T);
save(fullfile(aqui, 'resultados_mpc_hinf.mat'), 'T', 'R', '-v7.3');
end

function r = simular_mpc(p, D)
t = (0:p.Ts:p.tf)'; n = numel(t);
x = zeros(n, 10); u = zeros(n, 5); z = zeros(n, 18); x(1,:) = p.x0';
Y = zeros(n, 2); m = control_mpc_hinf('inicio', p.x0(6:7), [], [], D);
for k = 1:n
    xk = x(k,:)';
    [~, ~, ruido] = condiciones_tiempo_robusto(t(k), p);
    y = round([xk(6); xk(7) + ruido], 3); Y(k,:) = y';
    [uk, m] = control_mpc_hinf(t(k), y, xk(4) <= p.fraccion_fin*p.S0, m, D);
    u(k,:) = uk'; [~, zz] = balances_proceso_hinf(t(k), xk, uk, p); z(k,:) = zz';
    if k < n, x(k+1,:) = paso_proceso_hinf(t(k), xk, uk, p, p.Ts)'; end
end
r = struct('t', t, 'x', x, 'u', u, 'z', z, 'p', p, 'y', Y, 'finS', x(:,4) <= p.fraccion_fin*p.S0);
end

function r = simular_pi_medidas(p)
% PI + H infinito originales, pero sin calor de fermentacion conocido (Hfer = 0 en el
% controlador), con parametros nominales y temperaturas redondeadas igual que el MPC.
c = parametros_robusto(1); c.caso_robusto = p.caso_robusto; c.Hfer = 0;
t = (0:p.Ts:p.tf)'; n = numel(t);
x = zeros(n, 10); u = zeros(n, 5); z = zeros(n, 18); x(1,:) = p.x0'; mem = p.memh;
for k = 1:n
    xk = x(k,:)'; xm = xk; xm(6:7) = round(xk(6:7), 3); xm(4) = xk(4)*c.S0/p.S0;
    [uk, mem] = control_hinf_proceso(t(k), xm, mem, c);
    u(k,:) = uk'; [~, zz] = balances_proceso_hinf(t(k), xk, uk, p); z(k,:) = zz';
    if k < n, x(k+1,:) = paso_proceso_hinf(t(k), xk, uk, p, p.Ts)'; end
end
r = struct('t', t, 'x', x, 'u', u, 'z', z, 'p', p);
end

function f = fila(caso, nombre, r)
v = metricas_proceso_hinf(r); e = r.x(:,6) - r.u(:,4);
f = table(caso, nombre, v.error_Tb_C, sqrt(mean(e.^2)), trapz(r.t, abs(e))/3600, v.error_Tg_C, ...
    v.Tg_min_C, v.Tg_max_C, trapz(r.t, r.u(:,2))/3.6e6, trapz(r.t, r.z(:,3))/trapz(r.t, r.u(:,2)), ...
    v.Pmax_W, min(r.z(:,5)), v.residuo_energia_J, v.cumple, 'VariableNames', ...
    {'Caso','Control','ErrTbMax_C','RMSE_Tb_C','IAE_Tb_Ch','ErrTgMax_C','TgMin_C','TgMax_C', ...
     'Energia_kWh','COP','Pmax_W','TinMin_C','Residuo_J','Cumple'});
if ~v.cumple
    c = fieldnames(v.criterios); malos = c(~structfun(@logical, v.criterios));
    fprintf('Caso %d, %s no cumple: %s\n', caso, nombre, strjoin(malos, ', '));
end
end

function dibujar(a, b, archivo)
h = a.t/3600; f = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 900]);
tl = tiledlayout(4, 1); title(tl, 'MPC + H\infty frente a PI + H\infty');
nexttile; plot(h, b.u(:,4), 'k--', h, a.x(:,6), h, b.x(:,6)); grid on; ylabel('Cerveza (°C)'); legend('Referencia', 'PI + H\infty', 'MPC + H\infty');
nexttile; plot(h, a.x(:,6)-a.u(:,4), h, b.x(:,6)-b.u(:,4)); grid on; ylabel('Error cerveza (°C)'); legend('PI + H\infty', 'MPC + H\infty');
nexttile; plot(h, a.x(:,7), h, b.x(:,7), h, b.u(:,5), 'k:'); grid on; ylabel('Glicol (°C)'); legend('PI + H\infty', 'MPC + H\infty', 'Consigna del MPC');
nexttile; plot(h, a.u(:,2), h, b.u(:,2)); grid on; ylabel('Compresor P (W)'); xlabel('Tiempo (h)'); legend('PI + H\infty', 'MPC + H\infty');
exportgraphics(f, archivo, 'Resolution', 130); close(f);
end
