function [R, carpeta] = hil_mpc(varargin)
% HIL_MPC  Planta de 8 estados en MATLAB controlada por el MPC + H infinito del M340.
%
%   MATLAB envia Tb, Tg y el aviso de azucar agotado; el PLC devuelve la apertura de la
%   mezcladora y la potencia del compresor. Cada muestra son 30 s simulados. Sin Factory I/O.
%
%   [R, carpeta] = hil_mpc()          caso 1, lote completo, simulador de este equipo
%   hil_mpc('caso',5,'k_max',2880)    caso 5, primeras 24 h
%   hil_mpc('corte_k',500)            corta el caudal en la muestra 500 (prueba de fallo)
%
%   Solo acepta el simulador local. Para el PLC real hay que pedirlo: 'plc_real',true.
o = struct('ip','127.0.0.1','puerto',502,'unidad',1,'caso',1,'k_max',28800,'corte_k',Inf,'plc_real',false);
for i = 1:2:numel(varargin)
    assert(isfield(o, varargin{i}), 'Opcion desconocida: %s', varargin{i}); o.(varargin{i}) = varargin{i+1};
end
assert(o.plc_real || strcmp(o.ip, '127.0.0.1'), 'Esa direccion no es el simulador local; falta ''plc_real'',true');
aqui = fileparts(mfilename('fullpath'));
addpath(fullfile(fileparts(aqui), '02c_control_robusto_hinf', 'matlab'));
p = parametros_robusto(o.caso);
equipo = 'sim'; nombre = 'M340 simulado'; if o.plc_real, equipo = 'plc_real'; nombre = 'M340 real'; end   % archivos separados

% Reservar una carpeta exclusiva antes de abrir la conexion y arrancar los relojes.
registro = identificar_ensayo(o, equipo, p.Ts, [mfilename('fullpath') '.m']);
carpeta = fullfile(fileparts(fileparts(aqui)), 'ensayos_locales', registro.id);
destino = java.io.File(carpeta);
assert(destino.mkdirs(), 'No se pudo crear una carpeta nueva en %s', carpeta);
save(fullfile(carpeta, 'registro.mat'), 'registro');
fprintf('Carpeta de captura: %s\n', carpeta);

so = []; sal = []; ent = []; trans = 0; ntx = 0;
conecta(); cierre = onCleanup(@() so.close());

%% Reposo y marcha
n = o.k_max + 1; x = p.x0; fb = [0 0]; c_ant = nan(1,5); f_ant = NaN; k = 0;
if leeM(111, 1), escribeM(101, 1); pause(0.3); end
assert(~leeM(111, 1), 'El PLC sigue con un lote activo');
escribeM(100, [0 0]); medir(); campo(leeM(110, 5)); pause(0.2);
escribeM(100, 1); t1 = tic;
while ~leeM(111, 1), assert(toc(t1) < 3, 'El PLC no arranca: comprobar RUN y el programa MPC'); end
escribeM(100, 0);
fprintf('Lote en marcha, caso %d\n', o.caso);

