(* ===================================================================== *)
(* FERMENTADOR - Modicon M340 - seccion ST de la tarea MAST              *)
(* Traduccion de las 38 redes de Fermentador_M340_Circuito_Ladder        *)
(* (Segmentos 00 a 37), en el mismo orden y con los mismos nombres.      *)
(* Calc pasa a Calcula: CALC es palabra reservada en Control Expert.    *)
(* Control PI con compensacion y supervisor. No es MPC.                  *)
(* Las bobinas Aux_Sxx del Ladder se sustituyen por IF ... END_IF.       *)
(* ===================================================================== *)

(* ---------- MAST / 1: arranque y prioridades ---------- *)

(* 00 Inicializacion en el primer ciclo de RUN *)
IF %S13 THEN
    Activo := FALSE;
    Dem := FALSE;
    OnAnt := FALSE;
    Fallo := FALSE;
    Etapa := 0;
    Val1000 := 0;
    Ack := -1;
END_IF;

(* 01 Arranque valido: flanco de Marcha, permisos sanos y K = 0 *)
FlancoMarcha(CLK := Marcha);
Inicio := FlancoMarcha.Q AND NOT %S13 AND NOT Activo AND NOT Paro AND SegOK AND PermFrio AND (K = 0);

(* 02 Inicializacion del lote *)
IF Inicio THEN
    Activo := TRUE;
    Fallo := FALSE;
    Etapa := 1;
    Ack := -1;
    Ult := -10;
    K0 := 0;
    Kv := 0;
    Dem := FALSE;
    OnAnt := FALSE;
    VioFlujo := FALSE;
    Integ := 0.0;
    Ref := 13.0;
    Val1000 := 0;
END_IF;

(* 03 Nueva muestra: K = Ack + 1 *)
Paso := Activo AND NOT Paro AND (K = Ack + 1);

