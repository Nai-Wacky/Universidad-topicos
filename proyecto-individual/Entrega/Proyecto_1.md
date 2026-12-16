# Proyecto 1 — Individual: datos y recomendador adaptado al tema

## Descripción

El proyecto implementa una aplicación para registrar mudanzas y recomendar el
vehículo de carga y el tamaño de cuadrilla adecuados. Un modelo supervisado
estima las probabilidades de cuatro servicios; el backend contrasta el ranking
con reglas de capacidad y viabilidad, calcula una cotización estimada y guarda
la solicitud en SQLite. El cliente Flutter permite capturar la información,
consultar el resultado y buscar solicitudes por folio.

## 1. Estructura general del código

```text
proyecto-individual/
├── back/
│   ├── manage.py
│   ├── requirements.txt
│   ├── mudanzas/                 # configuración y URLs raíz de Django
│   ├── mudanzas_api/             # API, modelos, lógica y pruebas
│   │   ├── migrations/
│   │   ├── models.py
│   │   ├── views.py
│   │   ├── recommender.py
│   │   ├── pricing.py
│   │   ├── routing.py
│   │   ├── asistente.py
│   │   └── tests.py
│   ├── artifacts/                # modelos .joblib usados en ejecución
│   └── db.sqlite3                # base local creada/mantenida por Django
├── front/
│   └── mudanzas/
│       ├── pubspec.yaml
│       ├── lib/
│       │   ├── main.dart
│       │   ├── models/           # modelos de datos del cliente
│       │   ├── services/         # comunicación HTTP/JSON
│       │   └── screens/          # pantallas y formularios
│       └── test/
├── dataset/                      # generadores, entrenamiento y datos de muestra
└── Entrega/                      # documentación
```

En Django, `mudanzas/urls.py` dirige las solicitudes bajo `/api/` a
`mudanzas_api/urls.py`; sus rutas invocan las vistas de `views.py`. La
recomendación, validación de reglas, cotización y cálculo de distancia están
separados en sus propios módulos. La aplicación Flutter contiene la navegación
y el panel del asistente en [main.dart](../front/mudanzas/lib/main.dart), los
modelos JSON en `lib/models/`, las pantallas en `lib/screens/` y el cliente de
la API en [mudanza_api.dart](../front/mudanzas/lib/services/mudanza_api.dart).

`dataset/` no es necesario para ejecutar el servicio. Contiene los programas y
archivos empleados para generar y entrenar el recomendador. El artefacto que
carga el backend es `back/artifacts/modelo_mudanzas.joblib`.

## 2. Instalación y ejecución

### Backend (PowerShell)

Abre una terminal en `proyecto-individual/back` y ejecuta:

```powershell
py -m venv .venv
.\.venv\Scripts\Activate.ps1
python -m pip install -r requirements.txt
python manage.py migrate
python manage.py runserver
```

La API estará disponible en `http://127.0.0.1:8000/api/`. Para comprobar el
backend:

```powershell
python manage.py check
python manage.py test mudanzas_api
```

La distancia por carretera requiere una clave de OpenRouteService. Guárdala
localmente en `back/.env` como `ORS_API_KEY=tu_clave`; no la incluyas en Flutter
ni en la entrega. El backend usa el proveedor de rutas para obtener solo la
distancia, no para dibujar el trazado. Sin la clave se pueden probar las demás
funciones, pero el cálculo de distancia desde el formulario no estará
disponible.

### Cliente Flutter para web

Con el servidor Django en ejecución, abre otra terminal en
`proyecto-individual/front/mudanzas`:

```powershell
flutter pub get
flutter run -d chrome --web-port 5000 --dart-define=API_BASE_URL=http://127.0.0.1:8000/api
```

Para comprobar el cliente:

```powershell
flutter test
flutter analyze
```

