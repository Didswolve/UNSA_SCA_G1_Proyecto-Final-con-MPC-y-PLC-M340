function R = linealizar_planta_bomba()
% LINEALIZAR_PLANTA_BOMBA  Modelo lineal 2x2 de la planta integrada con bomba de calor.
%
%   Entradas manipuladas: u = [alpha; P]
%       alpha : fraccion de glicol frio hacia la chaqueta (0..1)
%       P     : potencia mecanica del compresor en W (0..Pnom)
%   Salidas: y = [Tb; Tg] en grados C
%   Estados termicos: x = [Tb (C); Tg (C); Te (K)]
%   Perturbaciones: d = [Qd (W); Ta (C)]
%       maduracion:   Qd = Qfer (cinetica congelada)
%       fermentacion: Qd = calor extra sobre Qfer(Tb) de la cinetica
%
%   Usa SIN CAMBIOS las funciones verificadas de 02b_planta_bomba_calor/matlab:
%   parametros_bomba, chaqueta_mezcla_fisica, bomba_potencia, cinetica_cierre,
%   balances_bomba_integrada. Tiempo en segundos (igual que la planta).
%
%   Puntos de operacion:
%     1) Maduracion: Tb = -1.5 C, Tg = -20 C, cinetica congelada (Qfer = 0).
%     2) Fermentacion: Tb = 13 C, Tg = -20 C, Qfer maximo del lote nominal
%        (caso 1); se incluye la sensibilidad dQfer/dTb de la cinetica.
%
%   Referencias del modelo: Bejarano et al. (2018) doi:10.1016/j.ifacol.2018.06.144
%   (punto nominal de la bomba); Pilarski y Gerogiorgis (2022) doi:10.3390/pr10112400
%   (cinetica).

aqui = fileparts(mfilename('fullpath'));
raiz = fileparts(aqui);
dir_planta = fullfile(raiz, '02b_planta_bomba_calor', 'matlab');
addpath(dir_planta);
p = parametros_bomba(1);

%% 0) Coherencia con la planta verificada (balances_bomba_integrada)
[u_m, Te_m] = equilibrio(-1.5, -20, 0, p);
x10 = [p.x0(1:5); -1.5; -20; 0; 0; Te_m];
u5  = [u_m(1); u_m(2)/p.Pnom; 1; 0; 0];          % fase 1: cinetica congelada
dx10 = balances_bomba_integrada(0, x10, u5, p);
dx3  = f_term([-1.5; -20; Te_m], u_m, [0; p.Ta], p, []);
err_coherencia = max(abs(dx10([6 7 10]) - dx3));
fprintf('Coherencia f_term vs balances_bomba_integrada: %.3e\n', err_coherencia);
assert(err_coherencia < 1e-12, 'f_term no coincide con la planta verificada');

%% 1) Punto de fermentacion: Qfer maximo del lote nominal (caso 1)
archivo_caso = fullfile(raiz, '02b_planta_bomba_calor', 'resultados', ...
    'Verificacion_2026_11_24', 'caso_1.mat');
assert(isfile(archivo_caso), 'Falta %s: ejecutar VERIFICAR_INTEGRACION_BOMBA', archivo_caso);
S = load(archivo_caso, 'r');
[Qfer_max, k] = max(S.r.z(:,1));
y_bio = S.r.x(k, 1:5)';
fprintf('Qfer maximo del lote nominal: %.2f W a las %.1f h\n', Qfer_max, S.r.t(k)/3600);

puntos = struct( ...
    'nombre', {'maduracion', 'fermentacion'}, ...
    'Tb',     {-1.5, 13}, ...
    'Tg',     {-20, -20}, ...
    'Qfer',   {0, Qfer_max}, ...
    'y_bio',  {[], y_bio});

