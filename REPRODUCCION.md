# Reproducción de los ensayos

Los tiempos de 240 h y 30 h corresponden al reloj de la planta. El simulador de Control Expert tardó 1 975 s de reloj real en completar el [lote nominal](resultados/resumen_240h.txt). Todas las rutas parten de la raíz del repositorio.

## 1. Comprobar las cifras sin conectar un PLC

Con Python 3.12 y la biblioteca estándar se pueden ejecutar las dos revisiones.

```sh
python src/revisar_casos.py
python src/revisar_hil.py
python -m unittest discover -s tests -v
```

- [revisar_casos.py](src/revisar_casos.py) lee 144 005 filas de los cinco lotes, recalcula los errores y las integrales disponibles y los contrasta con la [tabla de MATLAB](resultados/comparacion_mpc_hinf.csv). Escribe [revision_casos.csv](resultados/revision_casos.csv).
- [revisar_hil.py](src/revisar_hil.py) empareja seis registros térmicos con las palabras del PLC. Verifica las escalas, los acuses y los mandos de cierre. Escribe [revision_hil.csv](resultados/revision_hil.csv).

El máximo del MPC en el caso 5 se obtiene de la columna `ErrTbMax_C` y vale 0,02899848 °C. La [guía de datos](datos/README.md) distingue las series exportadas de los indicadores disponibles solo en la tabla de MATLAB.

Las [pruebas](tests/) introducen errores en copias de los datos y comprueban que los verificadores los detecten. En la captura física del corte de caudal se emite una advertencia por el tiempo de la muestra 100. El dato de 46,1266 ms es inferior a la espera nominal de 55 ms de la versión publicada. No se corrigió el tiempo del registro.

### Contrastar la sintonía y el trabajo del compresor

```sh
python -m pip install -r requirements.txt
python src/contraste_pi.py
python src/figura_consigna.py
```

El [contraste del PI](resultados/contraste_pi.md) usa las matrices ya calculadas y los CSV originales. Primero verifica el PI con medidas frente a las 144 005 temperaturas de MATLAB. Después repite cinco lotes por variante, cambiando la consigna, la interfaz o las ganancias. El [CSV](resultados/contraste_pi.csv) reúne cinco reproducciones y quince simulaciones complementarias. La gráfica utiliza la variante `PI_rampa_interfaz`. El MPC de referencia procede de MATLAB.

## 2. Repetir la simulación numérica

En MATLAB R2024a, con el directorio actual en la raíz, se pueden usar directamente las matrices de control incluidas.

```matlab
raizProyecto = pwd;
addpath(fullfile(raizProyecto,'src','04b_mpc_bomba'))
T = probar_mpc_hinf(1:5);
disp(T(:,{'Caso','Control','ErrTbMax_C','ErrTgMax_C','Energia_kWh','Cumple'}))
```

La función genera `src/04b_mpc_bomba/resultados_mpc_hinf.mat` y una gráfica del primer caso. El MAT contiene las cuatro estrategias de cada lote. Para exportar los resultados se usa la función siguiente.

```matlab
addpath(fullfile(raizProyecto,'src','informe'))
sal = exportar_datos();
disp(sal)
```

La carpeta indicada por `sal` contiene `datos/`, `resultados/` y `registro.json`. Para comprobar la nueva simulación se pasa esa ruta a `python src/revisar_casos.py --raiz "RUTA_DE_SAL"`. Cada exportación tiene su propia carpeta en `ensayos_locales/`. Las capturas históricas quedan intactas.

### Recalcular los controladores

La verificación de la planta usa Simulink. El rediseño usa Control System Toolbox, Robust Control Toolbox y Optimization Toolbox. Las funciones pueden cambiar el directorio actual y sobrescribir las matrices de diseño. Para comparar con el diseño entregado, conviene usar una copia del proyecto.

```matlab
addpath(fullfile(raizProyecto,'src','02b_planta_bomba_calor','matlab'))
addpath(fullfile(raizProyecto,'src','02c_control_robusto_hinf','matlab'))
addpath(fullfile(raizProyecto,'src','03b_identificacion_bomba'))
VERIFICAR_INTEGRACION_BOMBA
DISENAR_HINFINITO
VERIFICAR_HINF_PROCESO
R = linealizar_planta_Qj();
D = disenar_mpc_hinf();
T = probar_mpc_hinf(1:5);
cd(raizProyecto)
```

El predictor utiliza `Qj` como entrada. El ensayo previo con la fracción de mezcla como entrada se conserva en [linealizar_planta_bomba.m](src/03b_identificacion_bomba/linealizar_planta_bomba.m). Los [criterios de aceptación](src/02c_control_robusto_hinf/matlab/metricas_proceso_hinf.m) se aplican a cada controlador y escenario.

