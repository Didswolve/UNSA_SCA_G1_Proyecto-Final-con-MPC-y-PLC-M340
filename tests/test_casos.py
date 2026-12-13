"""Contrastes de los cinco lotes. Las modificaciones se limitan a copias de prueba."""
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from src.revisar_casos import BASE, CONTROLES, leer, validar_lazo, validar_tabla


class PruebasCasos(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.resumen = leer(BASE / "resultados/comparacion_mpc_hinf.csv")
        cls.mpc = validar_tabla(cls.resumen)[1, CONTROLES["MPC"]]
        filas = leer(BASE / "datos/matlab_caso_1.csv")
        cls.datos = {k: [float(r[k]) for r in filas] for k in filas[0]}

    def test_revision_completa_en_carpeta_independiente(self):
        with tempfile.TemporaryDirectory() as temp:
            raiz = Path(temp)
            (raiz / "datos").mkdir()
            (raiz / "resultados").mkdir()
            for archivo in (BASE / "datos").glob("matlab_caso_*.csv"):
                shutil.copyfile(archivo, raiz / "datos" / archivo.name)
            tabla = "resultados/comparacion_mpc_hinf.csv"
            shutil.copyfile(BASE / tabla, raiz / tabla)
            subprocess.run([sys.executable, str(BASE / "src/revisar_casos.py"),
                            "--raiz", temp], check=True, capture_output=True)
            salida = leer(raiz / "resultados/revision_casos.csv")
            self.assertEqual([r["caso"] for r in salida], list("12345"))
            self.assertEqual(int(salida[4]["PImed_muestras_fuera"]), 209)
            self.assertAlmostEqual(float(salida[0]["MPC_energia_integrada_kWh"]), 24.83822125)

    def test_tabla_rechaza_casos_duplicados_ajenos_e_indicadores_invalidos(self):
        for cambios in ({"Caso": "2"}, {"Caso": "6"}, {"Cumple": "2"}, {"COP": "nan"}):
            with self.subTest(cambios=cambios), self.assertRaises(ValueError):
                validar_tabla([dict(self.resumen[0], **cambios)] + self.resumen[1:])

    def test_un_grado_exacto_supera_el_criterio_estricto_de_glicol(self):
        tabla = [dict(r) for r in self.resumen]
        pi19 = validar_tabla(tabla)[4, CONTROLES["PI19"]]
        self.assertEqual(float(pi19["ErrTgMax_C"]), 1)
        pi19["Cumple"] = "1"
        with self.assertRaisesRegex(ValueError, "Cumple contradice"):
            validar_tabla(tabla)

    def test_rechaza_saltos_de_potencia_y_desviacion_final_sin_cambiar_el_pico(self):
        for clave, valor in [("P_MPC_W", 0), ("Tg_MPC_C", -19.2)]:
            with self.subTest(clave=clave), self.assertRaisesRegex(ValueError, "Cumple contradice"):
                datos = self.datos.copy()
                datos[clave] = datos[clave][:-1] + [valor]
                validar_lazo(datos, 1, "MPC", self.mpc)

    def test_rechaza_cop_o_potencia_incompatibles_con_la_serie(self):
        for clave in ("COP", "Pmax_W"):
            with self.subTest(clave=clave), self.assertRaisesRegex(ValueError, clave):
                validar_lazo(self.datos, 1, "MPC", dict(self.mpc, **{clave: "1.3"}))
