function R = linealizar_planta_Qj()
% LINEALIZAR_PLANTA_QJ  Modelo de prediccion del MPC con entradas [Qj; P].
%
%   Entradas manipuladas: u = [Qj; P]
%       Qj : calor que la chaqueta retira de la cerveza (W)
%       P  : potencia mecanica del compresor (W), 0..Pnom
%   Salidas:  y = [Tb; Tg] (C)       Estados: x = [Tb (C); Tg (C); Te (K)]
%   Perturbaciones: d = [Qd (W, calor en la cerveza); Qextra (W, calor en el glicol); Ta (C)]
%
%   Cambio respecto a linealizar_planta_bomba.m: alli la entrada era la mezcla alpha, y
%   la relacion alpha -> Qj es no lineal (error 6,3 % en maduracion, limite 5 %). Aqui el
%   MPC decide Qj y la mezcla se obtiene con la inversa exacta de la chaqueta, la misma
%   de control_cierre.m. Criterio de aceptacion SIN cambios: error relativo < 5 %.
%
%   Usa SIN CAMBIOS la planta de 02b_planta_bomba_calor/matlab (8 estados, paso 30 s).
%   El informe del proyecto aclara que 30 s no fija el periodo del MPC; aqui Ts = 300 s.

aqui = fileparts(mfilename('fullpath'));
raiz = fileparts(aqui);
addpath(fullfile(raiz, '02b_planta_bomba_calor', 'matlab'));
p  = parametros_bomba(1);
Ts = 300;                                   % periodo del MPC (10 pasos de la planta)
limite = 0.05;

archivo = fullfile(raiz, '02b_planta_bomba_calor', 'resultados', 'Verificacion_2026_11_24', 'caso_1.mat');
S = load(archivo, 'r');
[~, k] = max(S.r.z(:,1));                   % instante de mayor calor de fermentacion
y_bio = S.r.x(k, 1:5)';

puntos = struct('nombre', {'maduracion', 'fermentacion'}, 'Tb', {-1.5, 13}, ...
    'Tg', {-20, -20}, 'bio', {[], y_bio});
C = [1 0 0; 0 1 0];
cumple = true;