En el emulador Android se puede ejecutar
`flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api`; el backend
debe escuchar en la red local con `python manage.py runserver 0.0.0.0:8000`.
Para un dispositivo físico, se reemplaza `10.0.2.2` por la IP local del equipo
que ejecuta Django.

## 3. Datos de prueba y regeneración del modelo

El conjunto de datos usado para el recomendador es sintético. En
`dataset/mudanzas_servicios.csv` hay 10,000 registros y la etiqueta
`servicio_recomendado`; `id_mudanza` identifica la fila y no se usa como
característica de predicción. Las 16 entradas del modelo son:

- Numéricas: `volumen_m3`, `peso_total_kg`, `num_objetos_pesados`,
  `distancia_km`, `piso_origen`, `piso_destino`, `elevador_origen`,
  `elevador_destino`, `distancia_acarreo_m`, `fragil_alto`,
  `requiere_embalaje`, `hora_inicio`.
- Categóricas: `tipo_inmueble` (`estudio`, `departamento`, `casa_chica`,
  `casa_grande`, `oficina`), `acceso_calle` (`amplia`, `angosta`,
  `privada_restringida`), `zona` (`local`, `foranea`) y `trafico` (`bajo`,
  `medio`, `alto`).

Las clases posibles son `van_2p`, `camion_3_5t_3p`, `camion_5t_4p` y
`torton_6p`. Para regenerar los datos y entrenar el árbol, instala las
dependencias fijadas del backend y ejecuta desde `proyecto-individual/dataset`:

```powershell
python -m pip install -r ..\back\requirements.txt
python .\generar_dataset.py --filas 10000 --semilla 42 --salida mudanzas_servicios.csv
python .\entrenar_arbol.py --datos mudanzas_servicios.csv --profundidad 8 --salida modelo_mudanzas.joblib
Copy-Item .\modelo_mudanzas.joblib ..\back\artifacts\modelo_mudanzas.joblib -Force
```

El generador usa semilla `42` por defecto. El entrenamiento separa el 20% de
los registros para evaluación, transforma las categorías con one-hot encoding
y entrena un `DecisionTreeClassifier` con pesos balanceados. Se deben
conservar los cuatro nombres de clase y las 16 columnas en el mismo orden:
el backend verifica ambos al cargar el artefacto y rechaza modelos
incompatibles. El archivo `back/artifacts/modelo_asistente.joblib` es un
artefacto distinto; estos scripts no lo regeneran.

Para probar la API de recomendación se puede enviar un objeto JSON con las 16
características. También se aceptan `origen` y `destino` como coordenadas y
`paquetes` como información adicional para conservar en el registro; no son
entradas del clasificador. En la aplicación Flutter se captura al menos un
paquete y se seleccionan ambos puntos en el mapa para obtener la distancia.

## 4. Capturas: entradas → recomendación → reglas → registro → folio

**Pendiente de completar por el autor:** agregar aquí las capturas propias de
la ejecución. La secuencia sugerida es:

1. Entradas de la mudanza y paquetes.
2. Servicio elegido y confianza/ranking del modelo.
3. Indicador de ajuste por reglas y alternativas.
4. Registro de la mudanza y cotización.
5. Folio `MUD-` generado y visible en el detalle o en la lista.

No se incluyen imágenes en este documento para que puedas tomar las capturas
directamente de tu entorno y verificar que corresponden a la ejecución
entregada.

## 5. Caso donde las reglas corrigen al modelo

Este caso corresponde al registro `MUD-000228` del CSV y se verificó con el
artefacto actualmente instalado. Para reproducir la predicción, se envían estas
16 entradas a `POST /api/mudanzas/recomendar/`:

```json
{
  "volumen_m3": 24.58,
  "peso_total_kg": 2714.4,
  "num_objetos_pesados": 3,
  "distancia_km": 19.84,
  "piso_origen": 0,
  "piso_destino": 1,
  "elevador_origen": 0,
  "elevador_destino": 0,
  "distancia_acarreo_m": 53,
  "fragil_alto": 1,
  "requiere_embalaje": 0,
  "hora_inicio": 7,
  "tipo_inmueble": "casa_chica",
  "acceso_calle": "privada_restringida",
  "zona": "local",
  "trafico": "alto"
}
```

