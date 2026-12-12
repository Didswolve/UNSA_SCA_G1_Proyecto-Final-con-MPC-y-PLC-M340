function exportar_mpc_st()
% EXPORTAR_MPC_ST  Escribe MPC_Datos.st (matrices del MPC y del H infinito para el M340)
% y repeticion_casos.csv (medidas y mandos de MATLAB, para comparar el ST).
aqui = fileparts(mfilename('fullpath')); d04 = fullfile(fileparts(aqui), '04b_mpc_bomba');
addpath(fullfile(fileparts(aqui), '02c_control_robusto_hinf', 'matlab'));
S = load(fullfile(d04, 'mpc_hinf.mat'), 'D'); D = S.D; assert(D.cumple);
p = D.p; K = p.h; Cd = p.mj*p.cp; ca = K.Ck';
assert(isequal([D.nz D.Np D.n10 D.barridos K.nx], [10 24 10 80 4]), 'Las dimensiones no son las de MPC_Control.st');

f = fopen(fullfile(aqui, 'MPC_Datos.st'), 'w'); c = onCleanup(@() fclose(f));
fprintf(f, '(* Generado por exportar_mpc_st.m. No editar a mano. *)\nIF NOT DatosOK THEN\n');
mat('mH', D.H); Hx = D.Hx; Hx(:,1) = Hx(:,1) - sum(D.Hr, 2); mat('mHx', Hx); mat('mHr', D.Hr); vec('mFe', D.fe); vec('mDi', 1./diag(D.H));
mat('oA', D.Ao - eye(5)); mat('oB', D.Bo); mat('oL', D.L);
mat('hAk', K.Ak); vec('hBk', K.Bk/K.Tscale); vec('hCk', K.Ck); vec('hAw', 0.2*ca/(K.Ck*ca)/K.Pscale);
esc('hDk', K.Dk/K.Tscale); esc('cPh0', K.P0_W); esc('cPs', K.Pscale); esc('cPmax', p.Pmax); esc('cDP', p.dPmax*p.Ts);
esc('cHuQ', D.Hu(1,1)); esc('cHuR', D.Hu(6,2)); esc('cDRg', D.drg_max);
esc('cTb0', D.x0(1)); esc('cTg0', D.x0(2)); esc('cQj0', D.u0(1)); esc('cPm0', D.u0(2));
esc('cCd', Cd); esc('cEf', -expm1(-p.UAj/Cd));
fprintf(f, '    DatosOK := TRUE;\nEND_IF;\n');

S = load(fullfile(d04, 'resultados_mpc_hinf.mat'), 'R'); M = [];
for caso = 1:numel(S.R)
    r = S.R(caso).mpc; n = numel(r.t);
    M = [M; caso*ones(n,1), (0:n-1)', round(1000*r.y), double(r.finS), ...
        round([1e5*r.u(:,1), 10*r.u(:,2), 1000*r.u(:,5), 1000*r.u(:,4)]), r.u(:,3)]; %#ok<AGROW>
end
writematrix(M, fullfile(aqui, 'repeticion_casos.csv'));
fprintf('MPC_Datos.st y repeticion_casos.csv (%d muestras) escritos\n', size(M,1));

    function mat(n, A)
        for i = 1:size(A,1), for j = 1:size(A,2), fprintf(f, '    %s[%d,%d] := %s;\n', n, i-1, j-1, num(A(i,j))); end, end
    end
    function vec(n, v), for i = 1:numel(v), fprintf(f, '    %s[%d] := %s;\n', n, i-1, num(v(i))); end, end
    function esc(n, v), fprintf(f, '    %s := %s;\n', n, num(v)); end
end

function s = num(v)
if abs(v) < 1e-30, s = '0.0'; else, s = sprintf('%.8E', v); end
end