for i = 1:2
    pt = puntos(i);
    d0 = [0; 0; p.Ta];
    [x0, u0] = equilibrio(pt, p);
    f = @(x, u, d) termico(x, u, d, p, pt.bio);
    assert(norm(f(x0, u0, d0)) < 1e-10, 'El punto no es de equilibrio');
    qmax = limite_chaqueta(x0(1), x0(2), p);
    assert(u0(1) > 0 && u0(1) < qmax && u0(2) > 0 && u0(2) < p.Pnom, 'Equilibrio fuera de limites');

    A  = jac(@(z) f(z, u0, d0), x0);
    B  = jac(@(z) f(x0, z, d0), u0);
    Bd = jac(@(z) f(x0, u0, z), d0);

    % Discretizacion exacta (retencion de orden cero) con entradas y perturbaciones juntas
    M = expm([A B Bd; zeros(5, 8)] * Ts);
    Ad = M(1:3, 1:3); Bud = M(1:3, 4:5); Bdd = M(1:3, 6:8);

    fprintf('\n=== %s ===\n', upper(pt.nombre));
    fprintf('Equilibrio: Tb = %.2f C, Tg = %.2f C, Te = %.2f C\n', x0(1), x0(2), x0(3) - 273.15);
    fprintf('Entradas:   Qj = %.2f W (maximo %.0f W), P = %.2f W (maximo %.0f W)\n', u0(1), qmax, u0(2), p.Pnom);
    fprintf('Constantes de tiempo (h): %s\n', mat2str(-1 ./ real(eig(A))' / 3600, 4));

    %% Validacion: planta no lineal (RK4, 30 s, alpha recalculada) frente al modelo discreto
    pasos   = [0.2*u0(1) 0; -0.2*u0(1) 0; 0 25; 0 -25]';
    nombres = {'Qj +20%', 'Qj -20%', 'P +25 W', 'P -25 W'};
    N = 12 * 3600 / Ts;
    val = struct('escalon', nombres, 'error_rel', 0, 'error_Tb_C', 0, 'error_Tg_C', 0);
    for j = 1:4
        u = u0 + pasos(:, j);
        yn = zeros(N + 1, 2); yl = yn; yn(1,:) = x0(1:2)'; yl(1,:) = x0(1:2)';
        xn = x0; dx = zeros(3, 1);
        for n = 1:N
            for s = 1:round(Ts / p.Ts), xn = paso_planta(xn, u, p, pt.bio); end
            dx = Ad * dx + Bud * pasos(:, j);
            yn(n+1, :) = xn(1:2)'; yl(n+1, :) = x0(1:2)' + (C * dx)';
        end
        e = abs(yn - yl); cambio = max(abs(yn - x0(1:2)'), [], 'all');
        val(j).error_rel = max(e, [], 'all') / cambio;
        val(j).error_Tb_C = max(e(:,1)); val(j).error_Tg_C = max(e(:,2));
        val(j).t_h = (0:N)' * Ts / 3600; val(j).yn = yn; val(j).yl = yl;
        fprintf('  %-8s error %5.2f %% | Tb: cambia %+.3f C, error %.4f C | Tg: cambia %+.3f C, error %.4f C\n', ...
            nombres{j}, 100*val(j).error_rel, yn(end,1)-x0(1), val(j).error_Tb_C, yn(end,2)-x0(2), val(j).error_Tg_C);
    end

    % Observador: ¿se puede estimar el calor de fermentacion y el del glicol midiendo solo Tb y Tg?
    Aau = [Ad Bdd(:,1:2); zeros(2, 3) eye(2)]; Cau = [C zeros(2)];
    ro = rank([eye(5) - Aau; Cau]);         % modo integrador (z = 1), condicion de offset-free
    rc = rank([B A*B A*A*B]);
    fprintf('Controlable: %d de 3 | perturbaciones estimables con Tb y Tg: %d de 5\n', rc, ro);

    ok = max([val.error_rel]) < limite && rc == 3 && ro == 5;
    cumple = cumple && ok;
    R.(pt.nombre) = struct('x0', x0, 'u0', u0, 'd0', d0, 'A', A, 'B', B, 'Bd', Bd, 'C', C, ...
        'Ad', Ad, 'Bud', Bud, 'Bdd', Bdd, 'Qj_max', qmax, 'validacion', val, 'cumple', ok);
end

%% Coherencia con la planta verificada completa (maduracion: cinetica congelada)
x0 = R.maduracion.x0; u0 = R.maduracion.u0;
a = mezcla(u0(1), x0(1), x0(2), p);
dx10 = balances_bomba_integrada(0, [p.x0(1:5); x0(1:2); 0; 0; x0(3)], [a; u0(2)/p.Pnom; 1; 0; 0], p);
R.coherencia = max(abs(dx10([6 7 10])));    % debe ser 0: mismo equilibrio en la planta completa
assert(R.coherencia < 1e-10, 'No coincide con balances_bomba_integrada');

R.Ts = Ts; R.limite = limite; R.cumple = cumple; R.parametros = p;
R.entradas = {'Qj_W', 'P_W'}; R.perturbaciones = {'Qd_W', 'Qextra_W', 'Ta_C'};
save(fullfile(aqui, 'modelo_mpc_Qj.mat'), 'R');
fprintf('\nCoherencia con la planta completa: %.1e\ncumple = %d\n', R.coherencia, R.cumple);

fig = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1100 600]);
tl = tiledlayout(2, 2); title(tl, 'Modelo del MPC (Ts = 300 s) frente a la planta no lineal');
for nombre = {'maduracion', 'fermentacion'}
    v = R.(nombre{1}).validacion;
    for j = [1 3]
        nexttile; hold on; grid on;
        plot(v(j).t_h, v(j).yn - v(j).yn(1,:), 'LineWidth', 1.5); set(gca, 'ColorOrderIndex', 1);
        plot(v(j).t_h, v(j).yl - v(j).yl(1,:), '--k');
        title(sprintf('%s: %s', nombre{1}, v(j).escalon)); xlabel('Tiempo (h)'); ylabel('Cambio (°C)');
        legend('Tb planta', 'Tg planta', 'Modelo', 'Location', 'best');
    end
end
exportgraphics(fig, fullfile(aqui, 'validacion_modelo_Qj.png'), 'Resolution', 150);
close(fig);
end

%% ---------------- funciones locales ----------------
function dx = termico(x, u, d, p, y_bio)
% Balances termicos de balances_bomba_integrada con Qj como entrada.
Qge = p.Ke * (x(2) + 273.15 - x(3));
Qe  = bomba_potencia(x(3), u(2) / p.Pnom, p);
dx = [(qfer(y_bio, x(1), p) + d(1) + p.UAb * (d(3) - x(1)) - u(1)) / p.Cb;
      (u(1) + p.UAg * (d(3) - x(2)) + p.Qbombas + d(2) - Qge) / p.Cg;
      (Qge - Qe) / p.Ce];
end

function x = paso_planta(x, u, p, y_bio)
% Un paso de 30 s como en la planta: alpha se mantiene fija durante el paso.
a = mezcla(u(1), x(1), x(2), p); h = p.Ts; d = [0; 0; p.Ta];
g = @(z) termico(z, [chaqueta_mezcla_fisica(z(1), z(2), a, p.mj, p.cp, p.UAj); u(2)], d, p, y_bio);
k1 = g(x); k2 = g(x + h*k1/2); k3 = g(x + h*k2/2); k4 = g(x + h*k3);
x = x + h * (k1 + 2*k2 + 2*k3 + k4) / 6;
end

function a = mezcla(Q, Tb, Tg, p)
% Inversa de la chaqueta: fraccion de glicol frio que da el calor Q (control_cierre.m).
Cd = p.mj * p.cp; ef = -expm1(-p.UAj / Cd); g = Q / (Cd * (Tb - Tg));
a = min(1, max(0, g * ef / (ef - g * (1 - ef))));
end

function q = limite_chaqueta(Tb, Tg, p)
% Mayor Qj con Tin >= max(-3, Tb-5), igual que qmax en control_cierre.m.
Cd = p.mj * p.cp; ef = -expm1(-p.UAj / Cd);
q = max(0, Cd * ef * min(Tb - max(-3, Tb - 5), Tb - Tg));
end

function Q = qfer(y_bio, Tb, p)
Q = 0;
if ~isempty(y_bio), b = cinetica_cierre(y_bio, Tb, p); Q = -p.Hfer * p.V_L * b(4); end
end

function [x0, u0] = equilibrio(pt, p)
Qj  = qfer(pt.bio, pt.Tb, p) + p.UAb * (p.Ta - pt.Tb);
Qge = Qj + p.UAg * (p.Ta - pt.Tg) + p.Qbombas;
Te  = pt.Tg + 273.15 - Qge / p.Ke;
x0 = [pt.Tb; pt.Tg; Te];
u0 = [Qj; Qge * (p.Tc - Te) / (p.factor_frio * p.eta * Te)];
end

function J = jac(fun, z0)
J = zeros(numel(fun(z0)), numel(z0));
for k = 1:numel(z0)
    h = 1e-6 * max(1, abs(z0(k))); e = zeros(size(z0)); e(k) = h;
    J(:, k) = (fun(z0 + e) - fun(z0 - e)) / (2 * h);
end
end
