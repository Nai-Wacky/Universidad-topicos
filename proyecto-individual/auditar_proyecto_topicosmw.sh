#!/usr/bin/env bash
# =============================================================================
# Auditoría analítica de entregas — TopicosMW (bash puro)
# =============================================================================
# Sin instalar nada. Analiza rutas + CONTENIDO + cadenas de flujo + rúbrica
# ponderada + confianza + preguntas orales según huecos.
#
# Uso:
#   ./auditar_proyecto_topicosmw.sh /ruta/proyecto
#   ./auditar_proyecto_topicosmw.sh /ruta/entregas --batch
#   ./auditar_proyecto_topicosmw.sh /ruta/proyecto -o informe.txt
#   ./auditar_proyecto_topicosmw.sh /ruta/proyecto --profundo   # más grep/snippets
# =============================================================================

set -euo pipefail

usage() {
  cat <<'U'
Uso:
  auditar_proyecto_topicosmw.sh <ruta> [--batch] [-o FILE] [--profundo]

  --batch     Subcarpetas que parezcan proyecto
  -o FILE     Guardar informe
  --profundo  Más evidencia (snippets y cadenas)
  -h          Ayuda

El script no ejecuta la app ni llama IA externas.
U
}

BATCH=0
PROFUNDO=0
OUT=""
RUTA=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --batch) BATCH=1; shift ;;
    --profundo) PROFUNDO=1; shift ;;
    -o) OUT="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "Opción desconocida: $1" >&2; usage >&2; exit 2 ;;
    *) [[ -z "$RUTA" ]] && RUTA=$1 || { echo "Sobran argumentos" >&2; exit 2; }; shift ;;
  esac
done
[[ -n "$RUTA" ]] || { usage >&2; exit 2; }
RUTA=$(cd "$RUTA" 2>/dev/null && pwd) || { echo "No existe: $RUTA" >&2; exit 2; }

# ---------- utilidades ----------
find_proj() {
  local root=$1; shift
  find "$root" \
    \( -name .git -o -name build -o -name .dart_tool -o -name __pycache__ \
       -o -name .idea -o -name node_modules -o -name .venv -o -name venv \
       -o -name .gradle -o -name Pods \) -prune -o "$@" -print 2>/dev/null
}

code_files() {
  find_proj "$1" -type f \
    \( -name '*.py' -o -name '*.dart' -o -name '*.yml' -o -name '*.yaml' \
       -o -name '*.md' -o -name '*.org' -o -name '*.html' -o -name '*.js' \
       -o -name '*.json' -o -name '*.conf' -o -name '*.txt' -o -name '*.csv' \
       -o -name 'Dockerfile' -o -name 'docker-compose.yml' -o -name 'compose.yml' \)
}

is_noise() {
  case "$1" in
    *CMakeLists.txt*|*GeneratedPluginRegistrant*|*pubspec.lock*|*package-lock*|*binary*) return 0 ;;
  esac
  return 1
}

# archivos relativos que matchean regex
grep_code() {
  local root=$1 pattern=$2 ext_filter=${3:-}
  local f
  while IFS= read -r f; do
    is_noise "$f" && continue
    if [[ -n "$ext_filter" ]]; then
      [[ "$f" == *.$ext_filter ]] || continue
    fi
    if grep -Iq -E "$pattern" "$f" 2>/dev/null; then
      printf '%s\n' "${f#"$root"/}"
    fi
  done < <(code_files "$root") | head -n 15
}

# snippets archivo:linea:texto
snip() {
  local root=$1 pattern=$2 max=${3:-4} ext_filter=${4:-}
  local f n=0
  while IFS= read -r f; do
    is_noise "$f" && continue
    if [[ -n "$ext_filter" ]]; then
      [[ "$f" == *.$ext_filter ]] || continue
    fi
    local hits
    hits=$(grep -In -E "$pattern" "$f" 2>/dev/null | head -n 3 || true)
    [[ -z "$hits" ]] && continue
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      # acotar longitud
      line=${line:0:160}
      printf '%s:%s\n' "${f#"$root"/}" "$line"
      n=$((n+1))
      [[ $n -ge $max ]] && return 0
    done <<< "$hits"
  done < <(code_files "$root")
}

rel_list() { local root=$1; sed "s|^$root/||"; }

parece_proyecto() {
  local d=$1
  [[ -f "$d/manage.py" || -f "$d/pubspec.yaml" || -f "$d/docker-compose.yml" || -f "$d/compose.yml" ]] && return 0
  find "$d" -maxdepth 3 -type f \( -name pubspec.yaml -o -name manage.py -o -name docker-compose.yml \) 2>/dev/null | grep -q .
}

# ¿mismo archivo tiene A y luego B? (cadena débil por co-ocurrencia)
file_has_both() {
  local f=$1 a=$2 b=$3
  grep -Iq -E "$a" "$f" 2>/dev/null && grep -Iq -E "$b" "$f" 2>/dev/null
}

