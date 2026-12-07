from django.contrib import admin

from .models import Servicio, SolicitudMudanza


@admin.register(Servicio)
class ServicioAdmin(admin.ModelAdmin):
    list_display = ("clave", "nombre", "personas", "activo")
    list_filter = ("activo",)
    search_fields = ("clave", "nombre")


@admin.register(SolicitudMudanza)
class SolicitudMudanzaAdmin(admin.ModelAdmin):
    list_display = ("folio", "servicio", "creada_en")
    list_filter = ("servicio", "creada_en")
    search_fields = ("folio",)
    readonly_fields = ("folio", "servicio", "entrada", "recomendacion", "creada_en")
