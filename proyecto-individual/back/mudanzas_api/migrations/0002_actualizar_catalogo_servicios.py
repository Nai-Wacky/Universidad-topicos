from django.db import migrations


def actualizar_catalogo(apps, schema_editor):
    Servicio = apps.get_model("mudanzas_api", "Servicio")
    base = Servicio.objects.using(schema_editor.connection.alias)
    base.filter(clave="pickup_2p").update(activo=False, orden=5)
    base.filter(clave="van_2p").update(
        activo=True,
        capacidad_volumen_m3=11,
        capacidad_peso_kg=1500,
        distancia_maxima_km=150,
        orden=1,
    )
    base.filter(clave="camion_3_5t_3p").update(
        activo=True,
        capacidad_volumen_m3=20,
        capacidad_peso_kg=3500,
        distancia_maxima_km=600,
        orden=2,
    )
    base.filter(clave="camion_5t_4p").update(
        activo=True,
        capacidad_volumen_m3=38,
        capacidad_peso_kg=5000,
        distancia_maxima_km=600,
        orden=3,
    )
    base.filter(clave="torton_6p").update(
        activo=True,
        capacidad_volumen_m3=65,
        capacidad_peso_kg=12000,
        distancia_maxima_km=600,
        orden=4,
    )


def restaurar_catalogo(apps, schema_editor):
    Servicio = apps.get_model("mudanzas_api", "Servicio")
    base = Servicio.objects.using(schema_editor.connection.alias)
    base.filter(clave="pickup_2p").update(activo=True, orden=1)
    base.filter(clave="van_2p").update(
        activo=True,
        capacidad_volumen_m3=10,
        capacidad_peso_kg=1300,
        distancia_maxima_km=150,
        orden=2,
    )
    base.filter(clave="camion_3_5t_3p").update(
        activo=True,
        capacidad_volumen_m3=22,
        capacidad_peso_kg=3500,
        distancia_maxima_km=600,
        orden=3,
    )
    base.filter(clave="camion_5t_4p").update(
        activo=True,
        capacidad_volumen_m3=38,
        capacidad_peso_kg=5000,
        distancia_maxima_km=600,
        orden=4,
    )
    base.filter(clave="torton_6p").update(
        activo=True,
        capacidad_volumen_m3=65,
        capacidad_peso_kg=12000,
        distancia_maxima_km=600,
        orden=5,
    )


class Migration(migrations.Migration):
    dependencies = [
        ("mudanzas_api", "0001_initial"),
    ]

    operations = [
        migrations.RunPython(actualizar_catalogo, restaurar_catalogo),
    ]
