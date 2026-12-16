# Análisis de patrones (web y móvil)

Este análisis describe decisiones observables en la implementación de los
proyectos 1 y 2 del recomendador de mudanzas y el asistente conversacional. No
se afirma que todas correspondan literalmente a patrones GoF: cuando la
arquitectura es una aproximación o no existe una capa formal, se indica
explícitamente.

## Backend web/API

### 1. Recomendación híbrida: modelo probabilístico más políticas de viabilidad

**Módulo:** `back/mudanzas_api/recommender.py`.

El modelo `.joblib` produce probabilidades para las cuatro clases de servicio.
`recomendar()` las ordena y busca la primera alternativa para la que
`es_posible()` devuelve verdadero. Esta última concentra límites de capacidad,
acceso vial, número de objetos pesados y pisos sin elevador. El resultado
conserva el ranking, la confianza de la alternativa elegida y el indicador
`corregido`; si ninguna opción es viable, aplica el fallback definido.

Esto es una **política de decisión híbrida** o equivalente funcional a
combinar estrategias, pero no una implementación clásica de Strategy: no hay
una interfaz de estrategia ni un conjunto de algoritmos intercambiables
inyectados en tiempo de ejecución. La separación evita que una probabilidad
alta se trate como autorización suficiente cuando contradice las restricciones
operativas del servicio.

### 2. Front Controller / despacho central de rutas

**Módulos:** `back/mudanzas/urls.py` y `back/mudanzas_api/urls.py`.

El URLconf raíz reúne la administración y delega `/api/` al URLconf de la
aplicación. Este segundo módulo enlaza rutas concretas con funciones de
`views.py`, por ejemplo, recomendación, catálogo, solicitudes, distancia y
asistente. Es el equivalente de un despachador central de solicitudes de
Django; no significa que exista una única vista que implemente toda la API.

La división permite localizar el contrato de cada endpoint en un lugar
predecible y evita repartir la selección de rutas entre pantallas o entre
distintas funciones de negocio. Las vistas siguen realizando tareas de
validación y coordinación, mientras que recomendación, cotización y rutas
están en módulos especializados.

### 3. Persistencia con ORM: Repository solo como analogía

**Módulos:** `back/mudanzas_api/models.py` y `back/mudanzas_api/views.py`.

`Servicio` y `SolicitudMudanza` describen las entidades persistidas con modelos
Django. Las vistas consultan el catálogo con el ORM (`filter`,
`select_related`) y crean solicitudes mediante `objects.create`; las
migraciones mantienen el esquema y el catálogo inicial.

La implementación **no tiene una clase Repository dedicada** que envuelva cada
consulta. Es más preciso describirla como acceso ORM de Django con
responsabilidad de persistencia en los modelos, similar en intención a un
Repository. Aun sin esa capa adicional, el ORM evita SQL manual repetido,
mapeo disperso de filas y relaciones sin representar; la ausencia de un
Repository propio también mantiene acotada la complejidad para el tamaño actual
del backend.

### 4. Servicio de dominio y separación de responsabilidades

**Módulos:** `back/mudanzas_api/recommender.py`,
`back/mudanzas_api/pricing.py`, `back/mudanzas_api/routing.py` y
`back/mudanzas_api/asistente.py`.

La vista de recomendación recibe y valida el JSON, llama al recomendador,
resuelve el servicio del catálogo, calcula la cotización y registra el
resultado. El cálculo tarifario está aislado en `pricing.py`; la integración
externa de rutas y coordenadas se encuentra en `routing.py`; la clasificación
del mensaje y la composición de respuestas del asistente están en
`asistente.py`.

Esta separación evita concentrar el algoritmo, las tarifas, la integración
externa y la persistencia en una vista monolítica. También permite probar
reglas y cálculos por separado, con dobles del modelo o del proveedor externo.

### 5. Adapter funcional: del clasificador a la respuesta de conversación

**Módulos:** `back/mudanzas_api/asistente.py` (`responder()` y
`_generar_respuesta()`) y `back/mudanzas_api/views.py` (`asistente()`).

El modelo de texto devuelve una etiqueta (`saludo`, `rastreo_folio`,
`pregunta_servicio`, `cotizar_mudanza` o `no_se`) y probabilidades. Esa salida
no es todavía una respuesta útil para la aplicación: `asistente.py` la adapta
a un contrato de respuesta común con intención, mensaje, confianza y los
datos opcionales de folio, solicitud, catálogo o acción. Para ello agrega
información real consultada desde el backend y usa plantillas específicas
para cada intención. La vista serializa ese resultado como JSON para el
cliente.

Es un **Adapter funcional**, no una clase GoF independiente con interfaces
formalizadas. Evita que la API exponga directamente estructuras internas del
pipeline de scikit-learn o que la UI tenga que conocer sus clases y
probabilidades. Si cambia el modelo o se amplía una respuesta, la traducción
queda delimitada en el backend, manteniendo estable el contrato HTTP.

## Cliente Flutter

### 6. Separación tipo MVC en capas, no MVC estricto

