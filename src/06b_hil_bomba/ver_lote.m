function ver_lote(caso)
% VER_LOTE  Muestra en vivo el lote que esta corriendo hil_mpc en otra ventana de MATLAB.
%
%   Solo lee la copia que hil_mpc guarda cada 10 h simuladas (unos 2 min reales).
%   No se conecta al PLC. Cerrar la figura no detiene el lote.
if nargin < 1, caso = 1; end
aqui = fileparts(mfilename('fullpath'));
origen = fullfile(aqui, sprintf('resultado_hil_caso_%d_parcial.mat', caso));
copia = [tempname '.mat']; limpia = onCleanup(@() borrar(copia));
g = figure('Name', 'Lote MPC + H infinito', 'NumberTitle', 'off', 'Color', 'w', 'Position', [80 60 1100 820]);
tl = tiledlayout(g, 4, 1); title(tl, 'Esperando los primeros datos (unos 3 min)...');
visto = 0;
while ishandle(g)
    d = dir(origen);
    % solo lee archivos ya cerrados: asi nunca coincide con el guardado del lote
    if ~isempty(d) && d.datenum ~= visto && (now - d.datenum)*86400 > 5
        try
            copyfile(origen, copia); S = load(copia, 'Rp'); visto = d.datenum; dibujar(tl, S.Rp);
        catch e
            fprintf('Reintento: %s\n', e.message);
        end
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
title(tl, sprintf('Caso %d: %.0f de 240 h | cerveza %.3f °C | error máximo %.4f °C | etapa %d', ...
    R.caso, h(end), R.x(end,6), max(abs(e)), R.plc(end,3)));
drawnow;
end

function dibuja(tl, n, h, y, rotulo, nombres)
a = nexttile(tl, n); plot(a, h, y); grid(a, 'on'); xlim(a, [0 240]); ylabel(a, rotulo);
if ~isempty(nombres), legend(a, nombres); end
end

function borrar(f)
if exist(f, 'file'), delete(f); end
end
