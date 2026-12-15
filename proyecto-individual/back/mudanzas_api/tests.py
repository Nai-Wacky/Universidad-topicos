import json
from types import SimpleNamespace
from unittest.mock import patch

from django.test import TestCase
from django.test import override_settings
from django.urls import reverse

from . import recommender
from .models import Servicio, SolicitudMudanza
from .pricing import calcular_cotizacion
from .recommender import FEATURES, LIMITES, ModeloNoDisponibleError, es_posible, validar_entrada


ENTRADA_VALIDADA = {
    "volumen_m3": 3.2,
    "peso_total_kg": 420.0,
    "num_objetos_pesados": 0,
    "distancia_km": 6.5,
    "piso_origen": 0,
    "piso_destino": 1,
    "elevador_origen": 0,
    "elevador_destino": 0,
    "distancia_acarreo_m": 15,
    "fragil_alto": 0,
    "requiere_embalaje": 0,
    "hora_inicio": 10,
    "tipo_inmueble": "estudio",
    "acceso_calle": "angosta",
    "zona": "local",
    "trafico": "medio",
}


class ModeloRecomendadorPrueba:
    feature_names_in_ = FEATURES
    classes_ = ("camion_3_5t_3p", "camion_5t_4p", "torton_6p", "van_2p")

    def predict_proba(self, datos):
        if tuple(datos.columns) != FEATURES:
            raise AssertionError("El recomendador recibio columnas fuera de orden.")
        return [[0.445, 0.206, 0.2, 0.149]]


class CorsTests(TestCase):
    def test_permite_puertos_dinamicos_de_flutter_en_localhost(self):
        response = self.client.get(
            reverse("mudanzas_api:lista-solicitudes"),
            HTTP_ORIGIN="http://localhost:56683",
        )

        self.assertEqual(
            response["access-control-allow-origin"],
            "http://localhost:56683",
        )

    def test_no_permite_dominio_que_solo_empieza_con_localhost(self):
        response = self.client.get(
            reverse("mudanzas_api:lista-solicitudes"),
            HTTP_ORIGIN="http://localhost.example.com:56683",
        )

        self.assertNotIn("access-control-allow-origin", response)


class CatalogoApiTests(TestCase):
    def test_lista_servicios_devuelve_las_clases_del_modelo(self):
        response = self.client.get(reverse("mudanzas_api:lista-servicios"))

        self.assertEqual(response.status_code, 200)
        claves = {servicio["clave"] for servicio in response.json()["servicios"]}
        self.assertEqual(
            claves,
            {"van_2p", "camion_3_5t_3p", "camion_5t_4p", "torton_6p"},
        )
        self.assertEqual(len(response.json()["servicios"]), 4)
        van = next(servicio for servicio in response.json()["servicios"] if servicio["clave"] == "van_2p")
        camion = next(
            servicio
            for servicio in response.json()["servicios"]
            if servicio["clave"] == "camion_3_5t_3p"
        )
        self.assertEqual(van["capacidad_volumen_m3"], 11)
        self.assertEqual(van["capacidad_peso_kg"], 1500)
        self.assertEqual(camion["capacidad_volumen_m3"], 20)

    def test_servicio_inexistente_devuelve_404(self):
        response = self.client.get(
            reverse("mudanzas_api:detalle-servicio", kwargs={"clave": "desconocido"})
        )

        self.assertEqual(response.status_code, 404)


