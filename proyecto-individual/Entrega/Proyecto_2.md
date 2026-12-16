# Proyecto 2 — Asistente conversacional para mudanzas

## Descripción

El asistente de este proyecto clasifica mensajes de texto en cinco intenciones:
saludo, rastreo de folio, pregunta sobre servicios, solicitud de cotización y
fuera de dominio (`no_se`). Un modelo de lenguaje clásico basado en TF-IDF y
regresión logística predice la intención; el backend usa esa etiqueta para
producir una respuesta controlada, consultar el catálogo o recuperar una
solicitud existente. Flutter ofrece una ventana de chat flotante en las
secciones de Mudanzas y Vehículos.

El asistente no sustituye al recomendador de mudanzas: no infiere vehículos,
no decide cuadrillas y no crea cotizaciones a partir de una conversación. Para
consultar el resultado de una mudanza, necesita un folio registrado y devuelve
la decisión que ya está guardada en el backend.

## 1. Estructura general del código actualizado

```text
proyecto-individual/
├── back/
│   ├── manage.py
│   ├── requirements.txt
│   ├── mudanzas/
│   │   ├── settings.py          # configuración Django y base SQLite
│   │   └── urls.py              # entrada raíz /api/
│   ├── mudanzas_api/
│   │   ├── urls.py              # rutas de la API
│   │   ├── views.py             # endpoint HTTP y acceso a datos
│   │   ├── asistente.py         # intención, reglas de respuesta y consultas
│   │   ├── recommender.py       # recomendador separado del asistente
│   │   ├── models.py            # Servicio y SolicitudMudanza
│   │   └── tests.py
│   ├── artifacts/
│   │   ├── modelo_asistente.joblib
│   │   └── modelo_mudanzas.joblib
│   └── db.sqlite3
├── dataset/
│   ├── preguntas_comprador.csv  # ejemplos texto,intencion
│   ├── entrenar_asistente.py
│   └── usar_asistente.py       # utilidad local de prueba
├── front/
│   └── mudanzas/
│       ├── lib/main.dart
│       ├── lib/services/mudanza_api.dart
│       ├── lib/screens/asistente_screen.dart
│       ├── lib/models/
│       └── test/
└── Entrega/
```

El `.joblib` del asistente se carga exclusivamente en el backend, desde
`back/artifacts/modelo_asistente.joblib`; no se empaca ni se carga en Flutter.
El cliente envía texto al API. Django clasifica el mensaje, consulta la base
cuando corresponde y retorna JSON. El modelo `modelo_mudanzas.joblib` y la
lógica de recomendación son independientes y se invocan desde el flujo de
creación de solicitudes, no desde el clasificador de intenciones del chat.

## 2. Dataset y script de entrenamiento

El corpus está en `dataset/preguntas_comprador.csv` y tiene las columnas
`texto,intencion`. Contiene **165 ejemplos**:

| Intención | Ejemplos |
|---|---:|
| `saludo` | 30 |
| `rastreo_folio` | 30 |
| `pregunta_servicio` | 35 |
| `cotizar_mudanza` | 35 |
| `no_se` | 35 |

Muestra representativa:

```csv
texto,intencion
hola,saludo
donde esta mi mudanza D2757CBE,rastreo_folio
por que me toco camion de 3.5 toneladas,pregunta_servicio
cuanto cuesta una mudanza de departamento,cotizar_mudanza
cual es el clima en marte,no_se
```

Los mensajes de rastreo del corpus son ejemplos de intención; algunos incluyen
códigos ilustrativos que no son folios válidos de producción. En el backend el
folio se extrae por separado y debe cumplir `MUD-` más seis dígitos. Por eso,
una frase puede clasificarse como rastreo y todavía recibir una petición para
que se proporcione el folio completo.

El entrenamiento está implementado en
[`dataset/entrenar_asistente.py`](../dataset/entrenar_asistente.py). Divide el
corpus de forma estratificada, reserva 25% para evaluación, transforma texto
con `TfidfVectorizer(ngram_range=(1, 2))`, entrena
`LogisticRegression(max_iter=2000)`, imprime exactitud e informe de
clasificación y guarda el pipeline completo con `joblib`.

