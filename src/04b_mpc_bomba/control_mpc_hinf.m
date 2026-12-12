function [u, m] = control_mpc_hinf(t, y, finS, m, D)
% CONTROL_MPC_HINF  Un paso de 30 s del controlador completo, tal como ira en el M340.
%
%   Entradas: t (s), y = [Tb; Tg] MEDIDAS (C), finS (azucar agotado: 0/1), memoria m, diseno D.
%   Salida:   u = [alpha; P; fase; referencia cerveza; consigna glicol], el orden de la
%             planta de 02c_control_robusto_hinf.
%   Solo usa Tb, Tg y finS. No recibe el calor de fermentacion ni la temperatura ambiente:
%   los estima el observador. Usa siempre los parametros NOMINALES.
%
%   Inicio: m = control_mpc_hinf('inicio', y, [], [], D)

p = D.p; K = p.h; nb = D.nb;
if ischar(t)
    m = struct('n', 0, 'frio', -1, 'xo', [y(1)-D.x0(1); y(2)-D.x0(2); 0; 0; 0], 'xk', zeros(K.nx,1), ...
        'P', K.P0_W, 'Qj', D.u0(1), 'rg', -20, 'rga', -20, 'z', [zeros(nb,1); zeros(nb,1)]);
    u = m; return                                     % primera salida = memoria inicial
end

%% 1) Etapas del lote (mismas reglas que el avance)
if m.frio < 0 && t >= 120*3600 && finS, m.frio = t; end
fase = double(m.frio >= 0);
frio = m.frio; if frio < 0 && finS, frio = 120*3600; end    % inicio ya conocido de antemano
ref = @(tt) 13 - (frio >= 0) * min(14.5, max(0, 14.5*(tt - frio)/(24*3600)));

%% 2) Observador: corrige con las temperaturas medidas
ym = [y(1) - D.x0(1); y(2) - D.x0(2)];
m.xo = m.xo + D.L*(ym - D.Co*m.xo);

%% 3) MPC cada 300 s
qmax = limite_chaqueta(y(1), y(2), p);
if mod(m.n, D.n10) == 0
    X = [m.xo(1:3); m.xk; m.xo(4:5); 1];
    r = zeros(D.Np, 1);
    for i = 1:D.Np, r(i) = ref(t + i*D.Ts) - D.x0(1); end
    previo = [m.Qj - D.u0(1); m.rg - D.rg0];
    f = D.Hx*X - D.Hr*r - D.Hu*previo + D.fe;
    a = D.rg_min - D.rg0; b = D.rg_max - D.rg0;
    li = [-D.u0(1)*ones(nb,1); a*ones(nb,1)]; ls = [(qmax - D.u0(1))*ones(nb,1); b*ones(nb,1)];
    li(nb+1) = max(a, previo(2) - D.drg_max); ls(nb+1) = min(b, previo(2) + D.drg_max);
    z = min(ls, max(li, m.z));                        % arranca en la solucion anterior
    for s = 1:D.barridos
        for i = 1:D.nz
            z(i) = min(ls(i), max(li(i), z(i) - (D.H(i,:)*z + f(i))/D.H(i,i)));
        end
    end
    m.z = z; m.Qj = z(1) + D.u0(1); m.rg = z(nb+1) + D.rg0;
end
Qj = min(qmax, max(0, m.Qj));

%% 4) H infinito original: mueve P para que Tg siga la consigna
% La consigna pasa en rampa (0,003 C cada 30 s), sin escalones para el compresor
d = D.drg_max/D.n10; m.rga = m.rga + min(d, max(-d, m.rg - m.rga));
e = (m.rga - y(2))/K.Tscale;
Praw = K.P0_W + K.Pscale*(K.Ck*m.xk + K.Dk*e);
P = min(p.Pmax, max(0, Praw));
P = min(m.P + p.dPmax*p.Ts, max(m.P - p.dPmax*p.Ts, P));
xn = K.Ak*m.xk + K.Bk*e;
if abs(P - Praw) > 1e-9
    ca = K.Ck'; xn = xn + 0.2*ca/(K.Ck*ca + eps)*((P - Praw)/K.Pscale);
end
m.xk = xn; m.P = P;

%% 5) Apertura de la mezcladora que da Qj (inversa de la chaqueta)
Cd = p.mj*p.cp; ef = -expm1(-p.UAj/Cd); alpha = 0;
if Qj > 0 && y(1) > y(2)
    g = Qj/(Cd*(y(1) - y(2))); alpha = min(1, max(0, g*ef/(ef - g*(1 - ef))));
end

%% 6) Prediccion del observador para la muestra siguiente
m.xo = D.Ao*m.xo + D.Bo*[Qj - D.u0(1); P - D.u0(2)];
m.n = m.n + 1;
% Redondeo de las palabras Modbus: alpha en cienmilesimas, P en decimas de W
u = [round(alpha, 5); round(P, 1); fase; ref(t); m.rga];
end

function q = limite_chaqueta(Tb, Tg, p)
Cd = p.mj*p.cp; ef = -expm1(-p.UAj/Cd);
q = max(0, Cd*ef*min(Tb - max(-3, Tb - 5), Tb - Tg));
end