(* 04 Vigilancia de comunicaciones: 5 s reales *)
Vigila(IN := Activo AND NOT Paso, PT := T#5s);
Vencio := Vigila.Q;

(* 05 Circulacion confirmada *)
Circula := FbBomba AND FlujoOK;

(* 06 Memoria de primera circulacion *)
IF Paso AND Circula THEN
    VioFlujo := TRUE;
END_IF;

(* 07 F1: perdida de permisos o de comunicacion *)
F1 := (Activo AND NOT SegOK) OR (Activo AND NOT PermFrio) OR (Activo AND Vencio);

(* 08 F2: perdida o falta de circulacion *)
F2 := (Activo AND VioFlujo AND NOT Circula) OR (Paso AND NOT Circula AND (K >= 2));

(* 09 F3: ventilador del condensador sin confirmar *)
F3 := (Activo AND OnAnt AND NOT FbVent) OR (Paso AND Dem AND NOT FbVent AND (K - Kv >= 2));

(* 10 Cualquier fallo detiene el lote *)
IF F1 OR F2 OR F3 THEN
    Fallo := TRUE;
    Etapa := 5;
    Activo := FALSE;
END_IF;

(* 11 Paro normal *)
IF Paro AND NOT Fallo THEN
    Etapa := 0;
    Activo := FALSE;
END_IF;

(* ---------- MAST / 2: grupo frigorifico y etapas ---------- *)

(* 12 Fin del lote a las 240 h simuladas *)
IF Paso AND Activo AND (K >= 28800) THEN
    Etapa := 4;
    Activo := FALSE;
END_IF;

(* 13 KM3 bomba de glicol *)
BombaGlicol := Activo;

(* 14 Pide frio: Tg >= -19 C y 5 min de reposo *)
IF Paso AND Activo AND Circula AND NOT Dem AND (Tg100 >= -1900) AND (K - Ult >= 10) THEN
    Dem := TRUE;
    Kv := K;
END_IF;

(* 15 Retira frio: Tg <= -21 C y 10 min de marcha *)
IF Paso AND Activo AND Dem AND OnAnt AND (Tg100 <= -2100) AND (K - Ult >= 20) THEN
    Dem := FALSE;
END_IF;

(* 16 KM2 ventilador del condensador *)
VentCond := Activo AND Circula AND PermFrio AND Dem;

(* 17 KM1 compresor *)
Comp := VentCond AND FbVent;

(* 18 Muestra de la ultima conmutacion del compresor *)
IF (Activo AND Comp AND NOT OnAnt) OR (Activo AND NOT Comp AND OnAnt) THEN
    Ult := K;
END_IF;

(* 19 Estado anterior del compresor *)
OnAnt := Comp;

(* 20 Fermentacion a rampa: 120 h y fin biologico *)
IF Paso AND Activo AND (Etapa = 1) AND (K >= 14400) AND FinS THEN
    K0 := K;
    Etapa := 2;
END_IF;

(* 21 Rampa a mantenimiento: 24 h *)
IF Paso AND Activo AND (Etapa = 2) AND (K - K0 >= 2880) THEN
    Etapa := 3;
END_IF;

(* ---------- MAST / 3: consigna y demanda termica ---------- *)

(* 22 Consigna base *)
IF Paso AND Activo THEN
    Pend := 0.0;
    Ref := 13.0;
END_IF;

(* 23 Rampa de 13 a -1.5 C en 24 h *)
IF Paso AND Activo AND (Etapa = 2) THEN
    Pend := -14.5 / 86400.0;
    Ref := 13.0 - 14.5 * INT_TO_REAL(K - K0) / 2880.0;
END_IF;

(* 24 Mantenimiento a -1.5 C *)
IF Paso AND Activo AND (Etapa = 3) THEN
    Ref := -1.5;
END_IF;

(* 25 Habilitacion del calculo *)
Calcula := Paso AND Activo AND Circula;

(* 26 Conversion de medidas *)
IF Calcula THEN
    Tb := INT_TO_REAL(Tb100) / 100.0;
    Tg := INT_TO_REAL(Tg100) / 100.0;
    Ta := INT_TO_REAL(Ta100) / 100.0;
    Qf := INT_TO_REAL(Qfer10) / 10.0;
END_IF;

(* 27 Sin calor de fermentacion fuera de la etapa 1 *)
IF Calcula AND (Etapa <> 1) THEN
    Qf := 0.0;
END_IF;

(* 28 Error, limite de la chaqueta, compensacion y demanda *)
IF Calcula THEN
    Err := Tb - Ref;
    TinMin := MAX(-3.0, Tb - 5.0);
    D := MAX(0.0, MIN(Tb - TinMin, Tb - Tg));
    Qmax := Cd * Ef * D;
    FF := Qf + 2.222222 * (Ta - Tb) - 400000.0 * Pend;
    Qraw := FF + 100.0 * Err + 0.01 * Integ;
END_IF;

(* 29 Anti-windup *)
Integrar := ((Qraw > 0.0) AND (Qraw < Qmax)) OR ((Qraw <= 0.0) AND (Err > 0.0)) OR ((Qraw >= Qmax) AND (Err < 0.0));

(* 30 Integral: 30 s simulados por muestra *)
IF Calcula AND Integrar THEN
    Integ := Integ + 30.0 * Err;
END_IF;

(* ---------- MAST / 4: mezcladora y publicacion ---------- *)

(* 31 Demanda limitada *)
IF Calcula THEN
    Q := LIMIT(0.0, FF + 100.0 * Err + 0.01 * Integ, Qmax);
    Alfa := 0.0;
END_IF;

(* 32 Fraccion de glicol frio *)
IF Calcula AND (Q > 0.0) AND (Tb > Tg) THEN
    G := Q / (Cd * (Tb - Tg));
    Alfa := LIMIT(0.0, G * Ef / (Ef - G * (1.0 - Ef)), 1.0);
END_IF;

(* 33 Orden de la valvula V1, 0 a 1000 *)
IF Calcula THEN
    Val1000 := REAL_TO_INT(1000.0 * Alfa);
END_IF;

(* 34 V1 cerrada sin lote o sin circulacion *)
IF NOT Activo OR NOT Circula THEN
    Val1000 := 0;
END_IF;

(* 35 Consigna para el HMI *)
IF Paso AND Activo THEN
    Ref100 := REAL_TO_INT(100.0 * Ref);
END_IF;

(* 36 Limpieza con el lote inactivo *)
IF NOT Activo THEN
    Dem := FALSE;
    Ref100 := 0;
END_IF;

(* 37 Acuse de la muestra *)
IF Paso THEN
    Ack := K;
END_IF;