class RecomendadorApiTests(TestCase):
    def setUp(self):
        self.modelo_patcher = patch(
            "mudanzas_api.recommender._cargar_modelo",
            return_value=ModeloRecomendadorPrueba(),
        )
        self.modelo_patcher.start()
        self.addCleanup(self.modelo_patcher.stop)

    def test_post_recomienda_registra_y_permite_consultar_por_folio(self):
        response = self.client.post(
            reverse("mudanzas_api:recomendar-mudanza"),
            data=json.dumps(ENTRADA_VALIDADA),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 201)
        body = response.json()
        self.assertRegex(body["folio"], r"^MUD-[0-9]{6}$")
        self.assertIn("confianza", body["recomendacion"])
        self.assertIn("corregido", body["recomendacion"])
        self.assertIn("ranking", body["recomendacion"])
        self.assertEqual(body["entrada"], ENTRADA_VALIDADA)
        self.assertEqual(body["cotizacion"]["total_mxn"], 2102.0)
        self.assertEqual(SolicitudMudanza.objects.count(), 1)

        listado = self.client.get(reverse("mudanzas_api:lista-solicitudes"))
        self.assertEqual(listado.status_code, 200)
        self.assertEqual(len(listado.json()["mudanzas"]), 1)
        self.assertEqual(listado.json()["mudanzas"][0]["folio"], body["folio"])
        self.assertEqual(listado.json()["mudanzas"][0]["cotizacion"], body["cotizacion"])

        consulta = self.client.get(
            reverse(
                "mudanzas_api:detalle-solicitud",
                kwargs={"folio": body["folio"].lower()},
            )
        )
        self.assertEqual(consulta.status_code, 200)
        self.assertEqual(consulta.json()["folio"], body["folio"])
        self.assertEqual(consulta.json()["cotizacion"], body["cotizacion"])

    def test_lista_solicitudes_vacia_devuelve_lista_vacia(self):
        response = self.client.get(reverse("mudanzas_api:lista-solicitudes"))

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"mudanzas": []})

    def test_campos_del_esquema_anterior_se_rechazan(self):
        entrada = {
            **ENTRADA_VALIDADA,
            "clima": "despejado",
            "urgencia": "programada",
        }
        response = self.client.post(
            reverse("mudanzas_api:recomendar-mudanza"),
            data=json.dumps(entrada),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 400)
        self.assertEqual(
            response.json()["detalles"]["desconocidas"],
            ["clima", "urgencia"],
        )
        self.assertEqual(SolicitudMudanza.objects.count(), 0)

    def test_zona_acepta_solo_local_y_foranea(self):
        for zona in ("local", "foranea"):
            with self.subTest(zona=zona):
                valores = validar_entrada({**ENTRADA_VALIDADA, "zona": zona})
                self.assertEqual(valores["zona"], zona)

        with self.assertRaises(ValueError) as error:
            validar_entrada({**ENTRADA_VALIDADA, "zona": "centro"})
        self.assertIn("zona", error.exception.args[0])

    def test_se_conserva_fallback_actual_si_todos_los_servicios_son_imposibles(self):
        entrada = {
            **ENTRADA_VALIDADA,
            "volumen_m3": 1000,
            "peso_total_kg": 100000,
            "distancia_km": 1000,
        }
        response = self.client.post(
            reverse("mudanzas_api:recomendar-mudanza"),
            data=json.dumps(entrada),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.json()["recomendacion"]["servicio"], "camion_3_5t_3p")
        self.assertEqual(response.json()["recomendacion"]["confianza"], 0.0)
        self.assertTrue(response.json()["recomendacion"]["corregido"])

    def test_registra_ubicaciones_y_paquetes_junto_a_las_caracteristicas(self):
        entrada = {
            **ENTRADA_VALIDADA,
            "origen": {"lat": 19.4, "lng": -99.1},
            "destino": {"lat": 19.5, "lng": -99.2},
            "paquetes": [{
                "nombre": "Paquete 1",
                "peso_kg": 25.0,
                "largo_cm": 100.0,
                "alto_cm": 80.0,
                "ancho_cm": 50.0,
                "volumen_m3": 0.4,
            }],
        }
        response = self.client.post(
            reverse("mudanzas_api:recomendar-mudanza"),
            data=json.dumps(entrada),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 201)
        self.assertEqual(response.json()["entrada"]["origen"], entrada["origen"])
        self.assertEqual(response.json()["entrada"]["destino"], entrada["destino"])
        self.assertEqual(response.json()["entrada"]["paquetes"], entrada["paquetes"])


