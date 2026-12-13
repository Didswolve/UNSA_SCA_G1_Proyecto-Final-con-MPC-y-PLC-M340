"""Pruebas sobre copias en memoria de los CSV del banco y del simulador."""
import unittest
from pathlib import Path

from src.revisar_hil import leer, verificar


DATOS = Path(__file__).resolve().parents[1] / "datos"
LOTE = "plc_simulado_240h"
CORTE = "plc_real_corte_caudal"


def series(nombre):
    return leer(DATOS / (nombre + ".csv")), leer(DATOS / (nombre + "_palabras.csv"))


class PruebasHIL(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.base = leer(DATOS / "matlab_caso_1.csv")
        cls.lote, cls.palabras = series(LOTE)

    def test_duraciones_del_lote_y_tramos_parciales(self):
        self.assertEqual(verificar(LOTE, self.lote, self.palabras, self.base), 28800)
        for nombre, pasos in [("plc_real_3h", 400), ("plc_real_intento_1", 3600),
                              ("plc_real_intento_2", 3600), ("plc_simulado_corte_caudal_1", 100)]:
            with self.subTest(nombre=nombre):
                x, w = series(nombre)
                self.assertEqual(verificar(nombre, x, w, self.base), pasos)

    def test_corte_fisico_conserva_la_latencia_y_advierte_sobre_la_version(self):
        x, w = series(CORTE)
        with self.assertWarnsRegex(UserWarning, r"K=100.*46\.1266 ms.*55 ms.*versión"):
            self.assertEqual(verificar(CORTE, x, w, self.base), 100)
        self.assertEqual(x[-1]["respuesta_ms"], 46.1266)

    def test_rechaza_lote_sin_palabra_de_cierre(self):
        with self.assertRaisesRegex(ValueError, "28801 filas de palabras"):
            verificar(LOTE, self.lote, self.palabras[:-1], self.base)

    def test_rechaza_series_truncadas_aunque_sigan_alineadas(self):
        for nombre in (CORTE, "plc_simulado_corte_caudal_1", "plc_real_3h", "plc_real_intento_1"):
            with self.subTest(nombre=nombre):
                x, w = series(nombre)
                with self.assertRaisesRegex(ValueError, "filas térmicas"):
                    verificar(nombre, x[:-1], w[:-1], self.base)

    def test_exige_las_transiciones_en_las_muestras_de_la_receta(self):
        for k, incorrecta in [(0, 2), (14399, 2), (14400, 1), (17280, 2), (28800, 3)]:
            with self.subTest(k=k):
                x, w = self.lote.copy(), self.palabras.copy()
                w[k] = dict(w[k], Etapa=incorrecta)
                if k < len(x):
                    x[k] = dict(x[k], etapa=incorrecta)
                with self.assertRaisesRegex(ValueError, f"K={k}.*etapa"):
                    verificar(LOTE, x, w, self.base)

    def test_exige_fallo_acuse_retenido_y_ambos_mandos_nulos(self):
        for campo, valor, motivo in [("Etapa", 1, "etapa 5"), ("Ack", 100, "acuse 99"),
                                      ("Pot10", 1, "mandos"), ("Val100k", 1, "mandos")]:
            with self.subTest(campo=campo):
                x, w = series(CORTE)
                w[-1][campo] = valor
                with self.assertRaisesRegex(ValueError, f"K=100.*{motivo}"):
                    verificar(CORTE, x, w, self.base)

    def test_exige_mandos_activos_antes_del_corte(self):
        x, w = series(CORTE)
        x[99]["alpha"] = w[99]["Val100k"] = 0
        with self.assertRaisesRegex(ValueError, "antes del corte"):
            verificar(CORTE, x, w, self.base)

    def test_estado_inicial_tiempo_y_escala(self):
        for k, campo, valor, motivo in [(0, "Tg_C", -19, "estado inicial"),
                                        (1, "t_h", 0, "desalineado"),
                                        (8, "respuesta_ms", 0, "tiempo de respuesta"),
                                        (12, "alpha", 0.1, "Val100k"),
                                        (50, "P_W", 0, "Pot10")]:
            with self.subTest(campo=campo):
                x, w = series(CORTE)
                x[k][campo] = valor
                with self.assertRaisesRegex(ValueError, motivo):
                    verificar(CORTE, x, w, self.base)

    def test_rechaza_mando_fuera_de_rango_aunque_ambos_csv_coincidan(self):
        x, w = series(CORTE)
        x[1]["P_W"], w[1]["Pot10"] = 506, 5060
        with self.assertRaisesRegex(ValueError, "fuera de rango"):
            verificar(CORTE, x, w, self.base)


if __name__ == "__main__":
    unittest.main()
