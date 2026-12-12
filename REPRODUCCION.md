# Reproducción de los ensayos

Los tiempos de 240 h y 30 h corresponden al reloj de la planta. El simulador de Control Expert tardó 1 975 s de reloj real en completar el [lote nominal](resultados/resumen_240h.txt). Todas las rutas parten de la raíz del repositorio.

## 1. Comprobar las cifras sin conectar un PLC

Con Python 3.12 y la biblioteca estándar se pueden ejecutar las dos revisiones.

```sh
python src/revisar_casos.py
python src/revisar_hil.py
```

- [revisar_casos.py](src/revisar_casos.py) lee 144 005 filas de los cinco lotes, recalcula los errores y las integrales disponibles y los contrasta con la [tabla de MATLAB](resultados/comparacion_mpc_hinf.csv). Escribe [revision_casos.csv](resultados/revision_casos.csv).
- [revisar_hil.py](src/revisar_hil.py) empareja seis registros térmicos con las palabras del PLC. Verifica las escalas, los acuses y los mandos de cierre. Escribe [revision_hil.csv](resultados/revision_hil.csv).

Una comprobación rápida consiste en buscar el caso 5 en la tabla de MATLAB. El máximo de error del MPC se obtiene de la columna `ErrTbMax_C` y vale 0,02899848 °C. La [guía de datos](datos/README.md) identifica las series que permiten recalcularlo.

## 2. Repetir la simulación numérica

En MATLAB R2024a, con el directorio actual en la raíz, se pueden usar directamente las matrices de control incluidas.

```matlab
raizProyecto = pwd;
addpath(fullfile(raizProyecto,'src','04b_mpc_bomba'))
T = probar_mpc_hinf(1:5);
disp(T(:,{'Caso','Control','ErrTbMax_C','ErrTgMax_C','Energia_kWh','Cumple'}))
```

La función genera `src/04b_mpc_bomba/resultados_mpc_hinf.mat` y una gráfica del primer caso. El archivo MAT contiene las cuatro estrategias de cada lote. Para volver a exportar las trayectorias y la tabla comparativa, ejecutar `run(fullfile(raizProyecto,'src','informe','exportar_datos.m'))`. Esta operación sustituye los CSV de simulación. Los registros HIL solo se reexportan si están presentes las capturas MAT del ensayo original.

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
lote = hil_mpc('caso',1,'k_max',28800);
```

Para el ensayo de fallo, iniciar otro lote desde reposo con `corte = hil_mpc('caso',1,'corte_k',100)`. En la última fila se esperan la etapa 5, acuse 99 y ambos mandos en cero. Guardar cada resultado antes de repetir el mismo caso, pues el cliente reutiliza el nombre de archivo.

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

Los siete archivos `figuras/d_*.tex` son diagramas TikZ independientes. Sus PDF ya están incluidos. Para compilar la memoria con TeX Live, usar pdfLaTeX con soporte de español, Latin Modern, TikZ, `needspace`, `tocloft` y `titlesec`. Las tres pasadas actualizan el índice y las referencias cruzadas.

```sh
cd informe
pdflatex -halt-on-error Informe_MPC_M340_UNSA.tex
pdflatex -halt-on-error Informe_MPC_M340_UNSA.tex
pdflatex -halt-on-error Informe_MPC_M340_UNSA.tex
```

El archivo generado es `informe/Informe_MPC_M340_UNSA.pdf`. La versión compilada de esta entrega está en la [raíz del repositorio](Informe_MPC_M340_UNSA_46_paginas.pdf).