El ranking observado del árbol comienza con `torton_6p` (confianza `0.506`) y
`camion_5t_4p` (`0.494`). Sin embargo, la regla de acceso prohíbe un torton en
una calle `privada_restringida`; por ello, el motor descarta la primera opción
y elige el camión de 5 toneladas, que sí es viable para 24.58 m³, 2,714.4 kg y
19.84 km. La regla de objetos pesados también descarta la van porque hay tres,
pero no impide usar el camión 5 t. La respuesta marca
`recomendacion.corregido: true` y conserva el ranking para explicar el cambio.

Para esos mismos datos, el backend calculó una cotización estimada de
**$6,351.74 MXN** con el camión 5 t. Al aceptar la solicitud, guarda entrada,
ranking, servicio y cotización en SQLite y devuelve un folio único con formato
`MUD-` seguido de seis dígitos. La API expone el indicador `corregido` y el
ranking, pero no devuelve una explicación textual individual de cada regla;
la causa se justifica contrastando los datos con las restricciones descritas.

Las reglas de viabilidad del backend incluyen límites de volumen, peso y
distancia por servicio; exclusión de camiones grandes en accesos angostos;
exclusión del torton en accesos privados restringidos; prohibición de la van
con tres o más objetos pesados; y restricción de la van cuando hay al menos
tres pisos sin elevador y el volumen supera 12 m³. Si ninguna clase resulta
viable, el recomendador usa el fallback documentado `camion_3_5t_3p` con
confianza cero.

## 6. ¿Qué recomienda nuestro sistema frente al ejemplo de clase?

A diferencia de un ejercicio que se limita a aplicar un modelo sobre una fila
de datos y mostrar su clase más probable, este proyecto integra el
recomendador dentro de un flujo completo para mudanzas: recibe características
de la carga y los inmuebles, obtiene el ranking de un árbol de decisión
entrenado con datos sintéticos, filtra las opciones con reglas deterministas
de capacidad y acceso, calcula una cotización estimada en MXN y registra el
resultado en SQLite. La solicitud se puede recuperar por un folio `MUD-` de
seis dígitos desde Flutter. El modelo no es un Random Forest ni el sistema
declara una certificación normativa; el control de viabilidad y el registro
son las extensiones que se añadieron alrededor de la predicción.

## 7. Análisis de patrones web y móvil

El análisis de los patrones realmente presentes en el backend y en Flutter se
incluye aquí y se desarrolla en el documento independiente
[Análisis de patrones (web y móvil)](Analisis_patrones.md). En resumen:

| Patrón o decisión | Módulo representativo | Inconveniente que ayuda a evitar |
|---|---|---|
| Pipeline híbrida de modelo y reglas (equivalente funcional, no Strategy GoF intercambiable) | `back/mudanzas_api/recommender.py` | Aceptar una clase probable que incumple capacidades o acceso. |
| Despachador central de rutas / Front Controller | `back/mudanzas/urls.py`, `back/mudanzas_api/urls.py` | Distribuir la selección de endpoints entre componentes no relacionados. |
| ORM de Django; acceso similar a Repository, sin una capa Repository propia | `back/mudanzas_api/models.py`, `views.py` | Acoplar persistencia a SQL manual y duplicar el mapeo de relaciones. |
| Separación tipo MVC/servicio en Flutter | `lib/models/`, `lib/services/mudanza_api.dart`, `lib/screens/` | Mezclar transporte JSON, datos y presentación en los widgets. |
| Composición y estado de navegación/panel | `front/mudanzas/lib/main.dart` | Atar el chat a una pantalla y perder acceso al cambiar de sección. |