from django.urls import path

from . import views


app_name = "mudanzas_api"

urlpatterns = [
    path("servicios/", views.lista_servicios, name="lista-servicios"),
    path("servicios/<slug:clave>/", views.detalle_servicio, name="detalle-servicio"),
    path("mudanzas/recomendar/", views.recomendar_mudanza, name="recomendar-mudanza"),
    path("rutas/distancia/", views.calcular_distancia, name="calcular-distancia"),
    path("mudanzas/", views.lista_solicitudes, name="lista-solicitudes"),
    path("mudanzas/<str:folio>/", views.detalle_solicitud, name="detalle-solicitud"),
    path("asistente/", views.asistente, name="asistente"),
]