class ReglasRecomendadorTests(TestCase):
    def test_limites_maximos_del_modelo_se_aceptan_y_al_rebasarse_no(self):
        mudanza = {
            **ENTRADA_VALIDADA,
            "volumen_m3": 11,
            "peso_total_kg": 1500,
            "distancia_km": 150,
            "acceso_calle": "amplia",
        }
        self.assertTrue(es_posible("van_2p", mudanza))

        for campo, valor in (
            ("volumen_m3", 11.01),
            ("peso_total_kg", 1500.01),
            ("distancia_km", 150.01),
        ):
            with self.subTest(campo=campo):
                self.assertFalse(es_posible("van_2p", {**mudanza, campo: valor}))

        self.assertEqual(
            set(LIMITES),
            {"van_2p", "camion_3_5t_3p", "camion_5t_4p", "torton_6p"},
        )

    def test_restricciones_de_acceso_objetos_pesados_y_escaleras(self):
        mudanza = {**ENTRADA_VALIDADA, "acceso_calle": "angosta"}
        self.assertFalse(es_posible("camion_5t_4p", mudanza))
        self.assertFalse(es_posible("torton_6p", mudanza))

        mudanza = {**ENTRADA_VALIDADA, "acceso_calle": "privada_restringida"}
        self.assertFalse(es_posible("torton_6p", mudanza))
        self.assertTrue(es_posible("camion_5t_4p", mudanza))

        mudanza = {**ENTRADA_VALIDADA, "num_objetos_pesados": 3}
        self.assertFalse(es_posible("van_2p", mudanza))
        self.assertTrue(es_posible("camion_3_5t_3p", mudanza))

        mudanza = {
            **ENTRADA_VALIDADA,
            "volumen_m3": 12.01,
            "piso_origen": 2,
            "piso_destino": 1,
        }
        self.assertFalse(es_posible("van_2p", mudanza))
        self.assertTrue(es_posible("camion_3_5t_3p", mudanza))

    def test_modelo_con_clases_o_features_antiguos_se_rechaza(self):
        modelos_antiguos = [
            SimpleNamespace(
                feature_names_in_=(*FEATURES, "clima", "urgencia"),
                classes_=("van_2p", "camion_3_5t_3p", "camion_5t_4p", "torton_6p"),
            ),
            SimpleNamespace(
                feature_names_in_=FEATURES,
                classes_=(
                    "pickup_2p",
                    "van_2p",
                    "camion_3_5t_3p",
                    "camion_5t_4p",
                    "torton_6p",
                ),
            ),
        ]
        for modelo in modelos_antiguos:
            with self.subTest(columnas=modelo.feature_names_in_, clases=modelo.classes_):
                with (
                    patch.object(recommender, "_modelo", None),
                    patch("mudanzas_api.recommender.joblib.load", return_value=modelo),
                    self.assertRaises(ModeloNoDisponibleError),
                ):
                    recommender._cargar_modelo()


