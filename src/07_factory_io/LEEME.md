# Ensayo del fermentador en Factory I/O

La escena representa los dos tanques, las órdenes de marcha y paro, los niveles y los indicadores. MATLAB resuelve el modelo térmico de siete estados. Control Expert ejecuta el PI y el supervisor de refrigeración, escritos en Texto Estructurado a partir de las 38 redes del programa original. El ensayo del MPC está documentado en la [guía de reproducción](../../REPRODUCCION.md).

![Escena del fermentador y depósito de glicol](../../informe/imagenes/F03.png)

## Inicio en el simulador local

1. Copiar [Fermentador_M340.factoryio](Fermentador_M340.factoryio) en `Documentos/Factory IO/My Scenes` y abrir la escena en Factory I/O 2.5.
2. Iniciar **una sola** de las dos opciones de la tabla. Ambas escuchan en el puerto 502 de la misma computadora.
3. En Factory I/O, pulsar F4, seleccionar **CONNECT**, cerrar el panel con Esc y activar la escena con F5.
4. En MATLAB R2024a, abrir esta carpeta y ejecutar `puente_factoryio`. Esperar a que el llenado llegue al 70 % y pulsar **Marcha**.

| Opción | Puesta en marcha |
|---|---|
| Control Expert Classic 16.2 | Abrir [Fermentador_M340.STU](control_expert/Fermentador_M340.STU) con la contraseña del grupo. Seleccionar **Simulation Mode** y comprobar el destino local. Conectar, comprobar que el simulador contiene el programa PI y pasar a RUN. Si se solicita la aplicación, elegir [Fermentador_M340_sim.STA](control_expert/Fermentador_M340_sim.STA). |
| Emulador local | Desde PowerShell en esta carpeta, ejecutar `powershell -File .\PLC_virtual_M340.ps1`. Cerrar el emulador con Ctrl+C al terminar. |

Para inspeccionar la lógica se incluyen el [texto ST](control_expert/Fermentador_M340.st), la [sección con variables](control_expert/Fermentador_M340.XST) y la [tabla de símbolos](control_expert/Fermentador_M340.XSY).

## Señales de la escena PI

| Dirección | Señal | Origen |
|---|---|---|
| %M97–%M99 | Corte de caudal, emergencia sana y reinicio | Escena |
| %M100, %M101 | Marcha y paro | Escena |
| %M102–%M107 | FinS, FlujoOK, PermFrio, FbVent, FbBomba y SegOK | MATLAB |
| %M110–%M114 | Compresor, lote activo, ventilador, bomba y fallo | PLC |
| %MW300–%MW304 | Tb × 100, Tg × 100, Ta × 100, Qfer × 10 e índice K | MATLAB |
| %MW310–%MW313 | Mezcla de 0 a 1000, referencia × 100, etapa y acuse | PLC |
| %MW320, %MW321 | Órdenes de llenado | MATLAB |
| %MW330, %MW331 | Niveles entre 0 y 1000 | Escena |

En el panel, 1300 representa 13,00 °C. Las [asignaciones de la escena](../../informe/imagenes/F04.png) y el [tablero en marcha](../../informe/imagenes/F07.png) permiten verificar la escala antes de comparar temperaturas.
