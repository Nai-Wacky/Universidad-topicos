import secrets

from django.db import models


class Servicio(models.Model):
    clave = models.CharField(max_length=32, unique=True)
    nombre = models.CharField(max_length=100)
    descripcion = models.TextField()
    personas = models.PositiveSmallIntegerField()
    capacidad_volumen_m3 = models.FloatField()
    capacidad_peso_kg = models.PositiveIntegerField()
    distancia_maxima_km = models.PositiveSmallIntegerField()
    orden = models.PositiveSmallIntegerField(default=0)
    activo = models.BooleanField(default=True)

    class Meta:
        ordering = ["orden", "clave"]

    def __str__(self):
        return self.nombre


def generar_folio():
    for _ in range(100):
        folio = f"MUD-{secrets.randbelow(1_000_000):06d}"
        if not SolicitudMudanza.objects.filter(folio=folio).exists():
            return folio
    raise RuntimeError("No se pudo generar un folio unico despues de varios intentos.")


class SolicitudMudanza(models.Model):
    folio = models.CharField(max_length=36, unique=True, default=generar_folio)
    servicio = models.ForeignKey(Servicio, on_delete=models.PROTECT, related_name="solicitudes")
    entrada = models.JSONField()
    recomendacion = models.JSONField()
    cotizacion = models.JSONField(null=True, blank=True, default=None)
    creada_en = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["-creada_en"]

    def __str__(self):
        return self.folio
