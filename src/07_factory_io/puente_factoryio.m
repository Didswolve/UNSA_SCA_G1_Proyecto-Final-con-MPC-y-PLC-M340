function R = puente_factoryio(varargin)
% PUENTE_FACTORYIO  Planta del fermentador (MATLAB) <-> PLC con PI y supervisor <-> Factory I/O.
%
%   MATLAB simula la planta de 7 estados del primer avance (04/11/2026) y hace de
%   sensores de campo. El PLC (M340, simulador de Control Expert o PLC_virtual_M340.ps1)
%   ejecuta la logica PI de las 38 redes en ST o en el emulador. Factory I/O muestra los
%   tanques y la botonera, conectado al mismo PLC.
%
%   puente_factoryio                        con la escena de Factory I/O conectada
%   puente_factoryio('escena',false,'arranque',true)   ensayo sin Factory I/O
%
% Opciones (nombre, valor):
%   ip '127.0.0.1' | puerto 502 | unidad 1   servidor Modbus del PLC
%   escena true      usa la emergencia, el reset, el corte de caudal y los niveles de la escena
%   arranque false   true: MATLAB pulsa Marcha (solo ensayos)
%   caso 1           escenario de parametros_cierre (1..5)
%   k_max 28800      ultima muestra (cada K = 30 s simulados)
%   pausa_s 0        espera real entre muestras; 0 = lo mas rapido posible
%   corte_k Inf      muestra en la que se corta el caudal (ensayo de fallo F2)
%   graficas true
%
% Direcciones: las del Ladder (%M100-107, %M110-114, %MW300-304, %MW310-313).
% Anadidas solo para la escena, libres en el Ladder:
%   %M97 corte de caudal | %M98 emergencia NC (1 = sana) | %M99 reset del lote
%   %MW320/321 valvulas de llenado | %MW330/331 niveles (0..1000)

o = struct('ip','127.0.0.1','puerto',502,'unidad',1,'escena',true,'arranque',false, ...
    'caso',1,'k_max',28800,'pausa_s',0,'corte_k',Inf,'graficas',true);
for i = 1:2:numel(varargin)
    assert(isfield(o, varargin{i}), 'Opcion desconocida: %s', varargin{i});
    o.(varargin{i}) = varargin{i+1};
end
aqui = fileparts(mfilename('fullpath'));
addpath(fullfile(aqui, 'planta', 'matlab'));
p = parametros_cierre(o.caso);

% Cliente Modbus TCP minimo sobre un socket Java con TCP_NODELAY (varias veces mas
% rapido que modbus(), que limita el lote a unos 125 ms por muestra).
try
    so = java.net.Socket();
    so.connect(java.net.InetSocketAddress(o.ip, o.puerto), 3000);
    so.setTcpNoDelay(true); so.setSoTimeout(3000);
catch err
    error('No hay PLC en %s:%d. Poner en RUN el simulador de Control Expert o PLC_virtual_M340.ps1.\n%s', ...
        o.ip, o.puerto, err.message);
end
cierre = onCleanup(@() so.close());
sal = so.getOutputStream();
ent = java.io.DataInputStream(so.getInputStream());
trans = 0;
fprintf('Conectado al PLC en %s:%d\n', o.ip, o.puerto);

