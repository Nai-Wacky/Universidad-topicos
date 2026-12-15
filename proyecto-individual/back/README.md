# Backend de Mudanzas

API monolitica con Django y SQLite. El modelo y las reglas se ejecutan en el
servidor; el artefacto se carga desde `back/artifacts/modelo_mudanzas.joblib`.
El directorio `dataset` no se necesita para ejecutar el backend.

## Preparacion y ejecucion (PowerShell)

Desde `proyecto-individual/back`:

```powershell
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
python manage.py migrate
python manage.py runserver 0.0.0.0:8000
```

La API queda disponible en `http://127.0.0.1:8000/api/`.
Django carga automaticamente `ORS_API_KEY` desde `back/.env`. El archivo debe
contener una linea como `ORS_API_KEY=tu-clave-de-openrouteservice`; tambien
puedes definir `OPENROUTESERVICE_API_KEY` como variable de entorno. El `.env`
esta excluido de Git: no incluyas la clave en Flutter ni la subas al repositorio.

## Endpoints

- `GET /api/servicios/`: lista los cuatro servicios actuales del modelo.
- `GET /api/servicios/<clave>/`: detalle de un servicio.
- `GET /api/mudanzas/`: lista las solicitudes registradas, de la mas reciente a
  la mas antigua.
- `POST /api/mudanzas/recomendar/`: valida la entrada, ejecuta el modelo y las
  reglas, calcula una cotizacion estimada, registra el resultado y devuelve un
  folio `MUD-` seguido de seis digitos.
- `GET /api/mudanzas/<folio>/`: consulta la solicitud registrada.
- `POST /api/rutas/distancia/`: obtiene la distancia por carretera (sin
  geometria) de OpenRouteService. Recibe `origen` y `destino` como
  `{ "lat": ..., "lng": ... }`.
- `POST /api/asistente/`: clasifica el mensaje, responde con datos del catálogo
  o consulta una mudanza por su folio.

El asistente carga `back/artifacts/modelo_asistente.joblib` una vez por proceso.
Recibe `{"mensaje":"..."}` (tambien acepta `{"texto":"..."}`) y devuelve al
menos `intencion`, `respuesta` y `confianza`. `confianza` es la probabilidad
asignada por el modelo a la intencion predicha, como numero entre `0` y `1`;
es `null` cuando el mensaje esta vacio y no se ejecuta una prediccion. Sus
intenciones manejadas son saludo, rastreo de folio, pregunta sobre servicios,
solicitud de cotizacion y fuera de dominio. El rastreo confirma solicitudes,
recomendaciones y cotizaciones guardadas; no hay ubicacion en vivo.

El `POST` recibe un objeto JSON con estas 16 claves:

```json
{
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
  "trafico": "medio"
}
```

`POST /api/mudanzas/recomendar/` tambien acepta las coordenadas `origen` y
`destino` (ambas con `lat` y `lng`) para conservarlas en el registro, ademas de
las 16 caracteristicas usadas por el modelo. `zona` acepta `local` o `foranea`.
Puede incluir `paquetes`, una lista
con nombre, peso y dimensiones para mostrar el detalle en el cliente.

La respuesta exitosa incluye `cotizacion`, un objeto con `total_mxn` y el
`desglose` de tarifa base, traslado por kilometro, carga/descarga por volumen,
objetos pesados, pisos sin elevador, acarreo mayor a 20 m, embalaje, manejo
fragil y casetas/viaticos para mudanzas foraneas. Los cargos se calculan con las
tarifas de `mudanzas_api/pricing.py` y se redondean a centavos. Es una
estimacion que debe confirmarse antes de contratar. El documento de tarifas no
especifica impuestos, por lo que no se agregan en este calculo. Las solicitudes
anteriores a esta funcion devuelven `cotizacion: null`.

Los cuatro servicios activos son `van_2p`, `camion_3_5t_3p`,
`camion_5t_4p` y `torton_6p`. La migracion del catalogo desactiva `pickup_2p`
sin eliminarlo para conservar las solicitudes historicas.

El artefacto de `back/artifacts/modelo_mudanzas.joblib` debe generarse de nuevo
con las 16 columnas y las cuatro clases descritas arriba. El backend valida ese
esquema al cargarlo y devuelve HTTP 503 si encuentra un modelo antiguo.

Para Flutter Web se permiten por defecto los origenes `localhost` y
`127.0.0.1` en cualquier puerto (incluyendo el puerto dinamico de
`flutter run -d web-server`). Los origenes adicionales se pueden configurar
mediante `CORS_ALLOWED_ORIGINS`, separandolos con comas; el acceso local sigue
permitido aunque se configure esa variable.
Para permitir el emulador Android se incluye `10.0.2.2` en `ALLOWED_HOSTS`; en
un dispositivo fisico agrega la IP del equipo cliente mediante
`DJANGO_ALLOWED_HOSTS`.

Las variables binarias (`elevador_origen`, `elevador_destino`,
`fragil_alto`, `requiere_embalaje`) aceptan `0` o `1`. Los campos categoricos
deben usar las etiquetas del dataset/modelo. Una entrada incorrecta devuelve
HTTP 400 y no se guarda. La respuesta exitosa contiene `folio`, `entrada`, `servicio`,
`recomendacion` (servicio, confianza, correccion por reglas y ranking) y
`cotizacion`. Si las reglas descartan todas las opciones, se conserva el
fallback actual `camion_3_5t_3p` con confianza `0`.

## Pruebas

```powershell
python manage.py test mudanzas_api
```

El endpoint de recomendacion no usa autenticacion de sesion y acepta JSON
desde clientes como Flutter; por eso esta exento de CSRF. Antes de exponerlo
publicamente se debe proteger con autenticacion y limites de uso.
