(* ===================================================================== *)
(* MPC + H INFINITO - Modicon M340 - seccion ST de la tarea MAST         *)
(* Traduccion de 04b_mpc_bomba/control_mpc_hinf.m                        *)
(* MPC cada 10 muestras (300 s): frio a la cerveza Qj y consigna RgObj.  *)
(* H infinito cada muestra (30 s): potencia del compresor Pot.           *)
(* Las matrices las carga la seccion MPC_Datos (generada por MATLAB).    *)
(* El calculo del MPC se reparte en 8 ciclos para no alargar la tarea.   *)
(* ===================================================================== *)

(* ---------- 1: arranque, paro y protecciones ---------- *)

IF %S13 THEN
    Activo := FALSE;
    Fallo := FALSE;
    Ocupado := FALSE;
    Etapa := 0;
    Ack := -1;
END_IF;

FlancoMarcha(CLK := Marcha);
Inicio := FlancoMarcha.Q AND NOT %S13 AND DatosOK AND NOT Activo AND NOT Paro AND SegOK AND PermFrio AND (K = 0);

IF Inicio THEN
    Activo := TRUE;
    Fallo := FALSE;
    Ocupado := FALSE;
    VioCampo := FALSE;
    Etapa := 1;
    Ack := -1;
    K0 := 0;
END_IF;

(* Bomba y ventilador confirmados *)
Circula := FbBomba AND FlujoOK;
CampoOK := Circula AND FbVent;
IF Activo AND CampoOK THEN
    VioCampo := TRUE;
END_IF;

