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
python manage.py runserver
```

La API queda disponible en `http://127.0.0.1:8000/api/`.

## Endpoints

- `GET /api/servicios/`: lista los cinco servicios del modelo.
- `GET /api/servicios/<clave>/`: detalle de un servicio.
- `GET /api/mudanzas/`: lista las solicitudes registradas, de la mas reciente a
  la mas antigua.
- `POST /api/mudanzas/recomendar/`: valida la entrada, ejecuta el modelo y las
  reglas, registra el resultado y devuelve un folio `MUD-` seguido de seis
  digitos.
- `GET /api/mudanzas/<folio>/`: consulta la solicitud registrada.
- `POST /api/asistente/`: clasifica el mensaje, responde con datos del catálogo
  o consulta una mudanza por su folio.

El asistente carga `back/artifacts/modelo_asistente.joblib` una vez por proceso.
Recibe `{"mensaje":"..."}` (tambien acepta `{"texto":"..."}`) y devuelve al
menos `intencion` y `respuesta`. Sus intenciones manejadas son saludo,
rastreo de folio, pregunta sobre servicios, solicitud de cotizacion y fuera de
dominio. El rastreo confirma solicitudes y recomendaciones guardadas; no hay
ubicacion en vivo ni calculo de precios en este backend.

El `POST` recibe un objeto JSON con estas 18 claves:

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
  "zona": "centro",
  "clima": "despejado",
  "urgencia": "programada",
  "trafico": "medio"
}
```

Las variables binarias (`elevador_origen`, `elevador_destino`,
`fragil_alto`, `requiere_embalaje`) aceptan `0` o `1`. Los campos categoricos
deben usar las etiquetas del dataset/modelo. Una entrada incorrecta devuelve
HTTP 400 y no se guarda. La respuesta exitosa contiene `folio`, `entrada`,
`servicio`, y `recomendacion` (servicio, confianza, correccion por reglas y
ranking). Si las reglas descartan todas las opciones, se conserva el fallback
actual `camion_3_5t_3p` con confianza `0`.

## Pruebas

```powershell
python manage.py test mudanzas_api
```

El endpoint de recomendacion no usa autenticacion de sesion y acepta JSON
desde clientes como Flutter; por eso esta exento de CSRF. Antes de exponerlo
publicamente se debe proteger con autenticacion y limites de uso.
