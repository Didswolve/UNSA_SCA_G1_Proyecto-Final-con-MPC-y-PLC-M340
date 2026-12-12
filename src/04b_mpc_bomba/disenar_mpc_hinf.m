function D = disenar_mpc_hinf()
% DISENAR_MPC_HINF  MPC de dos entradas que trabaja sobre el lazo robusto H infinito.
%
%   MPC (cada 300 s)      decide Qj (W, frio a la cerveza) y rg (C, consigna del glicol)
%   H infinito (cada 30 s) mueve P (W, compresor) para que Tg siga rg. NO se modifica.
%
%   Modelo de prediccion: planta lineal de modelo_mpc_Qj.mat (maduracion) + las matrices
%   del controlador H infinito de 02c_control_robusto_hinf, llevado de 30 s a 300 s.
%   Estado de prediccion X = [dTb dTg dTe | xk(4) | Qd Qextra | 1]
%
%   Costo: wT*(Tb-ref)^2 + wQ*(cambio de Qj)^2 + wR*(cambio de rg)^2 + wP*(potencia P)
%   Limites: 0 <= Qj <= Qmax(Tb,Tg);  -21 <= rg <= -19;  |cambio de rg| <= 0.03 C por paso.
%   Solo hay limites de caja, asi que el problema se resuelve con descenso por coordenadas:
%   sumas, productos y comparaciones, programable en ST para el M340.
%   Los limites de P (0..Pnom, 1 W/s) los aplica el H infinito, como en el original.

aqui = fileparts(mfilename('fullpath')); raiz = fileparts(aqui);
addpath(fullfile(raiz, '02c_control_robusto_hinf', 'matlab'));
S = load(fullfile(raiz, '03b_identificacion_bomba', 'modelo_mpc_Qj.mat'), 'R');
assert(S.R.cumple, 'El modelo lineal no paso su validacion');
M = S.R.maduracion; p = parametros_robusto(1); K = p.h;
for c = {'Cb','Cg','Ce','Ke','eta','Tc','UAb','UAg','Pnom','Ts'}
    assert(abs(p.(c{1}) - S.R.parametros.(c{1})) < 1e-9, 'El modelo y la planta H infinito difieren en %s', c{1});
end

%% Planta a 30 s con entradas Qj, P y perturbaciones Qd, Qextra
h = p.Ts; n10 = 10; Ts = n10 * h;
E = expm([M.A M.B M.Bd(:,1:2); zeros(4, 7)] * h);
Ad = E(1:3,1:3); bQ = E(1:3,4); bP = E(1:3,5); Bd = E(1:3,6:7);

%% Lazo con H infinito: P = P0 + esc*(Ck*xk + Dk*(rg - Tg))
esc = K.Pscale / K.Tscale; Cg = [0 1 0]; nk = K.nx;
fP = [-esc*K.Dk*Cg, K.Pscale*K.Ck, 0, 0, K.P0_W - M.u0(2)];      % dP = fP*X + gP*v
gP = [0, esc*K.Dk];                                              % v = [dQj; drg]
F1 = [[Ad zeros(3,nk) Bd zeros(3,1)] + bP*fP;
      -K.Bk*Cg/K.Tscale, K.Ak, zeros(nk,3);
      zeros(3, 3+nk), eye(3)];
G1 = [[bQ zeros(3,1)] + bP*gP; zeros(nk,1), K.Bk/K.Tscale; zeros(3,2)];
nx = size(F1, 1);
% Diez pasos con la entrada retenida; Pm = potencia media del intervalo
F = eye(nx); G = zeros(nx, 2); Pf = zeros(1, nx); Pg = zeros(1, 2);
for i = 1:n10
    Pf = Pf + fP*F/n10; Pg = Pg + (fP*G + gP)/n10;
    G = F1*G + G1; F = F1*F;
end

%% Prediccion: 24 pasos de 300 s (2 h) y 5 bloques de movimiento
Np = 24; bloques = [1 1 2 4 16]; nb = numel(bloques); nz = 2*nb;
quien = repelem(1:nb, bloques); assert(numel(quien) == Np);
Px = zeros(Np, nx); Pz = zeros(Np, nz); Ex = zeros(1, nx); Ez = zeros(1, nz);
X = eye(nx); Z = zeros(nx, nz);
for k = 1:Np
    T = zeros(2, nz); T(1, quien(k)) = 1; T(2, nb + quien(k)) = 1;   % z = [Qj(1:nb); rg(1:nb)]
    Ex = Ex + Pf*X; Ez = Ez + Pf*Z + Pg*T;
    Z = F*Z + G*T; X = F*X;
    Px(k,:) = X(1,:); Pz(k,:) = Z(1,:);                              % dTb
end

