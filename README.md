# Control predictivo con Modicon M340 para una bomba de calor industrial

**Universidad Nacional de San Agustín de Arequipa · Ingeniería Electrónica · Sistemas de Control Avanzado · Grupo 1**

[Informe en PDF](Informe_MPC_M340_UNSA_46_paginas.pdf) · [Código LaTeX](informe/Informe_MPC_M340_UNSA.tex) · [Reproducción de los ensayos](REPRODUCCION.md) · [Guía de datos](datos/README.md)

El fermentador de 100 L debe pasar de 13 a −1,5 °C en 24 h, después de la fermentación. Durante el descenso pierde calor por la chaqueta mientras recibe calor del ambiente. El controlador decide cuánto frío extraer y a qué temperatura mantener los 70 L de glicol disponibles.

![Circuito térmico del fermentador, depósito de glicol y bomba de calor con las dos temperaturas que recibe el M340](figuras/d_plano.png)

## Dos tiempos de control

Cada 300 s el MPC calcula la extracción de calor y la consigna de glicol para un horizonte de dos horas. Cada 30 s el regulador H∞ ajusta la potencia del compresor. MATLAB integra la planta de ocho estados y transmite las dos temperaturas y el aviso de agotamiento del sustrato al PLC.

![Lazos de control, observador de cargas y retorno de las medidas de cerveza y glicol](figuras/d_lazo.png)

[Secuencia de la tarea MAST](figuras/d_flujo.pdf) · [Etapas e interbloqueos](figuras/d_etapas.pdf) · [Intercambio Modbus](figuras/d_transaccion.pdf) · [Geometría de los recipientes](figuras/geometria.pdf) · [Bastidor](figuras/d_bastidor.pdf) · [Conexiones](figuras/d_conexion.pdf)

## Resultados de los ensayos originales

| Ensayo | Tiempo de proceso | Resultado | Evidencia |
|---|---:|---|---|
| MATLAB, cuatro estrategias | 5 escenarios de 240 h | MPC y PI con estados cumplieron los criterios en 5 de 5 escenarios. El PI con medidas cumplió en 4 y el PI a −19 °C en 0. | [20 comparaciones](resultados/comparacion_mpc_hinf.csv) |
| Simulador de Control Expert | 240 h | Error máximo de la cerveza de 0,0167 °C. El lote alcanzó la etapa 4. | [Registro del lote](resultados/resumen_240h.txt) |
| M340 físico y planta en MATLAB | 2 ensayos de las primeras 30 h | Error máximo de 0,0064 °C. El ciclo MAST más largo duró 10 ms. En ambos intentos se interrumpió el enlace USB antes de la rampa. | [Seis ensayos y sus tiempos](resultados/revision_hil.csv) |
| Corte simulado de caudal | Muestra 100 | El simulador y la CPU pasaron a la etapa 5. Potencia y mezcla quedaron en cero, con último acuse en 99. | [Palabras del M340](datos/plc_real_corte_caudal_palabras.csv) |

En el caso 5 coincidieron menor transferencia térmica, variación del ambiente, ruido y carga adicional. El error máximo de la cerveza fue de **0,0290 °C con el MPC y 0,1686 °C con el PI con medidas**. El límite era de 0,15 °C. El PI que conoce los estados biológicos logró menor error que el MPC en los casos 1, 3 y 4. El PI a −19 °C parte con 1 °C de error en el glicol y ya incumple el criterio estricto de menos de 1 °C.

![Máximo absoluto del error de la cerveza en escala logarítmica para tres estrategias y cinco escenarios](figuras/g_casos.png)

## ¿Qué cambia al igualar la consigna?

El compresor del modelo realizó **24,84 kWh** de trabajo con el MPC en el lote nominal. La diferencia frente al PI con medidas pasó de 801,27 a 0,30 Wh al reproducir en el PI la consigna de glicol del MPC. Al igualar también la resolución de las señales y el orden de adición del ruido, el MPC requirió menos trabajo en dos escenarios y más en tres. El error máximo de cerveza fue menor con el MPC en los cinco.

![Consigna común y diferencia de trabajo del compresor entre MPC y PI en cada escenario](figuras/consigna_comun.png)

La sintonía también influye. En una prueba posterior, al aumentar ambas ganancias del PI con medidas un 20 % y conservar su consigna original, el error máximo del caso 5 bajó a **0,1429 °C**. Ese PI cumplió los cinco casos usados para elegir el ajuste. La prueba se realizó en Python con la planta simulada.

[Método y resultados](resultados/contraste_pi.md) · [Datos de las variantes del PI](resultados/contraste_pi.csv) · [Programa de cálculo](src/contraste_pi.py)

El [registro de corte de caudal](datos/plc_real_corte_caudal.csv) confirma la parada en la CPU física. Su última transacción duró 46,1266 ms, menos que la pausa de 55 ms del cliente publicado. La versión utilizada en el ensayo se desconoce. El tiempo de reacción al fallo queda por medir.

## Programas del proyecto

| Componente | Archivos de entrada |
|---|---|
| Planta y control robusto | [Balances y Simulink](src/02b_planta_bomba_calor/matlab/) · [Síntesis H∞](src/02c_control_robusto_hinf/matlab/) |
| Control predictivo | [Linealización en calor extraído](src/03b_identificacion_bomba/linealizar_planta_Qj.m) · [Diseño](src/04b_mpc_bomba/disenar_mpc_hinf.m) · [Comparación](src/04b_mpc_bomba/probar_mpc_hinf.m) |
| Modicon M340 | [Programa ST](src/06b_hil_bomba/MPC_Control.st) · [Matrices](src/06b_hil_bomba/MPC_Datos.st) · [Proyecto del simulador](src/06b_hil_bomba/) · [Cliente HIL](src/06b_hil_bomba/hil_mpc.m) |
| Factory I/O | [Escena, puente MATLAB y controlador PI con supervisor](src/07_factory_io/LEEME.md) |

La escena de Factory I/O corresponde al ensayo previo con PI. La prueba del MPC conecta MATLAB y Control Expert por Modbus TCP. Los proyectos STU requieren la contraseña de los autores. El [paquete de simulación](EcoStruxure_y_FactoryIO_MPC_M340.zip) reúne los proyectos, la escena y el puente de MATLAB sin los archivos de configuración del PLC físico.

Para comprobar los registros y los verificadores con Python 3.12, desde la raíz del proyecto se ejecuta lo siguiente.

```sh
python src/revisar_casos.py
python src/revisar_hil.py
python -m unittest discover -s tests -v
```

El verificador HIL advierte de la diferencia de tiempos en el corte de caudal. La [guía de reproducción](REPRODUCCION.md) explica cómo registrar y distinguir los nuevos ensayos.

**Autores**

Alexander Luis Condori Ramos · Romario Wiliam Mamani Mamani · Wild Dietmar Riveros Peralta

El informe documenta las fuentes de la [cinética de fermentación](https://doi.org/10.1016/S0378-4754%2898%2900147-5), el [ciclo de refrigeración](https://doi.org/10.1016/j.ifacol.2018.06.144) y el [control predictivo](https://doi.org/10.1007/978-0-85729-398-5). La [guía de figuras](informe/imagenes/README.md) identifica las capturas, los planos y sus fuentes.