# ---------- informe ----------
OK=0; PARCIAL=0; AUSENTE=0; ALERTA=0
SCORE_P1=0; MAX_P1=12
SCORE_P2=0; MAX_P2=9
SCORE_P3=0; MAX_P3=12
SCORE_PAT=0; MAX_PAT=12
CHECKS=""; ANALISIS=""; ORAL=""; FLUJOS=""

add_check() {
  # estado bloque titulo detalle [evid] [pts_eje] [pts] [confianza]
  local estado=$1 bloque=$2 titulo=$3 detalle=$4
  local evid=${5:-} eje=${6:-} pts=${7:-0} conf=${8:-media}
  case "$estado" in
    ok) OK=$((OK+1)); m="[OK]" ;;
    parcial) PARCIAL=$((PARCIAL+1)); m="[~]" ;;
    ausente) AUSENTE=$((AUSENTE+1)); m="[ ]" ;;
    alerta) ALERTA=$((ALERTA+1)); m="[!]" ;;
    *) m="[?]" ;;
  esac
  if [[ -n "$eje" && "$pts" -gt 0 ]]; then
    case "$eje" in
      P1) SCORE_P1=$((SCORE_P1+pts)) ;;
      P2) SCORE_P2=$((SCORE_P2+pts)) ;;
      P3) SCORE_P3=$((SCORE_P3+pts)) ;;
      PAT) SCORE_PAT=$((SCORE_PAT+pts)) ;;
    esac
  fi
  CHECKS+="### ${bloque}"$'\n'
  CHECKS+="- ${m} **${titulo}** — ${estado} · confianza: ${conf}"$'\n'
  CHECKS+="  - ${detalle}"$'\n'
  if [[ -n "$evid" ]]; then
    while IFS= read -r line; do
      [[ -z "$line" ]] && continue
      CHECKS+="  - evidencia: \`${line}\`"$'\n'
    done <<< "$evid"
  fi
  CHECKS+=$'\n'
}

add_a() { ANALISIS+="$1"$'\n'; }
add_f() { FLUJOS+="$1"$'\n'; }
add_o() { ORAL+="$1"$'\n'; }

ask_gap() {
  # si estado ausente/alerta/parcial grave → pregunta oral
  local estado=$1 pregunta=$2
  case "$estado" in
    ausente|alerta) add_o "- $pregunta" ;;
    parcial) [[ $PROFUNDO -eq 1 ]] && add_o "- (parcial) $pregunta" ;;
  esac
}