%% Lote
X = nan(n, 10); U = nan(n, 5); Z = nan(n, 18); W = nan(n, 8); Y = nan(n, 2); F = nan(n, 1); lat = nan(n, 1);
motivo = 'limite de muestras'; t0 = tic;
for k = 0:o.k_max
    if k > 0 && mod(k, 2000) == 0, cierre = []; conecta(); cierre = onCleanup(@() so.close()); end   %#ok<NASGU> conexion nueva: el USB del M340 se cuelga con mucho trafico
    if mod(k, 200) == 0, c_ant = nan(1,5); f_ant = NaN; end       % refresco periodico
    t1 = tic; y = medir(); w = [];
    if mod(k, 10) == 0, pausa(55); else, pausa(6); end                % el PLC calcula; asi casi basta una lectura
    while isempty(w)
        if k < 3 || mod(k, 20) == 0 || k == o.corte_k || toc(t1) > 0.5, campo(leeM(110, 5)); end
        v = leeW(310, 8);
        if v(4) == k || v(3) < 1 || v(3) > 3, w = v; else, pausa(5); end   % etapas 1 a 3 = lote activo
        assert(toc(t1) < 8, 'Sin respuesta del PLC en K = %d', k);
    end
    i = k + 1; lat(i) = toc(t1);
    u = [w(1)/1e5; w(2)/10; double(w(3) >= 2 && w(3) <= 4); w(6)/1000; w(5)/1000];
    X(i,:) = x'; U(i,:) = u'; W(i,:) = w; Y(i,:) = y; F(i) = f_ant;
    [~, zz] = balances_proceso_hinf(k*p.Ts, x, u, p); Z(i,:) = zz';
    if (w(3) < 1 || w(3) > 3) && ~leeM(111, 1)
        w = leeW(310, 8); W(i,:) = w;
        if w(3) == 4, motivo = 'lote terminado'; else, motivo = sprintf('detenido en etapa %d', w(3)); end
        break
    end
    x = paso_proceso_hinf(k*p.Ts, x, u, p, p.Ts);
    if mod(k, 1200) == 0
        fprintf('  t = %5.1f h  etapa %d  Tb = %7.3f C  ref = %7.3f C  Tg = %7.3f C  P = %5.1f W  V1 = %.3f %%\n', ...
            k*p.Ts/3600, w(3), X(i,6), u(4), X(i,7), u(2), 100*u(1));
        if k > 0                                                   % copia por si el equipo se apaga
            Rp = struct('registro', registro, 'caso', o.caso, 't', (0:k)'*p.Ts, 'x', X(1:i,:), 'u', U(1:i,:), 'plc', W(1:i,:), 'latencia_s', lat(1:i));
            save(fullfile(carpeta, sprintf('parcial_k%05d.mat', k)), 'Rp');
        end
    end
end
if leeM(111, 1), escribeM(101, 1); pause(0.2); escribeM(101, 0); end    % lote parcial: Paro
m = i; if strcmp(motivo, 'lote terminado'), m = i - 1; end              % la ultima muestra ya va con salidas a cero
R = struct('caso', o.caso, 'motivo', motivo, 'duracion_real_s', toc(t0), 't', (0:m-1)'*p.Ts, 'x', X(1:m,:), ...
    'u', U(1:m,:), 'z', Z(1:m,:), 'plc', W(1:i,:), 'y', Y(1:m,:), 'finS', F(1:m), 'latencia_s', lat(1:i), 'p', p);

R.registro = registro;
save(fullfile(carpeta, 'resultado.mat'), 'R');

%% Resumen
e = R.x(:,6) - R.u(:,4);
fprintf('%s: %.1f h simuladas en %.0f s reales\n', motivo, (i-1)*p.Ts/3600, R.duracion_real_s);
fprintf('Error de cerveza: maximo %.4f C, RMSE %.5f C | glicol %.2f a %.2f C | compresor %.2f kWh\n', ...
    max(abs(e)), sqrt(mean(e.^2)), min(R.x(:,7)), max(R.x(:,7)), sum(R.u(1:i-1,2))*p.Ts/3.6e6);
fprintf('Respuesta del PLC: media %.0f ms, maxima %.0f ms | tarea MAST maxima: %d ms | etapa final %d\n', ...
    1000*mean(R.latencia_s), 1000*max(R.latencia_s), max(W(1:i,8)), W(i,3));
fprintf('Consultas Modbus por muestra: %.1f\n', ntx/i);
S = fullfile(fileparts(aqui), '04b_mpc_bomba', 'resultados_mpc_hinf.mat');
if exist(S, 'file') && isinf(o.corte_k)
    fprintf('Referencia local para la comparacion: %s\n', S);
    A = load(S, 'R');
    if numel(A.R) >= o.caso && ~isempty(A.R(o.caso).mpc) && size(A.R(o.caso).mpc.x,1) >= m
        a = A.R(o.caso).mpc;
        fprintf('Frente a la simulacion solo MATLAB: Tb %.4f C, Tg %.4f C, P %.1f W de diferencia maxima\n', ...
            max(abs(a.x(1:m,6)-R.x(:,6))), max(abs(a.x(1:m,7)-R.x(:,7))), max(abs(a.u(1:m,2)-R.u(:,2))));
    else
        warning('La referencia guardada no cubre este caso o tramo.');
    end
end

h = R.t/3600; g = figure('Visible', 'off', 'Color', 'w', 'Position', [100 100 1000 800]);
tl = tiledlayout(g, 4, 1); title(tl, sprintf('MPC + H\\infty en el %s, planta en MATLAB, caso %d', nombre, o.caso));
nexttile; plot(h, R.x(:,6), h, R.u(:,4), '--'); grid on; ylabel('Cerveza (°C)'); legend('Medida', 'Referencia');
nexttile; plot(h, e); grid on; ylabel('Error (°C)');
nexttile; plot(h, R.x(:,7), h, R.u(:,5), '--'); grid on; ylabel('Glicol (°C)'); legend('Glicol', 'Consigna del MPC');
nexttile; plot(h, R.u(:,2)); grid on; ylabel('Compresor (W)'); xlabel('Tiempo simulado (h)');
exportgraphics(g, fullfile(carpeta, 'resultado.png'), 'Resolution', 130); close(g);

%% ---------------- funciones anidadas ----------------
    function conecta()
        so = java.net.Socket(); so.connect(java.net.InetSocketAddress(o.ip, o.puerto), 3000);
        so.setTcpNoDelay(true); so.setSoTimeout(3000); trans = 0;
        sal = so.getOutputStream(); ent = java.io.DataInputStream(so.getInputStream());
    end
    function y = medir()
        [~, ~, ruido] = condiciones_tiempo_robusto(k*p.Ts, p);
        y = round(1000*[x(6), x(7) + ruido]); f = double(x(4) <= p.fraccion_fin*p.S0);
        if ~isequal(f, f_ant), escribeM(102, f); f_ant = f; end          % antes que K
        escribeW(300, [y k]); y = y/1000;                                % K viaja en la misma trama
    end
    function campo(b)                                                    % b = %M110..%M114
        fb = double([b(3) b(4)]);
        c = double([fb(2) && k < o.corte_k, true, fb(1), fb(2), true]);  % FlujoOK PermFrio FbVent FbBomba SegOK
        if ~isequal(c, c_ant), escribeM(103, c); c_ant = c; end
    end
    function v = leeM(d, c)
        r = pdu([1 alto(d) alto(c)]);
        bits = flipud(reshape(dec2bin(r(3:end), 8).' == '1', 8, [])); v = bits(1:c);
    end
    function escribeM(d, v)
        c = numel(v); nb = ceil(c/8); pal = zeros(1, 8*nb); pal(1:c) = v;
        pdu([15 alto(d) alto(c) nb (2.^(0:7))*reshape(pal, 8, nb)]);
    end
    function v = leeW(d, c)
        r = pdu([3 alto(d) alto(c)]); v = r(3:2:end)*256 + r(4:2:end);
        v(v > 32767) = v(v > 32767) - 65536;
    end
    function escribeW(d, v)
        c = numel(v); v = mod(v(:).', 65536);
        pdu([16 alto(d) alto(c) 2*c reshape([floor(v/256); mod(v, 256)], 1, [])]);
    end
    function r = pdu(q)
        trans = mod(trans + 1, 65536); ntx = ntx + 1;
        sal.write(typecast(uint8([alto(trans) 0 0 alto(numel(q) + 1) o.unidad q]), 'int8')); sal.flush();
        c = zeros(1, 7); for jj = 1:7, c(jj) = ent.readUnsignedByte(); end
        r = zeros(1, c(5)*256 + c(6) - 1); for jj = 1:numel(r), r(jj) = ent.readUnsignedByte(); end
        assert(isequal(c(1:2), alto(trans)), 'Respuesta Modbus fuera de orden');
        assert(r(1) < 128, 'El PLC rechazo la funcion Modbus %d', q(1));
    end
end

function pausa(ms), java.lang.Thread.sleep(ms); end
function h = alto(v), h = [floor(v/256) mod(v, 256)]; end

function registro = identificar_ensayo(o, equipo, Ts, cliente)
% Hash del cliente MATLAB que prepara esta captura. La CPU no informa su version.
fid = fopen(cliente, 'rb');
assert(fid ~= -1, 'No se pudo leer el cliente MATLAB.');
cerrar = onCleanup(@() fclose(fid));
md = java.security.MessageDigest.getInstance('SHA-256');
md.update(fread(fid, Inf, '*int8'));
huella = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2).', 1, []));
utc = char(datetime('now','TimeZone','UTC','Format','yyyyMMdd''T''HHmmssSSS''Z'''));
corte = 'lote';
if isfinite(o.corte_k), corte = sprintf('corte%d', o.corte_k); end
id = sprintf('%s_%s_c%d_k%d_%s_%s', utc, equipo, o.caso, o.k_max, corte, huella(1:10));
registro = struct('id', id, 'inicio_utc', utc, 'cliente_sha256', huella, ...
    'matlab', version('-release'), 'equipo', equipo, 'caso', o.caso, 'Ts_s', Ts, ...
    'k_max', o.k_max, 'corte_k', o.corte_k, 'unidad', o.unidad);
end
