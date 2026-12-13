# Capturas del MPC en el simulador de Control Expert

El [cliente MATLAB](hil_mpc.m) intercambia temperaturas y órdenes por Modbus TCP. Para preparar el simulador local se sigue la [guía de reproducción](../../REPRODUCCION.md). Los [seis registros del informe](../../datos/README.md) se consultan directamente en CSV.

## Capturar dos ensayos sin mezclar sus resultados

Desde la raíz del repositorio, con el simulador en reposo, ejecutar en MATLAB R2024a el lote nominal. El cliente muestra la ruta de la captura antes de iniciar la comunicación.

```matlab
raizProyecto = pwd;
addpath(fullfile(raizProyecto,'src','06b_hil_bomba'))
addpath(fullfile(raizProyecto,'src','informe'))
[lote, carpetaLote] = hil_mpc('caso',1,'k_max',28800);
csvLote = exportar_datos(lote);
```

Cuando el simulador vuelva a estar en reposo, iniciar el ensayo de corte de caudal. El segundo ejemplo exporta desde el MAT guardado en disco.

```matlab
[corte, carpetaCorte] = hil_mpc('caso',1,'corte_k',100);
csvCorte = exportar_datos(fullfile(carpetaCorte,'resultado.mat'));
assert(~strcmp(carpetaLote,carpetaCorte) && ~strcmp(csvLote,csvCorte))
```

Cada ejecución reserva su propia carpeta en `ensayos_locales/`. Su nombre identifica el inicio en UTC, el destino, el caso, el límite de muestras, el corte programado y los primeros diez caracteres de la huella SHA-256 de `hil_mpc.m`. La ficha `registro.mat` conserva la huella completa, la versión de MATLAB y los parámetros del ensayo. La huella identifica el archivo del cliente. La versión de la aplicación residente en el PLC se verifica por separado en Control Expert.

Los archivos `parcial_k*.mat` guardan el avance cada 1 200 pasos, equivalentes a 10 h de proceso. En otra sesión se puede seguir la carpeta indicada con `ver_lote(carpetaLote)` asignando a la variable la ruta que se imprimió al inicio. Si se interrumpe el enlace, se puede exportar un parcial existente con `exportar_datos(fullfile(carpetaLote,'parcial_k01200.mat'))` o resumir sus primeras cinco horas con `resumir_parcial(fullfile(carpetaLote,'parcial_k01200.mat'),5)`.

## Comparar con las capturas del informe

Cada llamada a [exportar_datos](../informe/exportar_datos.m) crea otra carpeta bajo `ensayos_locales/`. Los archivos `datos/captura.csv` y `datos/captura_palabras.csv` siguen las [escalas del MPC](../../datos/README.md). La ficha `registro.json` se escribe al finalizar la exportación. Permite identificar el caso, la etapa final y la captura de origen. El lote completo incluye una fila de cierre adicional en la tabla de palabras.

La siguiente comprobación compara el lote y el fallo con los CSV históricos del simulador. En el registro original el último acuse fue 99. La comprobación exige la etapa 5 y ambos mandos en cero. Se muestran por separado el acuse y el índice del corte porque el cliente escribe el contador antes de actualizar la confirmación de caudal.

```matlab
nuevo = readtable(fullfile(csvLote,'datos','captura.csv'));
previo = readtable(fullfile(raizProyecto,'datos','plc_simulado_240h.csv'));
assert(height(nuevo)==height(previo) && max(abs(nuevo.t_h-previo.t_h))<1e-8)
disp(max(abs(nuevo.Tb_C-previo.Tb_C)))
w = readtable(fullfile(csvCorte,'datos','captura_palabras.csv'));
w0 = readtable(fullfile(raizProyecto,'datos','plc_simulado_corte_caudal_1_palabras.csv'));
campos = {'Val100k','Pot10','Etapa'};
assert(height(w)>=101 && isequal(w{end,campos},w0{end,campos}))
assert(isequal(w{end,campos},[0 0 5]))
disp(table([height(w0)-1; height(w)-1],[w0.Ack(end); w.Ack(end)], ...
    'VariableNames',{'K_final','Ack'},'RowNames',{'historico','nuevo'}))
```

Los MAT anteriores sin ficha se pueden exportar si contienen una única variable de captura `R` o `Rp`. La procedencia queda sin identificar cuando falta el registro. La llamada sin argumentos, `exportar_datos()`, se reserva para los cinco casos numéricos calculados con `probar_mpc_hinf(1:5)`.