auditar_uno() {
  local root=$1
  OK=0; PARCIAL=0; AUSENTE=0; ALERTA=0
  SCORE_P1=0; SCORE_P2=0; SCORE_P3=0; SCORE_PAT=0
  CHECKS=""; ANALISIS=""; ORAL=""; FLUJOS=""

  local joblibs manage pubs compose docks workflows
  joblibs=$(find_proj "$root" -type f -name '*.joblib' | rel_list "$root" | head -n 10)
  manage=$(find_proj "$root" -type f -name manage.py | rel_list "$root" | head -n 3)
  pubs=$(find_proj "$root" -type f -name pubspec.yaml | rel_list "$root" | head -n 5)
  compose=$(find_proj "$root" -type f \( -iname docker-compose.yml -o -iname compose.yml \) | rel_list "$root" | head -n 4)
  docks=$(find_proj "$root" -type f -iname Dockerfile | rel_list "$root" | head -n 8)
  workflows=""
  [[ -d "$root/.github/workflows" ]] && \
    workflows=$(find "$root/.github/workflows" -type f \( -name '*.yml' -o -name '*.yaml' \) 2>/dev/null | rel_list "$root" | head -n 8 || true)

  local load_py predict_py dump_py fit_py reglas_py
  load_py=$(grep_code "$root" 'joblib\.load' py)
  predict_py=$(grep_code "$root" '\.predict\(|predict_proba' py)
  dump_py=$(grep_code "$root" 'joblib\.dump' py)
  fit_py=$(grep_code "$root" '\.fit\(|train_test_split|Pipeline\(' py)
  reglas_py=$(grep_code "$root" 'corregido|aplicar_regla|es_posible|descart' py)

  # ===== CADENA DE FLUJO P1 =====
  add_f "## Cadenas de flujo detectadas"
  add_f ""

  local chain_files="" chain_score=0
  local f
  while IFS= read -r f; do
    [[ -z "$f" || "$f" != *.py ]] && continue
    local abs="$root/$f"
    local bits=0
    grep -Iq -E 'joblib\.load' "$abs" 2>/dev/null && bits=$((bits+1))
    grep -Iq -E '\.predict\(|predict_proba' "$abs" 2>/dev/null && bits=$((bits+1))
    grep -Iq -E 'corregido|aplicar_regla|es_posible|reglas' "$abs" 2>/dev/null && bits=$((bits+1))
    grep -Iq -E 'jsonify|JsonResponse|JSONResponse|return \{|"medio"' "$abs" 2>/dev/null && bits=$((bits+1))
    if [[ $bits -ge 3 ]]; then
      chain_files+="$f ($bits/4: load/predict/reglas/json)"$'\n'
      [[ $bits -gt $chain_score ]] && chain_score=$bits
    fi
  done < <(grep_code "$root" 'joblib\.load|\.predict\(' py)

  if [[ $chain_score -ge 4 ]]; then
    add_f "- **Recomendador completo en un módulo:** load → predict → reglas → JSON"
    add_check ok "Flujo P1" "Cadena load→predict→reglas→respuesta" \
      "Al menos un .py concentra el circuito del recomendador." "$chain_files" P1 3 alta
  elif [[ $chain_score -eq 3 ]]; then
    add_f "- **Recomendador casi completo** (3/4 eslabones en un archivo; el resto puede estar importado)."
    add_check parcial "Flujo P1" "Cadena casi completa" \
      "Falta un eslabón explícito en el mismo módulo (o está repartido)." "$chain_files" P1 2 media
  elif [[ -n "$load_py" && -n "$predict_py" ]]; then
    add_f "- Hay load y predict, pero reglas/JSON no aparecen juntos (flujo repartido o incompleto)."
    add_check parcial "Flujo P1" "load+predict sin cierre claro" \
      "Revise si las reglas y el JSON están en otro archivo importado." \
      "$(printf '%s\n%s' "$load_py" "$predict_py")" P1 1 media
  else
    add_f "- No se reconstruyó la cadena del recomendador."
    add_check ausente "Flujo P1" "Cadena del recomendador" \
      "No hay evidencia de load→predict→reglas→JSON." "" P1 0 alta
  fi
  ask_gap "$([[ $chain_score -ge 3 ]] && echo ok || echo ausente)" \
    "Muestre en el código dónde se carga el .joblib, se predice, se aplican reglas y se arma el JSON."

  # joblib huérfano: archivo existe pero nadie hace load
  if [[ -n "$joblibs" && -z "$load_py" ]]; then
    add_check alerta "Flujo P1" ".joblib sin joblib.load" \
      "Hay modelo en disco pero ningún load en Python: posible entrega incompleta o path distinto." "$joblibs" P1 0 alta
    ask_gap alerta "¿Este .joblib se carga en runtime o solo lo copiaron a la carpeta?"
  fi

  # entrenamiento con métrica
  local metric_py
  metric_py=$(grep_code "$root" 'classification_report|score\(|accuracy|train_test_split' py)
  if [[ -n "$dump_py" && -n "$fit_py" ]]; then
    if [[ -n "$metric_py" ]]; then
      add_check ok "Proyecto 1 — entrenamiento" "fit + dump + métrica" \
        "Hay entrenamiento reproducible con alguna métrica/evaluación." \
        "$(snip "$root" 'joblib\.dump|\.fit\(|classification_report|train_test_split' 4 py)" P1 2 alta
    else
      add_check parcial "Proyecto 1 — entrenamiento" "fit+dump sin métrica visible" \
        "Entrenan y guardan, pero no se vio evaluación (report/score/split)." \
        "$(printf '%s\n%s' "$fit_py" "$dump_py")" P1 1 media
    fi
  elif [[ -n "$joblibs" ]]; then
    add_check parcial "Proyecto 1 — entrenamiento" "Modelo sin script de entrenamiento" \
      "Hay .joblib pero no fit/dump: ¿lo regeneran?" "$joblibs" P1 0 media
    ask_gap parcial "¿Cómo regeneran el .joblib desde cero en una máquina limpia?"
  else
    add_check ausente "Proyecto 1 — entrenamiento" "Sin entrenamiento" \
      "No hay fit/dump ni .joblib." "" P1 0 alta
  fi

  # reglas
  local reglas_file
  reglas_file=$(find_proj "$root" -type f -iname 'reglas.py' | rel_list "$root" | head -n 3)
  if [[ -n "$reglas_file" && -n "$reglas_py" ]]; then
    add_check ok "Proyecto 1 — reglas" "Reglas aplicadas" \
      "Módulo de reglas + uso en predicción/filtrado." \
      "$(printf '%s\n%s' "$reglas_file" "$(snip "$root" 'es_posible|corregido|descart' 3 py)")" P1 2 alta
  elif [[ -n "$reglas_py" ]]; then
    add_check parcial "Proyecto 1 — reglas" "Lógica de corrección dispersa" \
      "Hay corrección, pero no un reglas.py claro." "$(snip "$root" 'corregido|es_posible' 3 py)" P1 1 media
  else
    add_check ausente "Proyecto 1 — reglas" "Sin reglas" \
      "El modelo decidiría solo; la rúbrica pide corrección por reglas." "" P1 0 alta
    ask_gap ausente "Muestre un caso donde las reglas cambien la sugerencia del modelo."
  fi

  # backend
  if [[ -n "$manage" ]]; then
    add_check ok "Proyecto 1 — backend" "Django" "manage.py presente." "$manage" P1 1 alta
  else
    local flask
    flask=$(grep_code "$root" 'Flask\(|from flask import|FastAPI\(' py)
    if [[ -n "$flask" ]]; then
      add_check parcial "Proyecto 1 — backend" "Flask/FastAPI" \
        "No es Django; válido si el contrato API del curso se cumple." "$flask" P1 1 media
    else
      add_check ausente "Proyecto 1 — backend" "Sin API Python" \
        "No se detectó backend." "" P1 0 alta
    fi
  fi

  # contrato JSON
  local campos=0 campos_txt="" c
  for c in confianza corregido medio folio intencion respuesta; do
    if grep_code "$root" "[\"']$c[\"']" | grep -q .; then
      campos=$((campos+1)); campos_txt+="$c"$'\n'
    fi
  done
  if [[ $campos -ge 4 ]]; then
    add_check ok "Proyecto 1 — contrato" "Campos JSON ricos" \
      "Varios campos de la rúbrica aparecen en código." "$campos_txt" P1 2 alta
  elif [[ $campos -ge 2 ]]; then
    add_check parcial "Proyecto 1 — contrato" "JSON parcial" \
      "Solo algunos campos; puede faltar confianza/corregido/folio." "$campos_txt" P1 1 media
    ask_gap parcial "¿Qué JSON exacto devuelve recomendar/pedido al cliente?"
  else
    add_check ausente "Proyecto 1 — contrato" "JSON del dominio" \
      "Casi no hay campos del enunciado." "" P1 0 alta
  fi

  # cliente Flutter / HTTP / pantallas
  if [[ -n "$pubs" ]]; then
    add_check ok "Proyecto 1 — cliente" "Flutter" "pubspec.yaml encontrado." "$pubs" P1 1 alta
    local http_dart
    http_dart=$(grep_code "$root" 'package:http|http\.(get|post)|Uri\.parse' dart)
    if [[ -n "$http_dart" ]]; then
      add_check ok "Proyecto 1 — cliente" "HTTP desde Dart" \
        "El cliente consume API." "$http_dart" P1 1 alta
    else
      add_check parcial "Proyecto 1 — cliente" "Flutter sin HTTP claro" \
        "Sin package:http / post visible." "" P1 0 media
    fi

    # pantallas clave
    local ui_bits=0 ui_txt=""
    grep_code "$root" 'ListView|GridView|productos|Producto' dart | grep -q . && { ui_bits=$((ui_bits+1)); ui_txt+="lista/productos"$'\n'; }
    grep_code "$root" 'TextFormField|Form\(|TextEditingController' dart | grep -q . && { ui_bits=$((ui_bits+1)); ui_txt+="formulario"$'\n'; }
    grep_code "$root" 'folio|confianza|corregido|medio' dart | grep -q . && { ui_bits=$((ui_bits+1)); ui_txt+="muestra resultado/folio"$'\n'; }
    grep_code "$root" 'Chat|mensaje|asistente|TextField' dart | grep -q . && { ui_bits=$((ui_bits+1)); ui_txt+="chat/texto"$'\n'; }
    if [[ $ui_bits -ge 3 ]]; then
      add_check ok "Proyecto 1/2 — UI" "Pantallas del flujo" \
        "Hay varias piezas de UI del enunciado." "$ui_txt" P1 1 media
    elif [[ $ui_bits -ge 1 ]]; then
      add_check parcial "Proyecto 1/2 — UI" "UI incompleta" \
        "Faltan pantallas (lista, form, resultado, chat)." "$ui_txt" P1 0 media
    else
      add_check ausente "Proyecto 1/2 — UI" "Sin pantallas del dominio" \
        "Flutter genérico o sin formularios/listas del curso." "" P1 0 media
    fi

    local bad_dart
    bad_dart=$(grep_code "$root" 'import .*joblib|Joblib\.|loadSync\(.*joblib|rootBundle.*joblib|File\(.*\.joblib' dart)
    if [[ -n "$bad_dart" ]]; then
      add_check alerta "Arquitectura" "Flutter carga el modelo" \
        "Rompe el desacoplamiento del semestre." "$bad_dart" P1 0 alta
      ask_gap alerta "¿Por qué el .joblib no debe ir en el apk?"
    else
      local embedded=""
      local pub fr
      while IFS= read -r pub; do
        [[ -z "$pub" ]] && continue
        fr=$(dirname "$root/$pub")
        embedded+=$(find "$fr" -type f -name '*.joblib' 2>/dev/null | rel_list "$root" | head -n 3 || true)
        embedded+=$'\n'
      done <<< "$pubs"
      if [[ -n "${embedded//[$' \n']/}" ]]; then
        add_check alerta "Arquitectura" ".joblib bajo Flutter" \
          "Archivo de modelo dentro del cliente." "$embedded" P1 0 alta
      else
        add_check ok "Arquitectura" "Modelo fuera del cliente" \
          "No hay .joblib en el árbol Flutter." "" P1 1 alta
      fi
    fi
  else
    local html
    html=$(grep_code "$root" 'fetch\(|XMLHttpRequest' html)
    if [[ -n "$html" ]]; then
      add_check parcial "Proyecto 1 — cliente" "HTML+fetch" \
        "Válido en demo; proyectos piden Flutter." "$html" P1 1 baja
    else
      add_check ausente "Proyecto 1 — cliente" "Sin cliente" \
        "No hay Flutter ni HTML con fetch." "" P1 0 alta
    fi
  fi

  # ===== P2 asistente =====
  local asis_int asis_ep asis_datos asis_train
  asis_int=$(grep_code "$root" 'intencion|rastreo_folio|pregunta_medios|modelo_asistente|TfidfVectorizer')
  asis_ep=$(grep_code "$root" 'asistente/|def asistente|ChatComprador|/chat')
  asis_datos=$(grep_code "$root" 'buscar_pedido|listar_productos|Pedido\.objects|sacar_folio')
  asis_train=$(grep_code "$root" 'preguntas_comprador|entrenar_asistente' )

  local p2_chain=0
  [[ -n "$asis_int" ]] && p2_chain=$((p2_chain+1))
  [[ -n "$asis_ep" ]] && p2_chain=$((p2_chain+1))
  [[ -n "$asis_datos" ]] && p2_chain=$((p2_chain+1))

  if [[ $p2_chain -eq 3 ]]; then
    add_f "- **Asistente:** intención + endpoint/chat + anclaje a datos."
    add_check ok "Flujo P2" "Cadena intención→API→datos" \
      "El asistente no es solo texto fijo." \
      "$(printf '%s\n%s\n%s' "$asis_int" "$asis_ep" "$asis_datos" | sed '/^$/d' | head -n 10)" P2 3 alta
  elif [[ $p2_chain -ge 1 ]]; then
    add_f "- **Asistente parcial** ($p2_chain/3 eslabones)."
    add_check parcial "Flujo P2" "Asistente incompleto" \
      "Faltan intenciones, endpoint o consulta a datos." \
      "$(printf '%s\n%s\n%s' "$asis_int" "$asis_ep" "$asis_datos" | sed '/^$/d' | head -n 8)" P2 1 media
    ask_gap parcial "¿El bot inventa el medio o remite al recomendador/API?"
  else
    add_f "- Sin cadena de asistente."
    add_check ausente "Flujo P2" "Asistente del comprador" \
      "No hay P2." "" P2 0 alta
    ask_gap ausente "Explique la diferencia entre recomendador de medios y asistente de intenciones."
  fi

  if [[ -n "$asis_train" || ( -n "$dump_py" && -n "$(grep_code "$root" 'TfidfVectorizer|LogisticRegression' py)" ) ]]; then
    add_check ok "Proyecto 2 — entrenamiento" "Dataset/entrenamiento de intenciones" \
      "Hay rastro de entrenar el asistente." "$(printf '%s\n' "$asis_train" | head -n 5)" P2 2 alta
  elif [[ $p2_chain -ge 1 ]]; then
    add_check parcial "Proyecto 2 — entrenamiento" "Asistente sin dataset visible" \
      "Hay código de asistente; falta CSV/script de intenciones." "" P2 0 media
  fi

  # ¿remite al recomendador?
  local remite
  remite=$(snip "$root" 'no invento el medio|recomendador|usa la pantalla de recomendar' 3)
  if [[ -n "$remite" ]]; then
    add_check ok "Proyecto 2 — diseño" "No usurpa al recomendador" \
      "El asistente distingue su rol del modelo de medios." "$remite" P2 2 alta
  elif [[ $p2_chain -ge 2 ]]; then
    add_check parcial "Proyecto 2 — diseño" "Roles poco claros" \
      "No se vio texto/código que impida al bot inventar el medio." "" P2 0 media
    ask_gap parcial "Si preguntan '¿por qué camioneta?', ¿qué responde el bot y qué hace el .joblib de medios?"
  fi

  local openai
  openai=$(grep_code "$root" 'api\.openai\.com|OpenAI\(|gemini-api|anthropic|GROQ_API_KEY')
  if [[ -n "$openai" && -z "$joblibs" ]]; then
    add_check alerta "Proyecto 2" "Chat comercial sin modelo propio" \
      "No cubre el entrenamiento pedido." "$openai" P2 0 alta
  elif [[ -n "$openai" ]]; then
    add_check parcial "Proyecto 2" "API comercial como apoyo" \
      "Verificar que el núcleo siga siendo el .joblib propio." "$openai" P2 1 baja
  fi

  # RAG
  local rag
  rag=$(grep_code "$root" '\bRAG\b|corpus|chunk|embedding|recuperaci[oó]n')
  if [[ -n "$rag" ]]; then
    add_check ok "Actividades" "Corpus/RAG" "Hay material de recuperación." "$(printf '%s\n' "$rag" | head -n 5)" P2 1 media
  else
    add_check ausente "Actividades" "Corpus/RAG" "Sin indicios (puede ser otra entrega)." "" P2 0 baja
  fi

  # ===== P3 =====
  if [[ -n "$compose" ]]; then
    add_check ok "Proyecto 3" "Docker Compose" "Orquestación presente." "$compose" P3 2 alta
  else
    add_check ausente "Proyecto 3" "Docker Compose" "Sin compose." "" P3 0 media
  fi
  if [[ -n "$docks" ]]; then
    add_check ok "Proyecto 3" "Dockerfile(s)" "Hay imágenes." "$docks" P3 1 alta
  else
    add_check ausente "Proyecto 3" "Dockerfile" "Sin Dockerfile." "" P3 0 media
  fi

  local gw_conf gw_code internas
  gw_conf=$(find_proj "$root" -type f -name 'nginx.conf' | rel_list "$root" | head -n 3)
  gw_code=$(grep_code "$root" 'proxy_pass|upstream ')
  internas=$(grep_code "$root" 'pedidos:800|recomendar:800|:8001|:8002' dart)
  if [[ -n "$gw_conf" || -n "$gw_code" ]]; then
    if [[ -n "$internas" ]]; then
      add_check alerta "Proyecto 3" "Cliente bypasea el gateway" \
        "Dart apunta a puertos/servicios internos." "$internas" P3 0 alta
      ask_gap alerta "¿Qué URL debe usar Flutter en web vs emulador vs Compose?"
    else
      add_check ok "Proyecto 3" "Gateway sin bypass" \
        "Hay borde HTTP y el cliente no llama internos." \
        "$(printf '%s\n%s' "$gw_conf" "$gw_code" | sed '/^$/d' | head -n 6)" P3 2 alta
    fi
  else
    add_check ausente "Proyecto 3" "Gateway" "Sin nginx/gateway (justificar monolito)." "" P3 0 media
  fi

  # separación microservicios
  local pedidos_dir recom_dir
  pedidos_dir=$(find "$root" -maxdepth 2 -type d -iname 'pedidos' 2>/dev/null | head -n 1 || true)
  recom_dir=$(find "$root" -maxdepth 2 -type d -iname 'recomendar' 2>/dev/null | head -n 1 || true)
  if [[ -n "$pedidos_dir" && -n "$recom_dir" ]]; then
    local p_job r_job
    p_job=$(find "$pedidos_dir" -name '*.joblib' 2>/dev/null | head -n 1 || true)
    r_job=$(find "$recom_dir" -name '*.joblib' 2>/dev/null | head -n 1 || true)
    if [[ -z "$p_job" && -n "$r_job" ]]; then
      add_check ok "Proyecto 3" "Separación Pedidos/Recomendar" \
        "El .joblib vive en recomendar, no en pedidos." "" P3 2 alta
      add_f "- **Microservicios:** Pedidos orquesta; Recomendar posee el modelo."
    else
      add_check parcial "Proyecto 3" "Límites de servicio difusos" \
        "Revisar quién carga el modelo." "" P3 1 media
    fi
  fi

  if [[ -n "$pubs" ]]; then
    local fr dest="" d
    fr=$(dirname "$root/$(echo "$pubs" | head -n1)")
    for d in android web linux windows macos ios; do [[ -d "$fr/$d" ]] && dest+="$d"$'\n'; done
    if echo "$dest" | grep -qx android && echo "$dest" | grep -qx web; then
      add_check ok "Proyecto 3" "Web + Android" "Destinos para la demo P3." "$dest" P3 2 alta
    elif [[ -n "$dest" ]]; then
      add_check parcial "Proyecto 3" "Destinos incompletos" "Falta web o android." "$dest" P3 1 media
    fi
  fi

  if [[ -n "$workflows" ]]; then
    local wf_build
    wf_build=$(grep_code "$root" 'flutter build (web|apk|linux|windows)|docker build|upload-artifact')
    if [[ -n "$wf_build" ]]; then
      add_check ok "Proyecto 3" "CI construye artefactos" \
        "Actions no es decorativo." "$(printf '%s\n%s' "$workflows" "$wf_build" | sed '/^$/d' | head -n 8)" P3 2 alta
    else
      add_check parcial "Proyecto 3" "Workflow sin build" "Hay YAML; no se vio build." "$workflows" P3 1 baja
    fi
  else
    add_check ausente "Proyecto 3" "GitHub Actions" "Sin CI." "" P3 0 baja
  fi

  # ===== PATRONES (adecuación) =====
  add_a "## Patrones: ¿adecuados al problema?"
  add_a ""
  add_a "| Patrón | ¿Qué problema del curso resuelve? | Evidencia buscada |"
  add_a "|--------|-----------------------------------|-------------------|"
  add_a "| Strategy | Alternativas de medio / reglas | módulos/funciones intercambiables, reglas |"
  add_a "| Adapter | JSON ajeno → dominio | mapeo route_hint/sugerencia |"
  add_a "| Repository | Acceso a pedidos/productos | ORM / capa de datos |"
  add_a "| Gateway | Un borde web+móvil | nginx proxy_pass |"
  add_a "| Facade | Orquestar confirmación | crear_pedido / pedidos→recomendar |"
  add_a ""

  local strat adapt repo gw facade
  strat=$(snip "$root" 'Strategy\b|MedioDeEntrega|aplicar_reglas|es_posible\(' 4)
  adapt=$(snip "$root" 'Adapter\b|route_hint|normalizar_|adaptar_|sugerencia\.get' 4)
  repo=$(snip "$root" 'Repository\b|objects\.(filter|create|get)|Session\.query' 4 py)
  gw=$(snip "$root" 'proxy_pass|upstream |gateway' 4)
  facade=$(snip "$root" 'Facade\b|crear_pedido|orquest|forward|requests\.(post|get)' 4 py)

  # Strategy adecuado si hay reglas O varias ramas de medio
  if printf '%s\n' "$strat" | grep -Eq '\.(py|dart):'; then
    add_check ok "Patrones" "Strategy (adecuado)" \
      "Hay variación de comportamiento en código (medios/reglas)." "$strat" PAT 3 alta
  elif [[ -n "$strat" ]]; then
    add_check parcial "Patrones" "Strategy solo nominal" \
      "Mencionado sin estructura clara." "$strat" PAT 1 baja
    ask_gap parcial "Señale el archivo donde cambiaría el algoritmo de recomendación."
  else
    add_check ausente "Patrones" "Strategy" "Sin alternativas de algoritmo." "" PAT 0 media
  fi

  if printf '%s\n' "$adapt" | grep -Eq '\.(py|dart):'; then
    add_check ok "Patrones" "Adapter (adecuado)" \
      "Hay traducción/mapeo al lenguaje del dominio." "$adapt" PAT 3 alta
  elif [[ -n "$adapt" ]]; then
    add_check parcial "Patrones" "Adapter nominal" "Poca evidencia estructural." "$adapt" PAT 1 baja
  else
    add_check ausente "Patrones" "Adapter" \
      "Sin mapeo explícito (a veces está implícito en pedidos)." "" PAT 0 media
  fi

  if [[ -n "$repo" ]]; then
    add_check ok "Patrones" "Repository / datos" "Acceso a datos encapsulado." "$repo" PAT 2 alta
  else
    add_check ausente "Patrones" "Repository" "Sin ORM/repositorio (¿solo memoria/JSON?)." "" PAT 0 baja
  fi

  if [[ -n "$gw" ]]; then
    add_check ok "Patrones" "Gateway" "Borde HTTP presente." "$gw" PAT 2 alta
  else
    add_check ausente "Patrones" "Gateway" "Sin gateway." "" PAT 0 media
  fi

  if printf '%s\n' "$facade" | grep -Eq 'pedidos/.+\.py:|crear_pedido|requests\.post'; then
    add_check ok "Patrones" "Orquestación (Facade-like)" \
      "Un módulo coordina el trámite hacia otro servicio/modelo." "$facade" PAT 2 media
  fi

  local informe_pat
  informe_pat=$(find_proj "$root" -type f \( -iname '*patron*' -o -iname '*pattern*' -o -iname '*analisis*' -o -iname '*diseno*' -o -iname '*diseño*' \) | rel_list "$root" | head -n 8)
  if [[ -n "$informe_pat" ]]; then
    add_check ok "Patrones" "Documento de análisis" \
      "Hay entregable escrito; verifique citas a archivos reales." "$informe_pat" PAT 2 alta
  else
    add_check ausente "Patrones" "Informe escrito" \
      "La rúbrica pide análisis web+móvil anclado al código." "" PAT 0 alta
    ask_gap ausente "Nombre un patrón, el archivo donde está y el problema que evita."
  fi

  # higiene
  if [[ -d "$root/.git" ]]; then
    add_check ok "Higiene" "Git" "Hay .git." "" "" 0 alta
  else
    add_check parcial "Higiene" "Git" "Sin .git aquí." "" "" 0 baja
  fi
  local readme
  readme=$(find_proj "$root" -type f -iname 'README.md' | head -n 1 || true)
  if [[ -n "$readme" ]]; then
    if grep -Iq -E 'flutter run|docker compose|manage.py|pub get|API_BASE' "$readme" 2>/dev/null; then
      add_check ok "Higiene" "README ejecutable" "Instrucciones de arranque." "${readme#"$root"/}" "" 0 alta
    else
      add_check parcial "Higiene" "README débil" "Sin pasos claros de ejecución." "${readme#"$root"/}" "" 0 media
    fi
  else
    add_check ausente "Higiene" "README" "Ausente." "" "" 0 media
  fi

  local secrets="" 
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    grep -qiE '(SECRET|PASSWORD|TOKEN|API_KEY|PRIVATE)[[:space:]]*=' "$f" 2>/dev/null && \
      secrets+="${f#"$root"/}"$'\n'
  done < <(find_proj "$root" -type f \( -name .env -o -name key.properties -o -name credentials.json \))
  if [[ -n "$secrets" ]]; then
    add_check alerta "Higiene" "Secretos potenciales" "No deben ir al remoto." "$secrets" "" 0 alta
  else
    add_check ok "Higiene" "Sin secretos evidentes" "OK en archivos típicos." "" "" 0 media
  fi

  # ===== SCORE / NIVEL =====
  # cap scores to max
  [[ $SCORE_P1 -gt $MAX_P1 ]] && SCORE_P1=$MAX_P1
  [[ $SCORE_P2 -gt $MAX_P2 ]] && SCORE_P2=$MAX_P2
  [[ $SCORE_P3 -gt $MAX_P3 ]] && SCORE_P3=$MAX_P3
  [[ $SCORE_PAT -gt $MAX_PAT ]] && SCORE_PAT=$MAX_PAT
  local total=$((SCORE_P1+SCORE_P2+SCORE_P3+SCORE_PAT))
  local maxt=$((MAX_P1+MAX_P2+MAX_P3+MAX_PAT))
  local pct=0
  [[ $maxt -gt 0 ]] && pct=$((100*total/maxt))

  local nivel
  if [[ $SCORE_P3 -ge 8 && $SCORE_P2 -ge 5 && $SCORE_P1 -ge 8 ]]; then
    nivel="Proyecto 3 (integración) — revisar demo oral"
  elif [[ $SCORE_P2 -ge 5 && $SCORE_P1 -ge 7 ]]; then
    nivel="Proyecto 2 sobre base de P1"
  elif [[ $SCORE_P1 -ge 7 ]]; then
    nivel="Proyecto 1 sólido / casi cerrado"
  elif [[ $SCORE_P1 -ge 4 ]]; then
    nivel="Proyecto 1 a medias"
  else
    nivel="Por debajo de lo mínimo del semestre"
  fi

  add_a "## Rúbrica ponderada (heurística)"
  add_a ""
  add_a "| Eje | Puntos | Máx | Lectura |"
  add_a "|-----|--------|-----|---------|"
  add_a "| P1 recomendador+API+cliente+flujo | $SCORE_P1 | $MAX_P1 | datos→joblib→reglas→JSON→UI |"
  add_a "| P2 asistente | $SCORE_P2 | $MAX_P2 | intención+endpoint+datos; no usurpa medios |"
  add_a "| P3 integración | $SCORE_P3 | $MAX_P3 | compose/gateway/web+móvil/CI |"
  add_a "| Patrones adecuados | $SCORE_PAT | $MAX_PAT | evidencia en código + informe |"
  add_a "| **Total** | **$total** | **$maxt** | ~${pct}% |"
  add_a ""
  add_a "**Nivel estimado:** $nivel"
  add_a ""
  add_a "No es calificación final: no ejecuta la app ni valida oralmente."
  add_a ""

  {
    echo "# Auditoría analítica — TopicosMW"
    echo ""
    echo "- **Ruta:** \`$root\`"
    echo "- **Fecha:** $(date '+%Y-%m-%dT%H:%M:%S')"
    echo "- **Conteo:** ok=$OK · parcial=$PARCIAL · ausente=$AUSENTE · alerta=$ALERTA"
    echo "- **Score:** ${total}/${maxt} (~${pct}%)"
    echo "- **Nivel estimado:** $nivel"
    echo ""
    printf '%s\n' "$FLUJOS"
    echo "## Hallazgos"
    echo ""
    printf '%s' "$CHECKS"
    printf '%s\n' "$ANALISIS"
    if [[ -n "$ORAL" ]]; then
      echo "## Preguntas orales sugeridas (según huecos)"
      echo ""
      printf '%s\n' "$ORAL"
      echo ""
    fi
    cat <<'IA'
## Qué puede / no puede la IA

**Sí:** boilerplate, explicar errores, candidatos de patrones, borradores de CI/README, auditorías de indicios.

**No sustituye:** dominio de la matrícula, entrenamiento .joblib/dataset, desacoplamiento real, informe de patrones anclado a archivos, demo oral del flujo.

## Cómo volverse aún más analítico (opciones docentes)

1. Ejecutar humo opcional (`--humo`) si hay compose arriba: curl a /pedidos y /asistente.
2. Comparar contra un repo dorado del profesor (diff de endpoints).
3. Pasar el informe a una IA libre solo como *segundo revisor*, exigiendo verificación humana.
4. Exigir que el alumno adjunte el output de este script en la entrega.
IA
  }
}

# main
TARGETS=()
if [[ $BATCH -eq 1 ]]; then
  for d in "$RUTA"/*; do
    [[ -d "$d" ]] || continue
    parece_proyecto "$d" && TARGETS+=("$d")
  done
  [[ ${#TARGETS[@]} -gt 0 ]] || { echo "Sin subproyectos en $RUTA" >&2; exit 1; }
else
  TARGETS+=("$RUTA")
fi

for proy in "${TARGETS[@]}"; do
  echo "========================================================================"
  informe=$(auditar_uno "$proy")
  printf '%s\n' "$informe"
  if [[ -n "$OUT" ]]; then
    if [[ $BATCH -eq 1 ]]; then
      if [[ -d "$OUT" || "$OUT" == */ ]]; then
        mkdir -p "$OUT"; dest="$OUT/auditoria_$(basename "$proy").txt"
      else
        dest="${OUT}_$(basename "$proy").txt"; mkdir -p "$(dirname "$dest")"
      fi
    else
      dest="$OUT"; mkdir -p "$(dirname "$dest")"
    fi
    printf '%s\n' "$informe" > "$dest"
    echo "[informe escrito: $dest]"; echo
  fi
done
exit 0
