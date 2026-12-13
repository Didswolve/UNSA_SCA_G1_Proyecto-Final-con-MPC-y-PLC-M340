function ver_lote(carpeta)
% VER_LOTE  Sigue solo la carpeta que hil_mpc imprime antes de iniciar el ensayo.
% Se ejecuta desde otra sesion de MATLAB y no abre una conexion con el PLC.
assert(nargin == 1 && (ischar(carpeta) || isstring(carpeta)) && ...
    isfile(fullfile(carpeta,'registro.mat')), 'Indique la carpeta de una captura de hil_mpc.');
s = load(fullfile(carpeta,'registro.mat'), 'registro');
g = figure('Name', s.registro.id, 'NumberTitle', 'off', 'Color', 'w', 'Position', [80 60 1100 820]);
tl = tiledlayout(g, 4, 1); title(tl, 'Esperando el primer parcial o el resultado final...');
visto = '';
while ishandle(g)
    final = fullfile(carpeta,'resultado.mat');
    d = dir(fullfile(carpeta,'parcial_k*.mat'));
    if isfile(final)
        origen = final; variable = 'R';
    elseif ~isempty(d)
        [~, j] = max([d.datenum]);
        origen = fullfile(carpeta, d(j).name); variable = 'Rp';
    else
        pause(3); continue
    end
    if ~strcmp(origen,visto)
        try
            reg = load(origen, variable);
        catch e
            fprintf('Reintento de lectura: %s\n', e.message);
            pause(3); continue
        end
        R = reg.(variable);
        assert(strcmp(R.registro.id, s.registro.id), 'La captura pertenece a otro ensayo.');
        dibujar(tl, R);
        if strcmp(variable,'R'), break; end
        visto = origen;
    end
    pause(3);
end
end

function dibujar(tl, R)
h = R.t/3600; e = R.x(:,6) - R.u(:,4);
dibuja(tl, 1, h, [R.x(:,6) R.u(:,4)], 'Cerveza (°C)', {'Medida', 'Referencia'});
dibuja(tl, 2, h, e, 'Error (°C)', {});
dibuja(tl, 3, h, [R.x(:,7) R.u(:,5)], 'Glicol (°C)', {'Glicol', 'Consigna del MPC'});
dibuja(tl, 4, h, R.u(:,2), 'Compresor (W)', {});
xlabel(nexttile(tl, 4), 'Tiempo simulado (h)');
title(tl, sprintf('Caso %d: %.2f h | cerveza %.3f °C | error máximo %.4f °C | etapa %d', ...
    R.caso, h(end), R.x(end,6), max(abs(e)), R.plc(end,3)));
drawnow;
end

function dibuja(tl, n, h, y, rotulo, nombres)
a = nexttile(tl, n); plot(a, h, y); grid(a, 'on'); xlim(a, [0 240]); ylabel(a, rotulo);
if ~isempty(nombres), legend(a, nombres); end
end
