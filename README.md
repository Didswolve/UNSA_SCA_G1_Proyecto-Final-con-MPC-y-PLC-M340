# Control predictivo con Modicon M340 para una bomba de calor industrial

**Universidad Nacional de San Agustín de Arequipa · Ingeniería Electrónica · Sistemas de Control Avanzado · Grupo 1**

[Informe en PDF](Informe_MPC_M340_UNSA_46_paginas.pdf) · [Código LaTeX](informe/Informe_MPC_M340_UNSA.tex) · [Reproducción de los ensayos](REPRODUCCION.md) · [Guía de datos](datos/README.md)

El fermentador de 100 L debe pasar de 13 a −1,5 °C en 24 h, después de la fermentación. Durante el descenso pierde calor por la chaqueta mientras recibe calor del ambiente. El controlador decide cuánto frío extraer y a qué temperatura mantener los 70 L de glicol disponibles.

![Circuito térmico del fermentador, depósito de glicol y bomba de calor con las dos temperaturas que recibe el M340](figuras/d_plano.png)

## Dos tiempos de control

Cada 300 s el MPC calcula la extracción de calor y la consigna de glicol para un horizonte de dos horas. Cada 30 s el regulador H∞ ajusta la potencia del compresor. MATLAB integra la planta de ocho estados y transmite las dos temperaturas y el aviso de agotamiento del sustrato al PLC.

![Lazos de control, observador de cargas y retorno de las medidas de cerveza y glicol](figuras/d_lazo.png)

[Secuencia de la tarea MAST](figuras/d_flujo.pdf) · [Etapas e interbloqueos](figuras/d_etapas.pdf) · [Intercambio Modbus](figuras/intercambio.pdf) · [Geometría de los recipientes](figuras/geometria.pdf)

## Resultados

| Ensayo | Tiempo de proceso | Resultado | Evidencia |
|---|---:|---|---|
| MATLAB, cuatro estrategias | 5 escenarios de 240 h | MPC y PI con estados cumplieron los criterios en 5 de 5 escenarios. El PI con medidas cumplió en 4 y el PI a −19 °C en 0. | [20 comparaciones](resultados/comparacion_mpc_hinf.csv) |
| Simulador de Control Expert | 240 h | Error máximo de la cerveza de 0,0167 °C. El lote alcanzó la etapa 4. | [Registro del lote](resultados/resumen_240h.txt) |
| M340 físico y planta en MATLAB | 2 ensayos de las primeras 30 h | Error máximo de 0,0064 °C. El ciclo MAST más largo duró 10 ms. En ambos intentos se interrumpió el enlace USB antes de la rampa. | [Seis ensayos y sus tiempos](resultados/revision_hil.csv) |
| Corte simulado de caudal | Muestra 100 | El simulador y la CPU pasaron a la etapa 5. Potencia y mezcla quedaron en cero, con último acuse en 99. | [Palabras del M340](datos/plc_real_corte_caudal_palabras.csv) |

En el caso 5, el ambiente variable, la menor transferencia térmica y el ruido llevaron el error máximo del PI con medidas a **0,1686 °C**. El MPC alcanzó **0,0290 °C**, por debajo del límite de 0,15 °C. El PI con acceso a los estados biológicos tuvo menor error que el MPC en los casos 1, 3 y 4.

![Máximo absoluto del error de la cerveza en escala logarítmica para tres estrategias y cinco escenarios](figuras/g_casos.png)

Los **24,84 kWh** del MPC en el caso nominal corresponden al trabajo calculado para el compresor del modelo. El PI a −19 °C empleó 3,1 Wh menos y excedió el límite de error del glicol. El banco no midió el consumo eléctrico de una instalación industrial.

## Programas del proyecto

| Componente | Archivos de entrada |
|---|---|
| Planta y control robusto | [Balances y Simulink](src/02b_planta_bomba_calor/matlab/) · [Síntesis H∞](src/02c_control_robusto_hinf/matlab/) |
| Control predictivo | [Linealización en calor extraído](src/03b_identificacion_bomba/linealizar_planta_Qj.m) · [Diseño](src/04b_mpc_bomba/disenar_mpc_hinf.m) · [Comparación](src/04b_mpc_bomba/probar_mpc_hinf.m) |
| Modicon M340 | [Programa ST](src/06b_hil_bomba/MPC_Control.st) · [Matrices](src/06b_hil_bomba/MPC_Datos.st) · [Proyecto del simulador](src/06b_hil_bomba/) · [Cliente HIL](src/06b_hil_bomba/hil_mpc.m) |
| Factory I/O | [Escena, puente MATLAB y controlador PI con supervisor](src/07_factory_io/LEEME.md) |

La escena de Factory I/O corresponde al ensayo previo con PI. La prueba del MPC conecta MATLAB y Control Expert por Modbus TCP. Los proyectos STU requieren la contraseña de los autores. El [paquete de simulación](EcoStruxure_y_FactoryIO_MPC_M340.zip) reúne los proyectos, la escena y el puente de MATLAB sin los archivos de configuración del PLC físico.

Los tres archivos RAR conservan el primer avance y las entregas previas del informe y del código. Para reproducir los resultados finales se utilizan las carpetas de esta revisión y el PDF de 46 páginas.

**Autores**

Alexander Luis Condori Ramos · Romario Wiliam Mamani Mamani · Wild Dietmar Riveros Peralta

El informe documenta las fuentes de la [cinética de fermentación](https://doi.org/10.1016/S0378-4754%2898%2900147-5), el [ciclo de refrigeración](https://doi.org/10.1016/j.ifacol.2018.06.144) y el [control predictivo](https://doi.org/10.1007/978-0-85729-398-5). La [comparación Pilsen de 360 h](informe/imagenes/README.md) se usa como referencia externa y queda fuera de los cinco escenarios.