class RutaApiTests(TestCase):
    def test_api_permite_origen_local_de_flutter_web(self):
        response = self.client.options(
            reverse("mudanzas_api:lista-solicitudes"),
            HTTP_ORIGIN="http://localhost:5000",
            HTTP_ACCESS_CONTROL_REQUEST_METHOD="GET",
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(
            response["access-control-allow-origin"],
            "http://localhost:5000",
        )

    @override_settings(OPENROUTESERVICE_API_KEY="test-api-key")
    @patch("mudanzas_api.routing.urlopen")
    def test_calcula_y_devuelve_solo_distancia_sin_geometria(self, mock_urlopen):
        mock_urlopen.return_value.__enter__.return_value.read.return_value = json.dumps({
            "routes": [{"summary": {"distance": 12345.6}}],
        }).encode("utf-8")

        response = self.client.post(
            reverse("mudanzas_api:calcular-distancia"),
            data=json.dumps({
                "origen": {"lat": 19.4, "lng": -99.1},
                "destino": {"lat": 19.5, "lng": -99.2},
            }),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"distancia_km": 12.346})
        request = mock_urlopen.call_args.args[0]
        self.assertEqual(request.get_header("Authorization"), "test-api-key")
        self.assertEqual(
            request.full_url,
            "https://api.heigit.org/openrouteservice/v2/directions/driving-car/json",
        )
        self.assertEqual(json.loads(request.data)["coordinates"], [[-99.1, 19.4], [-99.2, 19.5]])
        self.assertFalse(json.loads(request.data)["geometry"])

    def test_coordenadas_fuera_de_rango_devuelven_error(self):
        response = self.client.post(
            reverse("mudanzas_api:calcular-distancia"),
            data=json.dumps({
                "origen": {"lat": 91, "lng": 0},
                "destino": {"lat": 19.5, "lng": -99.2},
            }),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 400)

    @override_settings(OPENROUTESERVICE_API_KEY="")
    def test_ruta_sin_clave_configurada_devuelve_servicio_no_disponible(self):
        response = self.client.post(
            reverse("mudanzas_api:calcular-distancia"),
            data=json.dumps({
                "origen": {"lat": 19.4, "lng": -99.1},
                "destino": {"lat": 19.5, "lng": -99.2},
            }),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 503)


class AsistenteApiTests(TestCase):
    def post_mensaje(self, mensaje):
        return self.client.post(
            reverse("mudanzas_api:asistente"),
            data=json.dumps({"mensaje": mensaje}),
            content_type="application/json",
        )

    @patch("mudanzas_api.asistente._obtener_modelo")
    def test_saludo_devuelve_confianza_de_la_intencion_predecida(self, obtener_modelo):
        obtener_modelo.return_value = SimpleNamespace(
            classes_=(
                "no_se",
                "pregunta_servicio",
                "saludo",
                "rastreo_folio",
                "cotizar_mudanza",
            ),
            predict=lambda textos: ["saludo"],
            predict_proba=lambda textos: [[0.04, 0.05, 0.82, 0.03, 0.06]],
        )

        response = self.post_mensaje("Hola, necesito ayuda")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["confianza"], 0.82)

    def test_saludo_devuelve_intencion_y_respuesta(self):
        response = self.post_mensaje("Hola, necesito ayuda")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "saludo")
        self.assertIn("respuesta", response.json())

    def test_mensaje_vacio_indica_que_no_hubo_prediccion(self):
        response = self.post_mensaje("   ")

        self.assertEqual(response.status_code, 200)
        self.assertIsNone(response.json()["confianza"])

    def test_rastreo_consulta_la_solicitud_por_folio(self):
        servicio = Servicio.objects.get(clave="van_2p")
        recomendacion = {
            "servicio": servicio.clave,
            "confianza": 0.82,
            "corregido": False,
            "ranking": [{"servicio": servicio.clave, "confianza": 0.82}],
        }
        solicitud = SolicitudMudanza.objects.create(
            servicio=servicio,
            entrada=ENTRADA_VALIDADA,
            recomendacion=recomendacion,
            cotizacion={
                "total_mxn": 1234.5,
                "desglose": {"base_unidad_cuadrilla": 1234.5},
            },
        )

        response = self.post_mensaje(f"¿Dónde está mi mudanza {solicitud.folio}?")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "rastreo_folio")
        self.assertEqual(response.json()["folio"], solicitud.folio)
        self.assertEqual(response.json()["mudanza"]["servicio"]["clave"], servicio.clave)
        self.assertIn("está registrada", response.json()["respuesta"])
        self.assertIn("$1,234.50 MXN", response.json()["respuesta"])

    def test_pregunta_por_servicios_usa_el_catalogo(self):
        response = self.post_mensaje("¿Qué vehículos manejan para mudanzas?")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "pregunta_servicio")
        self.assertEqual(len(response.json()["servicios"]), 4)

    def test_cotizacion_guia_hacia_el_recomendador_sin_inventar_precio(self):
        response = self.post_mensaje("Quiero cotizar una mudanza")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "cotizar_mudanza")
        self.assertEqual(response.json()["accion"], "usar_recomendador")
        self.assertIn("cotización estimada", response.json()["respuesta"])

    def test_mensaje_fuera_de_dominio_se_clasifica_como_no_se(self):
        response = self.post_mensaje("Receta de tacos")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "no_se")

    def test_mensaje_no_textual_devuelve_error_de_validacion(self):
        response = self.client.post(
            reverse("mudanzas_api:asistente"),
            data=json.dumps({"mensaje": 42}),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 400)

    def test_asistente_reconoce_folio_de_seis_digitos(self):
        servicio = Servicio.objects.get(clave="van_2p")
        solicitud = SolicitudMudanza.objects.create(
            folio="MUD-004271",
            servicio=servicio,
            entrada=ENTRADA_VALIDADA,
            recomendacion={
                "servicio": servicio.clave,
                "confianza": 0.82,
                "corregido": False,
                "ranking": [{"servicio": servicio.clave, "confianza": 0.82}],
            },
        )

        response = self.post_mensaje(f"¿Dónde está mi mudanza {solicitud.folio}?")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "rastreo_folio")
        self.assertEqual(response.json()["folio"], "MUD-004271")