**Módulos:** `front/mudanzas/lib/models/`, `lib/services/mudanza_api.dart` y
`lib/screens/`.

Los modelos como `Mudanza` y `ServicioMudanza` transforman objetos JSON en
datos del cliente. `MudanzaApi` centraliza URLs, solicitudes HTTP,
serialización, validación básica de respuestas y errores. Las pantallas y
widgets de `screens/` construyen la interfaz y coordinan las interacciones.

Es una separación **inspirada en MVC**: los modelos son Model, las pantallas
son View y la capa de servicio cumple parte de la coordinación que a veces se
asigna a Controller. No hay un framework MVC ni controladores independientes
para cada pantalla. La división evita que cada widget tenga que repetir
peticiones HTTP, decodificación JSON y tratamiento de errores, y hace posible
probar la interfaz con una API falsa.

### 7. Composición de UI y estado en el shell

**Módulos:** `front/mudanzas/lib/main.dart` y los componentes de
`front/mudanzas/lib/screens/`.

`MudanzasShell` conserva el estado de navegación y monta la sección elegida;
las pantallas componen widgets de formulario, tarjetas, tablas y detalles. El
chat se muestra como un panel superpuesto sobre el contenido, no como una
tercera sección del menú. Su estado visible se controla desde el shell y el
estado de la conversación permanece en el widget del asistente mientras se
cierra y se vuelve a abrir.

Es una decisión de composición y manejo de estado con `StatefulWidget` y
`setState`, no un patrón formal como BLoC o Redux. Evita mezclar navegación con
la lógica interna del chat y permite acceder al asistente desde Mudanzas o
Vehículos sin duplicar la interfaz ni reemplazar la página actual.

En el chat, `AsistenteScreen` (`front/mudanzas/lib/screens/asistente_screen.dart`)
mantiene la lista de mensajes y los estados de envío. Mientras espera la
respuesta agrega un indicador de escritura; si la llamada falla, agrega un
mensaje de error visible y permite continuar conversando. El panel permanece
montado cuando se oculta, para conservar el estado local al abrirlo de nuevo.
Esto evita que la navegación principal gestione los mensajes o que un error
de red se confunda con una respuesta exitosa.

### 8. Cliente API único como Service Layer y adaptación HTTP

**Módulo:** `front/mudanzas/lib/services/mudanza_api.dart`.

El servicio encapsula el host configurable, endpoints, cliente HTTP y
conversión de respuestas a los modelos utilizados por la UI. Esta capa actúa
como Service Layer del cliente (no como Repository local de una base de datos,
ya que Flutter no persiste aquí las solicitudes).

Centralizar esta integración evita dispersar URLs y formatos de transporte en
los widgets, reduce el acoplamiento con Django y permite sustituir la API por
un doble durante las pruebas.

Para el chat, `consultarAsistente()` adapta la llamada del cliente a
`POST /api/asistente/`: serializa `{"mensaje": ...}`, decodifica JSON, rechaza
respuestas HTTP fallidas y valida que `respuesta` sea texto no vacío. La
pantalla extrae y valida `confianza` antes de mostrarla. Es una responsabilidad
complementaria al Adapter del backend: aquí se traduce el protocolo HTTP a los
datos y errores que la UI puede manejar, sin cargar el clasificador en Dart.

## Separación de responsabilidades entre asistente y recomendador

**Backend:** `back/mudanzas_api/asistente.py` clasifica la intención del texto,
recupera por folio resultados existentes o consulta el catálogo. Carga
`back/artifacts/modelo_asistente.joblib` una vez por proceso. No elige
vehículos ni calcula una recomendación nueva.

**Recomendador:** `back/mudanzas_api/recommender.py` recibe las 16
características estructuradas de la mudanza, usa
`back/artifacts/modelo_mudanzas.joblib`, aplica límites operativos y devuelve
servicio, confianza, ranking e indicador de corrección. La cotización se
calcula separadamente en `pricing.py`, y la operación se persiste mediante los
modelos Django.

**Cliente/servidor:** `front/mudanzas/lib/screens/asistente_screen.dart`
presenta mensajes, carga, errores y confianza de intención. El servicio
`front/mudanzas/lib/services/mudanza_api.dart` envía el texto por HTTP. Ambos
modelos `.joblib` viven en `back/artifacts/`; Flutter no contiene los modelos
ni replica su lógica. El navegador recibe únicamente respuestas JSON, no el
artefacto entrenado.

## Resumen

El backend contiene dos modelos con responsabilidades distintas, conecta sus
rutas HTTP con servicios y respuestas tipadas por contrato y persiste las
solicitudes del recomendador. El Adapter del asistente transforma una etiqueta
de intención en una respuesta conversacional que puede incluir datos
consultados, pero no sustituye la decisión de mudanza. Flutter mantiene el chat
y estados de red en su UI y se comunica con el servidor mediante un cliente API
único. El proyecto no implementa un Strategy GoF intercambiable ni un
Repository propio; nombrarlos como aproximaciones refleja con mayor fidelidad
el código.