## 3. Artefacto e instrucciones para regenerarlo

El artefacto listo para usar está en
`back/artifacts/modelo_asistente.joblib`. Para regenerarlo desde
`proyecto-individual/dataset`, instala dependencias y ejecuta:

```powershell
python -m pip install -r ..\back\requirements.txt
python .\entrenar_asistente.py
Copy-Item .\modelo_asistente.joblib ..\back\artifacts\modelo_asistente.joblib -Force
```

El script guarda `dataset/modelo_asistente.joblib`; el último comando coloca
ese archivo en la ruta exacta que carga Django. El entrenamiento depende de
`pandas`, `scikit-learn` y `joblib`, ya incluidos en los requisitos del backend.
El backend comprueba que las cinco clases sean exactamente
`saludo`, `rastreo_folio`, `pregunta_servicio`, `cotizar_mudanza` y `no_se`;
si el archivo no existe, responde que el asistente no está disponible, y si
las clases no coinciden, falla explícitamente al cargar el modelo.

Para ejecutar el asistente se inicia Django desde `back`:

```powershell
python manage.py migrate
python manage.py runserver
```

Y, en otra terminal, Flutter desde `front/mudanzas`:

```powershell
flutter pub get
flutter run -d chrome --web-port 5000 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

Pruebas del API y el cliente:

```powershell
# En back
python manage.py test mudanzas_api

# En front/mudanzas
flutter test
flutter analyze
```

El endpoint conversacional es `POST /api/asistente/` y recibe
`{"mensaje":"Hola, necesito ayuda"}`. La respuesta incluye `intencion`,
`respuesta` y `confianza`; esta última es la probabilidad asignada a la
intención predicha, no una probabilidad de que una recomendación de vehículo
sea correcta. El endpoint no devuelve texto libre generado por un LLM.

## 4. Capturas del chat


1. **Saludo:** enviar “Hola”. Capturas/Asistente_hola.png
2. **Consulta con folio:** usar un folio real existente con formato 
   `MUD-######`; la respuesta debe corresponder al servicio guardado en esa
   solicitud. Capturas/Asistente_consulta.png
3. **Pregunta del dominio:** por ejemplo, “¿Qué vehículos manejan para
   mudanzas?”; la respuesta se forma con el catálogo activo. Capturas/Asistente_dominio.png
4. **Fuera de dominio:** por ejemplo, “¿Cuál es la capital de Marte?”; debe
   responder que puede ayudar con folios, servicios y recomendaciones. Capturas/Asistente_fuera_dominio.png


## 5. Enfoque del asistente y relación con el recomendador

El asistente utiliza un clasificador supervisado para identificar qué tipo de
ayuda solicita la persona. A partir de esa intención, `asistente.py` usa
respuestas predefinidas y, cuando se pregunta por una solicitud, consulta por
folio el registro persistido; para preguntas de catálogo, lee los servicios
activos. Ante una solicitud de cotización sin folio, orienta a completar el
formulario de recomendación. No inventa la decisión del recomendador porque no
la calcula: comunica la recomendación guardada en `SolicitudMudanza` o dirige
al flujo que sí ejecuta `recommender.py` y `pricing.py`.

La predicción del asistente es una **intención**, no una respuesta factual
autónoma. La confianza de esa clasificación no debe interpretarse como
confianza del servicio de mudanza ni como verificación del contenido. Para
folios inexistentes, el sistema informa que no encuentra el registro; no
completa datos por inferencia.

## 6. Análisis de patrones web y móvil actualizado

El análisis del Proyecto 1 se actualizó con los patrones y responsabilidades
del asistente en
[Analisis_patrones.md](Analisis_patrones.md). Incluye el papel del Adapter
entre clases de intención y respuestas de API, la separación
cliente/servidor, los estados de red del chat y la diferencia entre el
clasificador conversacional y el recomendador del dominio.