%% Costo en la variable escalada z = esc_z .* zs
peso = struct('wT', 1/0.02^2, 'wQ', 1/20^2, 'wR', 1/0.05^2, 'wP', 0.05);
dif = eye(nb) - diag(ones(nb-1, 1), -1);
WQ = peso.wQ*(dif'*dif); WR = peso.wR*(dif'*dif);
H = 2*(peso.wT*(Pz'*Pz) + blkdiag(WQ, WR)); H = (H + H')/2;
Hx = 2*peso.wT*Pz'*Px;                         % f = Hx*X - Hr*ref - Hu*previo + fe
Hr = 2*peso.wT*Pz';                            % ref: 24 valores de (referencia - Tb0)
Hu = zeros(nz, 2); Hu(1,1) = 2*peso.wQ; Hu(nb+1,2) = 2*peso.wR;
fe = peso.wP*Ez';

%% Observador a 30 s: [dTb dTg dTe Qd Qextra] a partir de Tb y Tg medidas
Ao = [Ad Bd; zeros(2,3) eye(2)]; Bo = [bQ bP; zeros(2)]; Co = [1 0 0 0 0; 0 1 0 0 0];
Q = diag([1e-3 2e-3 1e-2 0.5 1].^2); Rm = diag([0.003 0.015].^2);
[Pk, ~, ~] = idare(Ao', Co', Q, Rm); L = Pk*Co'/(Co*Pk*Co' + Rm);

D = struct('Ts', Ts, 'h', h, 'n10', n10, 'Np', Np, 'bloques', bloques, 'nb', nb, 'nz', nz, ...
    'x0', M.x0, 'u0', M.u0, 'rg0', M.x0(2), 'H', H, 'Hx', Hx, 'Hr', Hr, 'Hu', Hu, 'fe', fe, ...
    'Ao', Ao, 'Bo', Bo, 'Co', Co, 'L', L, 'F', F, 'G', G, 'rg_min', -21, 'rg_max', -19, ...
    'drg_max', 0.03, 'barridos', 80, 'peso', peso, 'p', p);

%% Comprobacion 1: prediccion a 300 s igual a simular 10 pasos de 30 s
rng(1); x = randn(nx, 1); x(end) = 1; v = [3; 0.1]; xa = x;
for i = 1:n10, xa = F1*xa + G1*v; end
D.error_prediccion = norm(xa - (F*x + G*v));
%% Comprobacion 2: el metodo para PLC frente a quadprog, 300 problemas al azar
op = optimoptions('quadprog', 'Display', 'off', 'OptimalityTolerance', 1e-12, 'StepTolerance', 1e-12);
peorQ = 0; peorR = 0; limites = 0;
for i = 1:300
    x = [randn*0.1 + 14.5*rand; randn; randn; randn(nk,1).*[0.2;0.2;0.02;0.5]; 30*rand; 20*randn; 1];
    ref = x(1) + 0.2*randn + cumsum(-0.05*rand*ones(Np,1));
    previo = [40*randn; 2*rand - 1];
    f = Hx*x - Hr*ref - Hu*previo + fe;
    [li, ls] = cotas(D, previo, 900*rand);
    z1 = qp_caja(H, f, li, ls, min(max([previo(1)*ones(nb,1); previo(2)*ones(nb,1)], li), ls), D.barridos);
    z2 = quadprog(H, f, [], [], [], [], li, ls, [], op);
    peorQ = max(peorQ, abs(z1(1) - z2(1))); peorR = max(peorR, abs(z1(nb+1) - z2(nb+1)));
    limites = limites + any(z2 < li + 1e-6 | z2 > ls - 1e-6);
end
D.error_qp_Qj_W = peorQ; D.error_qp_rg_C = peorR;
D.polos_observador = abs(eig((eye(5) - L*Co)*Ao));

D.cumple = D.error_prediccion < 1e-8 && peorQ < 0.5 && peorR < 0.005 && max(D.polos_observador) < 1 ...
    && min(eig(H)) > 0;
fprintf('Variables del MPC: %d | condicion de H: %.1e\n', nz, cond(H));
fprintf('Prediccion 300 s frente a 10 x 30 s: error %.1e\n', D.error_prediccion);
fprintf('Metodo para PLC (%d barridos) frente a quadprog, 300 casos (%d con limites activos):\n', D.barridos, limites);
fprintf('   peor diferencia en Qj: %.4f W | en consigna de glicol: %.5f C\n', peorQ, peorR);
fprintf('Polos del observador: %s\n', mat2str(D.polos_observador', 4));
fprintf('Numeros que debe guardar el PLC: %d\n', numel(H)+numel(Hx)+numel(Hr)+numel(Hu)+numel(fe)+numel(Ao)+numel(Bo)+numel(L)+numel(K.Ak)+9);
fprintf('cumple = %d\n', D.cumple);
save(fullfile(aqui, 'mpc_hinf.mat'), 'D');
end

function [li, ls] = cotas(D, previo, qmax)
% Cotas de z en desviaciones. previo = [Qj; rg] anterior en desviaciones.
nb = D.nb; a = D.rg_min - D.rg0; b = D.rg_max - D.rg0;
li = [-D.u0(1)*ones(nb,1); a*ones(nb,1)]; ls = [(qmax - D.u0(1))*ones(nb,1); b*ones(nb,1)];
li(nb+1) = max(a, previo(2) - D.drg_max); ls(nb+1) = min(b, previo(2) + D.drg_max);
end

function z = qp_caja(H, f, li, ls, z, barridos)
% min 0.5*z'*H*z + f'*z con li <= z <= ls, descenso por coordenadas.
for s = 1:barridos
    for i = 1:numel(z)
        z(i) = min(ls(i), max(li(i), z(i) - (H(i,:)*z + f(i))/H(i,i)));
    end
end
end