## 3. Verificar el MPC en Control Expert

[Archivos de ensayo](src/06b_hil_bomba/) · [Flujo de MAST](figuras/d_flujo.pdf) · [Tiempos del control](figuras/d_tiempos.pdf) · [Mapa de señales](datos/README.md)

1. Abrir `MPC_M340.STU` en EcoStruxure Control Expert Classic 16.2. Los archivos STU están protegidos. La carpeta también contiene `MPC_M340.ZEF`, el intercambio `MPC_M340.XST` y los programas en texto plano.
2. Seleccionar **Simulation Mode** y comprobar que el destino es el simulador local. Cerrar antes el PLC virtual de la escena PI. Si el simulador pide la aplicación, seleccionar `MPC_M340_sim.STA`. Poner el simulador en RUN con el programa MPC.
3. En MATLAB, ejecutar un ensayo por vez con el simulador en reposo, sin la escena de Factory I/O. El cliente usa Modbus TCP local en el puerto 502. Cada acuse permite avanzar 30 s de proceso.

```matlab
addpath(fullfile(raizProyecto,'src','06b_hil_bomba'))
addpath(fullfile(raizProyecto,'src','informe'))
[lote, carpeta] = hil_mpc('caso',1,'k_max',28800);
csvLote = exportar_datos(lote);
```

Para el ensayo de fallo, iniciar otro lote desde reposo con `[corte, carpetaCorte] = hil_mpc('caso',1,'corte_k',100)`. En los dos registros históricos, la etapa final fue 5, ambos mandos quedaron en cero y el último acuse fue 99. El cliente escribe el contador antes de actualizar la confirmación de caudal. El acuse que devuelva otro ensayo dependerá del instante en que el PLC lea cada dato.

La [guía de capturas](src/06b_hil_bomba/README.md) explica la comparación de un lote nuevo con el histórico, los archivos parciales y la huella SHA-256 del cliente. El verificador `revisar_hil.py` comprueba los seis pares originales con sus nombres y duraciones de referencia.

### Contraste de las secciones ST con MATLAB

Después de ejecutar los cinco escenarios, `exportar_mpc_st()` actualiza las matrices de `MPC_Datos.st` y genera `repeticion_casos.csv`. El script `comparar_mpc_st.ps1` traduce las operaciones ST a C# y contrasta 144 000 decisiones con las mismas entradas. El [registro del contraste](resultados/comparacion_ST_MATLAB.txt) informa la diferencia máxima por señal y las pruebas de supervisión. La ejecución real en el M340 se analiza por separado.

Los generadores de XML admiten `-Esquemas` con la carpeta local de los XSD de Control Expert. El proyecto del simulador ya está generado. Las secciones ST y las 98 variables del MPC coinciden con la exportación usada para el banco. Se han reservado los archivos STU y ZEF que contienen la configuración específica de la CPU física.

La [escena de Factory I/O](src/07_factory_io/LEEME.md) usa otro programa y otra escala de temperatura.

## 4. Regenerar las figuras y el informe

Para las gráficas se emplearon Python 3.12, las versiones de [requirements.txt](requirements.txt) y la familia Latin Modern Roman. Cada programa escribe sus salidas en `figuras/` o `resultados/`.

```sh
python -m pip install -r requirements.txt
python src/analisis.py
python src/comprobacion.py
python src/resolucion.py
python src/esquemas.py
python src/plano_equipo.py
python src/informe/graficas.py
python src/zonarampa.py
python src/margenes.py
```

Los doce archivos `figuras/d_*.tex` son diagramas TikZ independientes. Sus PDF ya están incluidos. Para regenerar uno de ellos se ejecuta, por ejemplo, `pdflatex -halt-on-error d_mezcla.tex` en `figuras/` y después `pdftoppm -singlefile -png -r 210 d_mezcla.pdf d_mezcla` para la vista de GitHub. Para compilar la memoria con TeX Live, usar pdfLaTeX con soporte de español, Latin Modern, TikZ, `needspace`, `tocloft` y `titlesec`. Las tres pasadas actualizan el índice y las referencias cruzadas.

```sh
cd informe
pdflatex -halt-on-error Informe_MPC_M340_UNSA.tex
pdflatex -halt-on-error Informe_MPC_M340_UNSA.tex
pdflatex -halt-on-error Informe_MPC_M340_UNSA.tex
```

El archivo generado es `informe/Informe_MPC_M340_UNSA.pdf`. La versión compilada de esta entrega está en la [raíz del repositorio](Informe_MPC_M340_UNSA_46_paginas.pdf).