C = [1 0 0; 0 1 0];
for i = 1:numel(puntos)
    pt = puntos(i);
    % Qfer de la cinetica evaluada en Tb (fermentacion), constante en maduracion
    if isempty(pt.y_bio)
        Qfer0 = pt.Qfer;
    else
        Qfer0 = qfer_cinetica(pt.y_bio, pt.Tb, p);
    end
    [u0, Te0] = equilibrio(pt.Tb, pt.Tg, Qfer0, p);
    x0 = [pt.Tb; pt.Tg; Te0];
    if isempty(pt.y_bio)
        d0 = [Qfer0; p.Ta];      % d(1) = Qfer total
    else
        d0 = [0; p.Ta];          % d(1) = calor extra sobre la cinetica
    end
    assert(u0(1) > 0 && u0(1) < 1, 'alpha de equilibrio fuera de (0,1)');
    assert(u0(2) > 0 && u0(2) <= p.Pnom, 'P de equilibrio fuera de (0,Pnom]');
    res = norm(f_term(x0, u0, d0, p, pt.y_bio));
    assert(res < 1e-10, 'El punto no es de equilibrio (residuo %.2e)', res);

    % Jacobianos por diferencias centrales
    f = @(x, u, d) f_term(x, u, d, p, pt.y_bio);
    A  = jac(@(z) f(z, u0, d0), x0);
    B  = jac(@(z) f(x0, z, d0), u0);
    Bd = jac(@(z) f(x0, u0, z), d0);

    sys = ss(A, B, C, 0, ...
        'StateName', {'Tb','Tg','Te'}, 'InputName', {'alpha','P'}, ...
        'OutputName', {'Tb','Tg'}, 'TimeUnit', 'seconds');
    polos = eig(A);
    tau_h = -1 ./ real(polos) / 3600;
    G0 = -C * (A \ B);                              % ganancia estatica (C por unidad)

    % Validacion: escalones pequenos, no lineal vs lineal, 12 h
    tf_s = 12 * 3600;
    % Escalones locales: alpha de equilibrio es muy pequeno (chaqueta sobredimensionada
    % frente a la carga), por eso se usa +20 % de alpha0 y no un valor absoluto.
    pasos = {[0.2 * u0(1); 0], [0; 25]};
    nombres = {'alpha +20%', 'P +25 W'};
    val = struct('escalon', nombres, 'error_rel', 0, 'dTb_final', 0, 'dTg_final', 0);
    for j = 1:2
        du = pasos{j};
        opts = odeset('RelTol', 1e-9, 'AbsTol', 1e-9);
        t = (0:30:tf_s)';                           % malla de 30 s (paso de la planta)
        [~, xn] = ode15s(@(t, x) f(x, u0 + du, d0), t, x0, opts);
        yl = lsim(sys, repmat(du', numel(t), 1), t);
        yn = xn(:, 1:2) - x0(1:2)';
        val(j).error_rel = max(abs(yn - yl), [], 'all') / max(abs(yn), [], 'all');
        val(j).dTb_final = yn(end, 1);
        val(j).dTg_final = yn(end, 2);
        val(j).t = t; val(j).yn = yn; val(j).yl = yl;
    end

    R.(pt.nombre) = struct('x0', x0, 'u0', u0, 'd0', d0, 'A', A, 'B', B, 'Bd', Bd, ...
        'C', C, 'sys', sys, 'polos', polos, 'tau_h', tau_h, 'G0', G0, ...
        'rank_ctrb', rank(ctrb(A, B)), 'rank_obsv_TbTg', rank(obsv(A, C)), ...
        'rank_obsv_Tb', rank(obsv(A, C(1,:))), 'validacion', val);

    fprintf('\n=== %s ===\n', upper(pt.nombre));
    fprintf('Equilibrio: Tb=%.2f C, Tg=%.2f C, Te=%.2f C, Qfer=%.2f W\n', ...
        x0(1), x0(2), x0(3) - 273.15, Qfer0);
    fprintf('Entradas:   alpha=%.4f, P=%.2f W (%.1f %% de Pnom)\n', ...
        u0(1), u0(2), 100 * u0(2) / p.Pnom);
    fprintf('Polos (1/s): %s\n', mat2str(polos', 4));
    fprintf('Constantes de tiempo (h): %s\n', mat2str(tau_h', 4));
    fprintf('Ganancia estatica G0 [Tb;Tg] por [alpha, P(W)]:\n'); disp(G0);
    fprintf('rank ctrb=%d, rank obsv(Tb,Tg)=%d, rank obsv(Tb)=%d\n', ...
        R.(pt.nombre).rank_ctrb, R.(pt.nombre).rank_obsv_TbTg, R.(pt.nombre).rank_obsv_Tb);
    for j = 1:2
        fprintf('Validacion %-12s: error relativo %.2e | dTb=%.4f C, dTg=%.4f C a 12 h\n', ...
            val(j).escalon, val(j).error_rel, val(j).dTb_final, val(j).dTg_final);
    end
end

%% 2) Candidatos de periodo de muestreo (multiplos de 30 s, el paso de la planta)
Ts_cand = [30 60 120 300 600];
fprintf('\nPolos discretos |z| por Ts (fermentacion):\n');
for Ts = Ts_cand
    fprintf('  Ts=%4d s: %s\n', Ts, mat2str(abs(exp(R.fermentacion.polos' * Ts)), 5));
end
R.Ts_candidatos = Ts_cand;
R.err_coherencia = err_coherencia;
R.cumple = err_coherencia < 1e-12 && ...
    all([R.maduracion.validacion.error_rel R.fermentacion.validacion.error_rel] < 0.05) && ...
    R.maduracion.rank_ctrb == 3 && R.fermentacion.rank_ctrb == 3;
fprintf('\ncumple = %d\n', R.cumple);

save(fullfile(aqui, 'linealizacion_2x2.mat'), 'R');

% Figura de validacion
fig = figure('Visible', 'off', 'Position', [100 100 900 600]);
tl = tiledlayout(2, 2);
title(tl, 'Validacion lineal vs no lineal (escalones, 12 h)');
nom = {'maduracion', 'fermentacion'};
for i = 1:2
    v = R.(nom{i}).validacion;
    for j = 1:2
        nexttile;
        plot(v(j).t/3600, v(j).yn, '-', v(j).t/3600, v(j).yl, '--');
        grid on; xlabel('h'); ylabel('\Delta C');
        title(sprintf('%s: %s', nom{i}, v(j).escalon));
        legend('Tb no lineal', 'Tg no lineal', 'Tb lineal', 'Tg lineal', 'Location', 'best');
    end
end
exportgraphics(fig, fullfile(aqui, 'validacion_linealizacion_2x2.png'), 'Resolution', 150);
close(fig);
end

%% ---------------- funciones locales ----------------
function dx = f_term(x, u, d, p, y_bio)
% Subsistema termico de balances_bomba_integrada con las mismas funciones.
Tb = x(1); Tg = x(2); Te = x(3); alpha = u(1); P = u(2); Ta = d(2);
if isempty(y_bio)
    Qfer = d(1);                                    % maduracion: Qfer es la perturbacion
else
    Qfer = qfer_cinetica(y_bio, Tb, p) + d(1);      % fermentacion: cinetica(Tb) + calor extra d(1)
end
Qj  = chaqueta_mezcla_fisica(Tb, Tg, min(max(alpha, 0), 1), p.mj, p.cp, p.UAj);
Qe  = bomba_potencia(Te, P / p.Pnom, p);
Qge = p.Ke * (Tg + 273.15 - Te);
dx = [(Qfer + p.UAb * (Ta - Tb) - Qj) / p.Cb;
      (Qj + p.UAg * (Ta - Tg) + p.Qbombas - Qge) / p.Cg;
      (Qge - Qe) / p.Ce];
end

function Q = qfer_cinetica(y_bio, Tb, p)
bio = cinetica_cierre(y_bio, Tb, p);
Q = -p.Hfer * p.V_L * bio(4);
end

function [u0, Te0] = equilibrio(Tb, Tg, Qfer, p)
% Solucion analitica del equilibrio termico para Tb y Tg dados.
Cd = p.mj * p.cp; ef = -expm1(-p.UAj / Cd);
Qj = Qfer + p.UAb * (p.Ta - Tb);
g = Qj / (Cd * (Tb - Tg));
alpha = g * ef / (ef - g * (1 - ef));               % inversa de la mezcla (como control_cierre)
Qge = Qj + p.UAg * (p.Ta - Tg) + p.Qbombas;
Te0 = Tg + 273.15 - Qge / p.Ke;
P = Qge * (p.Tc - Te0) / (p.factor_frio * p.eta * Te0);
u0 = [alpha; P];
end

function J = jac(fun, z0)
f0 = fun(z0); J = zeros(numel(f0), numel(z0));
for k = 1:numel(z0)
    h = 1e-6 * max(1, abs(z0(k)));
    e = zeros(size(z0)); e(k) = h;
    J(:, k) = (fun(z0 + e) - fun(z0 - e)) / (2 * h);
end
end
