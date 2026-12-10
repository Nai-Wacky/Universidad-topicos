from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        ("mudanzas_api", "0002_actualizar_catalogo_servicios"),
    ]

    operations = [
        migrations.AddField(
            model_name="solicitudmudanza",
            name="cotizacion",
            field=models.JSONField(blank=True, default=None, null=True),
        ),
    ]