class CotizacionTests(TestCase):
    def test_calcula_desglose_completo_y_total_en_mxn(self):
        mudanza = {
            **ENTRADA_VALIDADA,
            "volumen_m3": 5.2,
            "distancia_km": 30,
            "num_objetos_pesados": 2,
            "piso_origen": 2,
            "piso_destino": 1,
            "elevador_origen": 0,
            "elevador_destino": 1,
            "distancia_acarreo_m": 25,
            "fragil_alto": 1,
            "requiere_embalaje": 1,
            "zona": "foranea",
        }

        cotizacion = calcular_cotizacion(mudanza, "van_2p")

        self.assertEqual(cotizacion, {
            "total_mxn": 3647.0,
            "desglose": {
                "base_unidad_cuadrilla": 800.0,
                "traslado_km": 600.0,
                "carga_descarga_volumen": 390.0,
                "objetos_pesados": 400.0,
                "pisos_sin_elevador": 360.0,
                "acarreo_largo": 40.0,
                "embalaje": 572.0,
                "manejo_fragil": 350.0,
                "foraneo_casetas_viaticos": 135.0,
            },
        })

    def test_no_cobra_extras_inactivos_y_rechaza_servicios_sin_tarifa(self):
        cotizacion = calcular_cotizacion(ENTRADA_VALIDADA, "camion_3_5t_3p")

        self.assertEqual(cotizacion["total_mxn"], 2102.0)
        self.assertEqual(cotizacion["desglose"]["acarreo_largo"], 0.0)
        self.assertEqual(cotizacion["desglose"]["embalaje"], 0.0)
        self.assertEqual(cotizacion["desglose"]["manejo_fragil"], 0.0)
        self.assertEqual(cotizacion["desglose"]["foraneo_casetas_viaticos"], 0.0)
        with self.assertRaises(ValueError):
            calcular_cotizacion(ENTRADA_VALIDADA, "pickup_2p")


class FolioTests(TestCase):
    def test_generar_folio_reintenta_si_ya_existe(self):
        servicio = Servicio.objects.get(clave="van_2p")
        SolicitudMudanza.objects.create(
            folio="MUD-000123",
            servicio=servicio,
            entrada=ENTRADA_VALIDADA,
            recomendacion={},
        )

        with patch("mudanzas_api.models.secrets.randbelow", side_effect=[123, 456]):
            nueva_solicitud = SolicitudMudanza.objects.create(
                servicio=servicio,
                entrada=ENTRADA_VALIDADA,
                recomendacion={},
            )

        self.assertEqual(nueva_solicitud.folio, "MUD-000456")