while true
    %% Reposo: K = 0, sensores iniciales, llenado de tanques y espera de Marcha
    x = p.x0;
    k_actual = 0;                                     % compartidas con x_sensores y campo
    fb = [0 0];                                       % [FbVent FbBomba]
    finS_ant = NaN; campo_ant = nan(1, 5);            % los %M solo se escriben al cambiar
    if leeM(111, 1)
        fprintf('El PLC tiene un lote anterior activo; espero a que su vigilancia (5 s) lo detenga...\n');
        t2 = tic;
        while leeM(111, 1)
            assert(toc(t2) < 15, 'El lote anterior sigue activo: pulsar Paro y volver a empezar.');
            pause(0.2);
        end
    end
    x_sensores(0);
    if o.arranque, escribeM(100, [0 0]); pause(0.1); end   % Marcha y Paro en reposo
    fprintf('Reposo: llenando tanques y esperando Marcha...\n');
    aviso = tic;
    while true
        if o.escena
            nivel = leeW(330, 2);
            escribeW(320, 1000 * (nivel < 700));      % valvula abierta hasta 70 %
            listo = all(nivel >= 690);
        else
            listo = true;
        end
        b = leeM(97, 18);                             % %M97 ... %M114
        campo(b, listo);
        if o.arranque && listo && ~b(15), escribeM(100, 1); end
        if b(15), break; end                          % %M111 Activo
        if toc(aviso) > 10
            aviso = tic;
            if o.escena
                fprintf('  niveles %.0f %% / %.0f %%, emergencia %s\n', nivel/10, ...
                    texto(b(2), 'sana', 'PULSADA o escena sin conectar'));
            end
        end
        pause(0.05);
    end
    if o.arranque, escribeM(100, 0); end
    if o.escena, escribeW(320, [0 0]); end
    fprintf('Lote en marcha.\n');

    %% Lote: una muestra = 30 s simulados
    L = nan(o.k_max + 1, 12);  % K Tb Tg Ref Val1000 Comp Etapa Qfer Qj Qe W S
    ultima = 0; compAnt = 0; motivo = 'fin'; n = 0; t0 = tic; hueco = 0; tm = tic;
    for k = 0:o.k_max
        if mod(k, 200) == 0, finS_ant = NaN; campo_ant = nan(1, 5); end   % refresco periodico
        x_sensores(k);
        dt_r = toc(tm); tm = tic; if dt_r > hueco, hueco = dt_r; k_hueco = k; end
        w = espera_acuse(k);
        if isempty(w), motivo = 'sin acuse del PLC'; break; end

        % Realimentar contactores hasta que KM1 quede en su valor definitivo
        for j = 1:200
            b = leeM(97, 18);
            cambio = campo(b, true);
            if ~cambio && b(14) == (b(16) && fb(1)), break; end
        end
        if o.escena && b(3), motivo = 'reset'; break; end
        if ~b(15), w = leeW(310, 4); end              % lote terminado o en fallo: etapa definitiva
        etapa = w(3); comp = double(b(14));
        if comp ~= compAnt, ultima = k * p.Ts; compAnt = comp; end

        u = [w(1)/1000; comp; double(etapa >= 2); w(2)/100; ultima];
        [~, z] = balances_cierre(k * p.Ts, x, u, p);
        n = n + 1;
        L(n, :) = [k x(6) x(7) w(2)/100 w(1) comp etapa z(1) z(2) z(3) z(4) x(4)];
        if ~b(15), motivo = texto(etapa == 4, 'fin', sprintf('detenido en etapa %d', etapa)); break; end
        x = paso_cierre(k * p.Ts, x, u, p);

        if mod(k, 1200) == 0
            fprintf('  t = %5.1f h  etapa %d  Tb = %6.2f C  Tg = %6.2f C  V1 = %4.1f %%  KM1 = %d\n', ...
                k * p.Ts / 3600, etapa, L(n,2), L(n,3), L(n,5)/10, comp);
        end
        if o.pausa_s > 0, pause(o.pausa_s); end
    end
    L = L(1:n, :);
    fprintf('Mayor pausa entre muestras: %.2f s (K = %d; la vigilancia del Ladder salta a los 5 s)\n', hueco, k_hueco);
    R = resumen(L, motivo, toc(t0));
    if ~o.escena, return; end

    fprintf('Pulsar Reset en la escena para preparar otro lote (Ctrl+C para salir).\n');
    while true
        b = leeM(97, 18);
        campo(b, true);
        if b(3), break; end
        pause(0.1);
    end
end

