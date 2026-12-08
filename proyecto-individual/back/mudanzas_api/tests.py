import json
from io import BytesIO
from unittest.mock import patch

from django.test import TestCase
from django.test import override_settings
from django.urls import reverse

from .models import Servicio, SolicitudMudanza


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
    "zona": "centro",
    "clima": "despejado",
    "urgencia": "programada",
    "trafico": "medio",
}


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
            {"pickup_2p", "van_2p", "camion_3_5t_3p", "camion_5t_4p", "torton_6p"},
        )

    def test_servicio_inexistente_devuelve_404(self):
        response = self.client.get(
            reverse("mudanzas_api:detalle-servicio", kwargs={"clave": "desconocido"})
        )

        self.assertEqual(response.status_code, 404)


class RecomendadorApiTests(TestCase):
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
        self.assertEqual(SolicitudMudanza.objects.count(), 1)

        listado = self.client.get(reverse("mudanzas_api:lista-solicitudes"))
        self.assertEqual(listado.status_code, 200)
        self.assertEqual(len(listado.json()["mudanzas"]), 1)
        self.assertEqual(listado.json()["mudanzas"][0]["folio"], body["folio"])

        consulta = self.client.get(
            reverse(
                "mudanzas_api:detalle-solicitud",
                kwargs={"folio": body["folio"].lower()},
            )
        )
        self.assertEqual(consulta.status_code, 200)
        self.assertEqual(consulta.json()["folio"], body["folio"])

    def test_lista_solicitudes_vacia_devuelve_lista_vacia(self):
        response = self.client.get(reverse("mudanzas_api:lista-solicitudes"))

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json(), {"mudanzas": []})

    def test_entrada_invalida_no_se_registra(self):
        entrada = {**ENTRADA_VALIDADA, "clima": "tormenta"}
        response = self.client.post(
            reverse("mudanzas_api:recomendar-mudanza"),
            data=json.dumps(entrada),
            content_type="application/json",
        )

        self.assertEqual(response.status_code, 400)
        self.assertIn("clima", response.json()["detalles"])
        self.assertEqual(SolicitudMudanza.objects.count(), 0)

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

    def test_saludo_devuelve_intencion_y_respuesta(self):
        response = self.post_mensaje("Hola, necesito ayuda")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "saludo")
        self.assertIn("respuesta", response.json())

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
        )

        response = self.post_mensaje(f"¿Dónde está mi mudanza {solicitud.folio}?")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "rastreo_folio")
        self.assertEqual(response.json()["folio"], solicitud.folio)
        self.assertEqual(response.json()["mudanza"]["servicio"]["clave"], servicio.clave)
        self.assertIn("ubicación en vivo", response.json()["respuesta"])

    def test_pregunta_por_servicios_usa_el_catalogo(self):
        response = self.post_mensaje("¿Qué vehículos manejan para mudanzas?")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "pregunta_servicio")
        self.assertEqual(len(response.json()["servicios"]), 5)

    def test_cotizacion_guia_hacia_el_recomendador_sin_inventar_precio(self):
        response = self.post_mensaje("Quiero cotizar una mudanza")

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.json()["intencion"], "cotizar_mudanza")
        self.assertEqual(response.json()["accion"], "usar_recomendador")
        self.assertIn("no calcula precios", response.json()["respuesta"])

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