(* Vigilancias en segundos reales: comunicacion 5 s, arranque de campo 3 s *)
Nueva := Activo AND NOT Paro AND CampoOK AND NOT Ocupado AND (K = Ack + 1);
Vigila(IN := Activo AND NOT Nueva AND NOT Ocupado, PT := T#5s);
Espera(IN := Activo AND NOT CampoOK, PT := T#3s);

F1 := (Activo AND NOT SegOK) OR (Activo AND NOT PermFrio) OR (Activo AND Vigila.Q);
F2 := Activo AND NOT Circula AND (VioCampo OR Espera.Q);
F3 := Activo AND NOT FbVent AND (VioCampo OR Espera.Q);
IF F1 OR F2 OR F3 THEN
    Fallo := TRUE;
    Etapa := 5;
    Activo := FALSE;
END_IF;

IF Paro AND NOT Fallo THEN
    Etapa := 0;
    Activo := FALSE;
END_IF;

Nueva := Nueva AND Activo;

(* ---------- 2: nueva muestra ---------- *)

IF Nueva THEN
    Ocupado := TRUE;
    Barrido := 80;
    Tb := INT_TO_REAL(Tb1000) / 1000.0;
    Tg := INT_TO_REAL(Tg1000) / 1000.0;

    (* Memorias al empezar el lote *)
    IF K = 0 THEN
        FOR i := 0 TO 4 DO
            xo[i] := 0.0;
        END_FOR;
        FOR i := 0 TO 3 DO
            xk[i] := 0.0;
        END_FOR;
        FOR i := 0 TO 9 DO
            z[i] := 0.0;
        END_FOR;
        TbAnt := Tb1000;
        TgAnt := Tg1000;
        Pot := cPh0;
        QjObj := cQj0;
        RgObj := -20.0;
        Rg := -20.0;
    END_IF;

    (* Etapas: fermentacion, rampa de 24 h, mantenimiento *)
    IF (Etapa = 1) AND (K >= 14400) AND FinS THEN
        K0 := K;
        Etapa := 2;
    END_IF;
    IF (Etapa = 2) AND (K - K0 >= 2880) THEN
        Etapa := 3;
    END_IF;
    (* Muestra en que empieza la rampa; se conoce de antemano si ya no hay azucar *)
    KRampa := 32000;
    IF FinS THEN
        KRampa := 14400;
    END_IF;
    IF Etapa >= 2 THEN
        KRampa := K0;
    END_IF;
    Ref := 13.0 - LIMIT(0.0, 14.5 * INT_TO_REAL(K - KRampa) / 2880.0, 14.5);

    (* Observador: correccion con las temperaturas medidas.                  *)
    (* xo[0] y xo[1] guardan estimada - medida: un REAL no distingue cambios *)
    (* menores de 1E-6 C si se guarda la temperatura completa.               *)
    e1 := INT_TO_REAL(Tb1000 - TbAnt) / 1000.0 - xo[0];
    e2 := INT_TO_REAL(Tg1000 - TgAnt) / 1000.0 - xo[1];
    TbAnt := Tb1000;
    TgAnt := Tg1000;
    xo[0] := -e1;
    xo[1] := -e2;
    FOR i := 0 TO 4 DO
        xo[i] := xo[i] + oL[i,0] * e1 + oL[i,1] * e2;
    END_FOR;
    xd[0] := Tb - cTb0 + xo[0];
    xd[1] := Tg - cTg0 + xo[1];
    FOR i := 2 TO 4 DO
        xd[i] := xo[i];
    END_FOR;

    (* Mayor frio admisible: entrada a la chaqueta no inferior a -3 C ni a Tb - 5 *)
    Qmax := MAX(0.0, cCd * cEf * MIN(Tb - MAX(-3.0, Tb - 5.0), Tb - Tg));

    (* ---------- 3: MPC, preparacion del problema ---------- *)
    IF (K MOD 10) = 0 THEN
        Barrido := 0;
        FOR i := 0 TO 2 DO
            xp[i] := xd[i];
        END_FOR;
        FOR i := 0 TO 3 DO
            xp[i + 3] := xk[i];
        END_FOR;
        xp[7] := xo[3];
        xp[8] := xo[4];
        xp[9] := 1.0;
        (* rf = referencia futura - cerveza estimada: evita restar numeros grandes *)
        FOR j := 0 TO 23 DO
            rf[j] := 13.0 - LIMIT(0.0, 14.5 * INT_TO_REAL(K - KRampa + 10 * j + 10) / 2880.0, 14.5) - Tb - xo[0];
        END_FOR;
        FOR i := 0 TO 9 DO
            suma := mFe[i];
            FOR j := 0 TO 9 DO
                suma := suma + mHx[i,j] * xp[j];
            END_FOR;
            FOR j := 0 TO 23 DO
                suma := suma - mHr[i,j] * rf[j];
            END_FOR;
            mf[i] := suma;
        END_FOR;
        mf[0] := mf[0] - cHuQ * (QjObj - cQj0);
        mf[5] := mf[5] - cHuR * (RgObj - cTg0);
        FOR i := 0 TO 4 DO
            li[i] := -cQj0;
            ls[i] := Qmax - cQj0;
            li[i + 5] := -21.0 - cTg0;
            ls[i + 5] := -19.0 - cTg0;
        END_FOR;
        li[5] := MAX(li[5], RgObj - cTg0 - cDRg);
        ls[5] := MIN(ls[5], RgObj - cTg0 + cDRg);
        FOR i := 0 TO 9 DO
            z[i] := LIMIT(li[i], z[i], ls[i]);
        END_FOR;
    END_IF;
END_IF;

(* ---------- 4: MPC, 10 barridos por ciclo hasta completar 80 ---------- *)

IF Ocupado AND Activo AND (Barrido < 80) THEN
    FOR b := 1 TO 10 DO
        FOR i := 0 TO 9 DO
            suma := mf[i];
            FOR j := 0 TO 9 DO
                suma := suma + mH[i,j] * z[j];
            END_FOR;
            z[i] := LIMIT(li[i], z[i] - suma * mDi[i], ls[i]);
        END_FOR;
    END_FOR;
    Barrido := Barrido + 10;
    IF Barrido >= 80 THEN
        QjObj := z[0] + cQj0;
        RgObj := z[5] + cTg0;
    END_IF;
END_IF;

(* ---------- 5: H infinito, valvula y publicacion ---------- *)

IF Ocupado AND Activo AND (Barrido >= 80) THEN
    Qj := LIMIT(0.0, QjObj, Qmax);

    (* H infinito original, con la consigna en rampa *)
    Rg := Rg + LIMIT(-cDRg / 10.0, RgObj - Rg, cDRg / 10.0);
    e1 := Rg - Tg;
    suma := hDk * e1;
    FOR i := 0 TO 3 DO
        suma := suma + hCk[i] * xk[i];
    END_FOR;
    Praw := cPh0 + cPs * suma;
    PotN := LIMIT(0.0, Praw, cPmax);
    PotN := LIMIT(Pot - cDP, PotN, Pot + cDP);
    FOR i := 0 TO 3 DO
        suma := hBk[i] * e1 + hAw[i] * (PotN - Praw);
        FOR j := 0 TO 3 DO
            suma := suma + hAk[i,j] * xk[j];
        END_FOR;
        xn[i] := suma;
    END_FOR;
    FOR i := 0 TO 3 DO
        xk[i] := xn[i];
    END_FOR;
    Pot := PotN;

    (* Fraccion de glicol frio que da Qj *)
    Alfa := 0.0;
    IF (Qj > 0.0) AND (Tb > Tg) THEN
        Gm := Qj / (cCd * (Tb - Tg));
        Alfa := LIMIT(0.0, Gm * cEf / (cEf - Gm * (1.0 - cEf)), 0.3);
    END_IF;

    (* Observador: prediccion para la muestra siguiente. oA = A - identidad, por precision *)
    e1 := Qj - cQj0;
    e2 := Pot - cPm0;
    FOR i := 0 TO 4 DO
        suma := oB[i,0] * e1 + oB[i,1] * e2;
        FOR j := 0 TO 4 DO
            suma := suma + oA[i,j] * xd[j];
        END_FOR;
        xt[i] := suma;
    END_FOR;
    FOR i := 0 TO 4 DO
        xo[i] := xo[i] + xt[i];
    END_FOR;

    Val100k := REAL_TO_INT(100000.0 * Alfa);
    Pot10 := REAL_TO_INT(10.0 * Pot);
    Rg1000 := REAL_TO_INT(1000.0 * Rg);
    Ref1000 := REAL_TO_INT(1000.0 * Ref);
    Qd10 := REAL_TO_INT(LIMIT(-30000.0, 10.0 * xo[3], 30000.0));
    IF K >= 28800 THEN
        Etapa := 4;
        Activo := FALSE;
    END_IF;
    Ack := K;
    Ocupado := FALSE;
END_IF;

(* ---------- 6: salidas y estado seguro ---------- *)

IF NOT Activo THEN
    Ocupado := FALSE;
    Val100k := 0;
    Pot10 := 0;
END_IF;
BombaGlicol := Activo;
VentCond := Activo AND Circula AND PermFrio;
Comp := VentCond AND FbVent AND (Pot10 > 0);
TMax := %SW31;