%% ---------------- funciones anidadas ----------------
    function x_sensores(k)
        bio = cinetica_cierre(x(1:5), x(6), p);
        Qfer = -p.Hfer * p.V_L * bio(4);
        finS = double(x(4) <= p.fraccion_fin * p.S0);                  % se escribe antes que K
        if ~isequal(finS, finS_ant), escribeM(102, finS); finS_ant = finS; end
        escribeW(300, round([100*x(6) 100*x(7) 100*p.Ta 10*Qfer k]));  % K viaja en la misma trama
        k_actual = k;
    end

    function cambio = campo(b, tanques_ok)
        % b = %M97..%M114. Devuelve true si algun contactor cambio.
        nuevo = double([b(16) b(17)]);                % KM2 ventilador, KM3 bomba
        cambio = any(nuevo ~= fb);
        fb = nuevo;
        corte = (o.escena && b(1)) || k_actual >= o.corte_k;
        seg = tanques_ok && (~o.escena || b(2));
        c5 = double([fb(2) && ~corte, true, fb(1), fb(2), seg]);   % FlujoOK PermFrio FbVent FbBomba SegOK
        if ~isequal(c5, campo_ant), escribeM(103, c5); campo_ant = c5; end
    end

    function w = espera_acuse(k)
        t1 = tic; w = [];
        while toc(t1) < 4
            v = leeW(310, 4);
            if v(4) == k, w = v; return; end
            if ~leeM(111, 1), w = v; return; end      % el PLC detuvo el lote
        end
    end

    function v = leeM(d, c)
        r = pdu([1 alto(d) alto(c)]);
        bits = reshape(dec2bin(r(3:end), 8).' == '1', 8, []);
        bits = flipud(bits);
        v = bits(1:c);
    end
    function escribeM(d, v)
        c = numel(v); nb = ceil(c / 8);
        pal = zeros(1, 8 * nb); pal(1:c) = v;
        by = (2 .^ (0:7)) * reshape(pal, 8, nb);
        pdu([15 alto(d) alto(c) nb by]);
    end
    function v = leeW(d, c)
        r = pdu([3 alto(d) alto(c)]);
        v = r(3:2:end) * 256 + r(4:2:end);
        v(v > 32767) = v(v > 32767) - 65536;
    end
    function escribeW(d, v)
        c = numel(v); v = mod(v(:).', 65536);
        by = reshape([floor(v / 256); mod(v, 256)], 1, []);
        pdu([16 alto(d) alto(c) 2*c by]);
    end
    function r = pdu(q)
        trans = mod(trans + 1, 65536);
        sal.write(typecast(uint8([alto(trans) 0 0 alto(numel(q) + 1) o.unidad q]), 'int8'));
        sal.flush();
        c = zeros(1, 7);
        for jj = 1:7, c(jj) = ent.readUnsignedByte(); end
        nr = c(5) * 256 + c(6) - 1; r = zeros(1, nr);
        for jj = 1:nr, r(jj) = ent.readUnsignedByte(); end
        assert(isequal(c(1:2), alto(trans)), 'Respuesta Modbus fuera de orden');
        assert(r(1) < 128, 'El PLC rechazo la funcion Modbus %d (excepcion %d): revisar memorias %%M y %%MW del proyecto.', q(1), r(min(2, nr)));
    end

    function R = resumen(L, motivo, seg)
        R = struct('motivo', motivo, 'muestras', size(L,1), 'duracion_real_s', seg);
        if isempty(L), disp(R); return; end
        h = L(:,1) * p.Ts / 3600;
        val = L(:,7) >= 1 & L(:,7) <= 3 & L(:,1) >= 2;
        R.horas = h(end);
        R.error_Tb_max_C = max([abs(L(val,2) - L(val,4)); NaN]);
        R.Tb_final_C = L(end,2);
        R.Tg_min_C = min(L(:,3)); R.Tg_max_C = max(L(:,3));
        R.arranques_KM1 = sum(diff([0; L(:,6)]) > 0);
        R.horas_KM1 = sum(L(:,6)) * p.Ts / 3600;
        R.energia_compresor_kWh = sum(L(:,11)) * p.Ts / 3.6e6;
        R.V1_max_pct = max(L(:,5)) / 10;
        R.etapa_final = L(end,7);
        disp(R);
        R.datos = L;
        R.columnas = {'K','Tb_C','Tg_C','Ref_C','Val1000','KM1','Etapa','Qfer_W','Qj_W','Qe_W','Wcomp_W','S_gL'};
        save(fullfile(aqui, 'resultado_factoryio.mat'), 'R');
        if o.graficas
            f = figure('Name', 'Fermentador con Ladder M340', 'Color', 'w');
            tiledlayout(f, 3, 1);
            nexttile; plot(h, L(:,2), h, L(:,4), '--'); grid on; ylabel('Cerveza (°C)'); legend('Tb', 'Consigna');
            nexttile; plot(h, L(:,3)); grid on; ylabel('Glicol (°C)'); yline([-19 -21], ':');
            nexttile; plot(h, L(:,5) / 10); grid on; ylabel('V1 (%)'); xlabel('Tiempo simulado (h)');
            exportgraphics(f, fullfile(aqui, 'resultado_factoryio.png'), 'Resolution', 150);
        end
    end
end

function s = texto(c, a, b)
if c, s = a; else, s = b; end
end

function h = alto(v)
h = [floor(v / 256) mod(v, 256)];
end
