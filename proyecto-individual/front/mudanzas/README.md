# Mudanzas (Flutter)

Cliente Flutter para el backend Django de `proyecto-individual/back`.

## Configuración

Desde esta carpeta instala las dependencias con `flutter pub get`.

Configura `ORS_API_KEY` en `proyecto-individual/back/.env`. La clave no se debe
incluir en la aplicación Flutter: el backend consulta OpenRouteService y
devuelve solo la distancia por carretera. El mapa permite seleccionar origen y
destino, pero no dibuja el trazado. Los mosaicos de OpenStreetMap se muestran
con su atribución.

## Ejecutar en web

En una terminal inicia Django desde `proyecto-individual/back`:

```powershell
python manage.py runserver
```

En otra terminal, desde `proyecto-individual/front/mudanzas`:

```powershell
flutter run -d chrome --web-port 5000 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

Django permite por defecto CORS desde `localhost` y `127.0.0.1` en cualquier
puerto. Cambia `CORS_ALLOWED_ORIGINS` en el servidor si usas otro origen.

## Ejecutar en emulador Android

Inicia Django escuchando en la red:

```powershell
python manage.py runserver 0.0.0.0:8000
```

Ejecuta Flutter usando el host del emulador Android:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api
```

Para un dispositivo físico, sustituye `10.0.2.2` por la IP local del equipo que
ejecuta Django. El permiso de red y tráfico HTTP sin cifrar del manifiesto se
incluyen para desarrollo local; en producción usa HTTPS y desactiva el tráfico
sin cifrar. Añade la IP del dispositivo a `DJANGO_ALLOWED_HOSTS` en el backend.

## Funcionalidad actual

- Menú lateral adaptable con Mudanzas y Vehículos, más un botón flotante de
  Asistente disponible desde ambas secciones. El chat conserva la conversación
  al cerrarse y volver a abrirse.
- Lista de mudanzas, búsqueda por folio y detalle.
- Chat con el asistente virtual para consultar folios, servicios y orientación
  para solicitar una recomendación.
- Creación de mudanza: paquetes con peso y dimensiones, totales calculados,
  características de acceso e inmueble, selección de origen/destino en el mapa,
  distancia por carretera desde OpenRouteService y recomendación del backend.
- Vehículos muestra el catálogo de servicios del backend.

Los paquetes de más de 60 kg se cuentan como objetos pesados. Su volumen se
calcula a partir de las dimensiones en centímetros y se convierte a metros
cúbicos antes de solicitar la recomendación.

## Pruebas

```powershell
flutter test
flutter analyze
```
