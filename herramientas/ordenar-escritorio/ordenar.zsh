#!/bin/zsh
# Ordena carpetas como el Escritorio o Descargas por marca y por año-mes,
# sin desarmar paquetes de editables. Ver README.md.
#
#   zsh ordenar.zsh plan [--destino DIR] [--marcas ARCHIVO] ORIGEN...
#   zsh ordenar.zsh aplicar PLAN.tsv
#   zsh ordenar.zsh deshacer REGISTRO.tsv
#
# "plan" no mueve nada: escribe la lista de movimientos para revisarla.
# "aplicar" mueve solo las filas marcadas "mover" y guarda un registro.
# "deshacer" devuelve cada archivo a su lugar usando ese registro.

emulate -R zsh
setopt extended_glob null_glob pipe_fail
zmodload zsh/stat zsh/datetime || { print -u2 "Este zsh no tiene zsh/stat"; exit 1 }
typeset -g SCRIPT=${0:a}

for loc in en_US.UTF-8 C.UTF-8 C.utf8; do
  if [[ "$(LC_ALL=$loc locale charmap 2>/dev/null)" == UTF-8 ]]; then
    export LC_ALL=$loc
    break
  fi
done

typeset -g COMB_LO=$'̀' COMB_HI=$'ͯ'   # tildes sueltas (macOS guarda "ñ" como "n" + "~")
typeset -g TAB=$'\t' NL=$'\n'

# Extensiones de editables que suelen vincular imágenes o tipografías por ruta.
# Sueltos no se mueven: podrían perder sus vínculos.
typeset -gA EDITABLE_CON_VINCULOS
for e in indd idml indt ai ait aep aet prproj c4d; do EDITABLE_CON_VINCULOS[$e]=1; done

# Carpetas que macOS muestra como un solo archivo.
typeset -gA PAQUETE_MACOS
for e in app fcpbundle logicx photoslibrary imovielibrary band rtfd lrdata key pages numbers \
         sketch xcodeproj framework bundle plugin pkg; do PAQUETE_MACOS[$e]=1; done

# Descargas a medio bajar.
typeset -gA DESCARGA_INCOMPLETA
for e in crdownload download part partial opdownload; do DESCARGA_INCOMPLETA[$e]=1; done

# Palabras que no sirven para reconocer un proyecto.
typeset -gA RELLENO
for w in v version ver final finales def definitivo definitiva copia copy de del la el los las lo y e \
         o u para por con sin en a al un una the of and for to new nuevo nueva editado edit edited ok \
         img image imagen foto photo dsc dscn mov pic captura screenshot export exportado web print \
         baja alta hd sd rgb cmyk px mb jpg png pdf; do RELLENO[$w]=1; done

die()  { print -u2 -r -- "Error: $*"; exit 1 }
info() { print -r -- "$*" }

# --- Texto ------------------------------------------------------------------

# Deja el texto en minúsculas, sin tildes y con palabras separadas por un espacio.
norm() {
  local s=$1
  s=${s//(#b)([[:lower:]])([[:upper:]])/$match[1] $match[2]}
  s=${s//[${COMB_LO}-${COMB_HI}]/}
  s=${(L)s}
  s=${s//[áàäâã]/a}; s=${s//[éèëê]/e}; s=${s//[íìïî]/i}
  s=${s//[óòöôõ]/o}; s=${s//[úùüû]/u}; s=${s//ñ/n}; s=${s//ç/c}
  s=${s//[^a-z0-9]##/ }
  s=${s## }; s=${s%% }
  REPLY=$s
}

# Palabras originales (con tildes y mayúsculas) de un nombre.
palabras() {
  local s=$1
  s=${s//(#b)([[:lower:]])([[:upper:]])/$match[1] $match[2]}
  s=${s//[^[:alnum:]${COMB_LO}-${COMB_HI}]##/ }
  reply=( ${=s} )
}

# --- Marcas -----------------------------------------------------------------

typeset -gA ALIAS_MARCA    # alias normalizado -> marca
typeset -gA PALABRA_ALIAS  # palabras de alias, para sacarlas del nombre del proyecto
typeset -ga ALIAS_ORDEN    # alias del más largo al más corto

cargar_marcas() {
  local f=$1 linea marca alias a w
  while IFS= read -r linea || [[ -n $linea ]]; do
    linea=${linea%%\#*}
    [[ -n ${linea//[[:space:]]/} ]] || continue
    if [[ $linea == *:* ]]; then
      marca=${linea%%:*}; alias=${linea#*:}
    else
      marca=$linea; alias=
    fi
    marca=${${marca##[[:space:]]#}%%[[:space:]]#}
    [[ -n $marca ]] || continue
    for a in "$marca" ${(s:,:)alias}; do
      norm "$a"
      [[ -n $REPLY ]] || continue
      ALIAS_MARCA[$REPLY]=$marca
      for w in ${=REPLY}; do PALABRA_ALIAS[$w]=1; done
    done
  done < $f
  local -a por_largo
  for a in ${(k)ALIAS_MARCA}; do por_largo+=( "${(l:3::0:)#a}:$a" ); done
  ALIAS_ORDEN=( ${${(@O)por_largo}#*:} )
}

# Devuelve en reply las marcas que aparecen en un nombre (una vez cada una).
marcas_en() {
  local a n
  local -A vistas
  norm "$1"; n=" $REPLY"
  reply=()
  for a in $ALIAS_ORDEN; do
    if [[ $n == *" $a"* && -z ${vistas[${ALIAS_MARCA[$a]}]-} ]]; then
      vistas[${ALIAS_MARCA[$a]}]=1
      reply+=( ${ALIAS_MARCA[$a]} )
    fi
  done
}

# --- Archivos ---------------------------------------------------------------

# Fecha de la última vez que se trabajó en algo. En carpetas, la del archivo
# modificado más recientemente adentro.
fecha_trabajo() {
  local p=$1 ext=${${1:e}:l}
  local -a recientes
  if [[ -d $p && ! -L $p && $ext != app ]]; then
    recientes=( $p/**/*(.Nom[1]) )
    [[ -n ${recientes[1]-} ]] && p=${recientes[1]}
  fi
  local -a t
  if zstat -L -A t +mtime -- $p 2>/dev/null; then REPLY=${t[1]}; else REPLY=0; fi
}

# Qué tipo de carpeta es, solo para mostrarlo en el plan.
tipo_carpeta() {
  local d=$1
  local -a x
  x=( $d/(#i)(links|document\ fonts|fonts)(/N) $d/*/(#i)links(/N) )
  if [[ -n ${x[1]-} ]]; then
    x=( $d/**/*.(#i)(indd|idml|ai)(.N) )
    [[ -n ${x[1]-} ]] && { REPLY="paquete InDesign/Illustrator"; return }
  fi
  x=( $d/**/(#i)\(footage\)(/N) $d/**/*.(#i)aep(.N) )
  [[ -n ${x[1]-} ]] && { REPLY="paquete After Effects"; return }
  x=( $d/**/*.(#i)prproj(.N) )
  [[ -n ${x[1]-} ]] && { REPLY="proyecto Premiere"; return }
  x=( $d/**/*.(#i)(indd|idml|ai|psd|psb|aep|prproj|fig|sketch|afdesign|afphoto|xd|c4d|blend)(.N) )
  [[ -n ${x[1]-} ]] && { REPLY="carpeta con editables"; return }
  REPLY="carpeta"
}

# Clave de proyecto de un archivo suelto: sus dos primeras palabras útiles.
# Deja en CLAVE la versión normalizada y en CLAVE_TXT la que se ve.
clave_proyecto() {
  local nombre=${1:t:r} w i
  local -a orig usadas
  CLAVE= CLAVE_TXT=
  if [[ $nombre == (#i)(captura\ de\ pantalla|screenshot|screen\ shot|grabaci*n\ de\ pantalla|screen\ recording)* ]]; then
    CLAVE="capturas de pantalla"; CLAVE_TXT="Capturas de pantalla"; return
  fi
  palabras "$nombre"; orig=( $reply )
  for (( i = 1; i <= $#orig; i++ )); do
    norm "${orig[i]}"; w=$REPLY
    [[ -z $w || ${#w} -lt 2 || -n ${RELLENO[$w]-} || -n ${PALABRA_ALIAS[$w]-} ]] && continue
    [[ $w == [0-9]## || $w == v[0-9]## || $w == [0-9]##x[0-9]## || $w == *[0-9][0-9][0-9]* ]] && continue
    usadas+=( $i )
    CLAVE+="${CLAVE:+ }$w"
    (( $#usadas == 2 )) && break
  done
  [[ -n $CLAVE ]] || return
  for i in $usadas; do CLAVE_TXT+="${CLAVE_TXT:+ }${orig[i]}"; done
  CLAVE_TXT="${(U)CLAVE_TXT[1]}${CLAVE_TXT[2,-1]}"
}

typeset -gA ASIGNADO
destino_libre() {
  local d=$1 es_dir=$2 base ext n=2 c
  c=$d
  if [[ $es_dir != 1 && -n ${d:t:e} && ${d:t} != .* ]]; then
    base=${d%.*}; ext=.${d:e}
  else
    base=$d; ext=
  fi
  while [[ -e $c || -L $c || -n ${ASIGNADO[$c]-} ]]; do
    c="$base ($n)$ext"; (( n++ ))
  done
  ASIGNADO[$c]=1
  REPLY=$c
}

# --- plan -------------------------------------------------------------------

cmd_plan() {
  local destino=${HOME}/Documents/Archivo marcas_f= o
  local -a origenes
  while (( $# )); do
    case $1 in
      --destino) destino=$2; shift 2 ;;
      --marcas)  marcas_f=$2; shift 2 ;;
      -*) die "opción desconocida: $1" ;;
      *) origenes+=( $1 ); shift ;;
    esac
  done
  (( $#origenes )) || die "falta indicar qué carpeta ordenar (por ejemplo ~/Desktop)"
  destino=${destino:a}
  [[ -n $marcas_f ]] || marcas_f=$destino/marcas.txt
  if [[ -f $marcas_f ]]; then
    cargar_marcas $marcas_f
  else
    info "Aviso: no encontré $marcas_f; todo irá a Personal."
  fi
  for o in $origenes; do
    [[ -d $o ]] || die "no existe la carpeta $o"
    [[ ${o:A} == / || ${o:A} == ${HOME:A} ]] && die "no ordeno la carpeta $o entera; elegí una más específica"
  done

  local -a a_src a_accion a_tipo a_marca a_fecha a_clave a_clavetxt a_motivo
  local src nombre ext tipo marca fecha motivo accion n k
  local -a m
  local -A cuenta
  for o in $origenes; do
    for src in ${o:a}/*(N); do
      nombre=${src:t}; ext=${${nombre:e}:l}
      [[ $nombre == Icon$'\r' ]] && continue
      [[ ${src:A} == ${destino:A} || ${destino:A} == ${src:A}/* ]] && continue
      accion=mover motivo=- marca=- CLAVE= CLAVE_TXT=
      fecha_trabajo $src; fecha=$REPLY

      if [[ $src == *[$TAB$NL]* ]]; then
        accion=dejar tipo=archivo motivo="el nombre tiene tabulaciones o saltos de línea"
      elif [[ -L $src ]]; then
        accion=dejar tipo="acceso directo" motivo="enlace simbólico: moverlo puede romperlo"
      elif [[ -n ${DESCARGA_INCOMPLETA[$ext]-} ]]; then
        accion=dejar tipo=archivo motivo="descarga sin terminar"
      elif [[ -d $src ]]; then
        if [[ -n ${PAQUETE_MACOS[$ext]-} ]]; then
          tipo="paquete macOS"
        else
          tipo_carpeta $src; tipo=$REPLY
        fi
        marcas_en $nombre; m=( $reply )
        if (( $#m == 0 )) && [[ -z ${PAQUETE_MACOS[$ext]-} ]]; then
          cuenta=()
          for n in $src/**/*(N[1,3000]); do
            marcas_en ${n:t}
            for k in $reply; do cuenta[$k]=$(( ${cuenta[$k]:-0} + 1 )); done
          done
          m=( ${(k)cuenta} )
          (( $#m > 1 )) && { accion=revisar; motivo="tiene archivos de varias marcas: ${(j:, :)m}"; m=() }
        fi
        (( $#m > 1 )) && { accion=revisar; motivo="el nombre menciona varias marcas: ${(j:, :)m}"; m=() }
        (( $#m == 1 )) && marca=${m[1]}
      else
        tipo=archivo
        marcas_en $nombre; m=( $reply )
        if (( $#m > 1 )); then
          accion=revisar; motivo="el nombre menciona varias marcas: ${(j:, :)m}"
        else
          (( $#m == 1 )) && marca=${m[1]}
        fi
        if [[ -n ${EDITABLE_CON_VINCULOS[$ext]-} ]]; then
          accion=revisar tipo="editable suelto"
          motivo="puede usar imágenes o tipografías de esta misma carpeta; moverlo solo rompería los vínculos"
        fi
        [[ $accion == mover ]] && clave_proyecto $src
      fi
      a_src+=( $src ); a_accion+=( $accion ); a_tipo+=( $tipo ); a_marca+=( $marca )
      a_fecha+=( $fecha ); a_clave+=( "$CLAVE" ); a_clavetxt+=( "$CLAVE_TXT" ); a_motivo+=( $motivo )
    done
  done

  # Archivos sueltos con la misma marca y la misma clave forman un proyecto.
  # El proyecto va al mes en que se trabajó por última vez; las capturas, a su mes.
  local -A g_cant g_fecha g_txt
  local i g mes
  for (( i = 1; i <= $#a_src; i++ )); do
    [[ ${a_accion[i]} == mover && -n ${a_clave[i]} ]] || continue
    g="${a_marca[i]}|${a_clave[i]}"
    [[ ${a_clave[i]} == "capturas de pantalla" ]] && g+="|$(strftime %Y-%m ${a_fecha[i]})"
    g_cant[$g]=$(( ${g_cant[$g]:-0} + 1 ))
    [[ -z ${g_txt[$g]-} ]] && g_txt[$g]=${a_clavetxt[i]}
    (( a_fecha[i] > ${g_fecha[$g]:-0} )) && g_fecha[$g]=${a_fecha[i]}
  done

  local ts=$(strftime %Y%m%d-%H%M%S $EPOCHSECONDS)
  local reg=$destino/_registro
  mkdir -p $reg || die "no pude crear $reg"
  local plan=$reg/plan-$ts.tsv resumen=$reg/resumen-$ts.txt
  local dest base f es_dir proyecto
  local -A por_destino
  local -a filas paquetes pendientes
  filas=( "accion${TAB}tipo${TAB}marca${TAB}mes${TAB}origen${TAB}destino${TAB}motivo" )
  for (( i = 1; i <= $#a_src; i++ )); do
    f=${a_fecha[i]} proyecto=
    if [[ ${a_accion[i]} == mover && -n ${a_clave[i]} ]]; then
      g="${a_marca[i]}|${a_clave[i]}"
      [[ ${a_clave[i]} == "capturas de pantalla" ]] && g+="|$(strftime %Y-%m ${a_fecha[i]})"
      if (( ${g_cant[$g]} >= 2 )); then
        f=${g_fecha[$g]}; proyecto=${g_txt[$g]}
      fi
    fi
    mes=$(strftime %Y-%m $f)
    if [[ ${a_accion[i]} == mover ]]; then
      if [[ ${a_marca[i]} != - ]]; then
        base="$destino/Marcas/${a_marca[i]}/${mes[1,4]}/$mes"
      else
        base="$destino/Personal/${mes[1,4]}/$mes"
      fi
      [[ -n $proyecto ]] && base+="/$proyecto"
      es_dir=0; [[ -d ${a_src[i]} ]] && es_dir=1
      destino_libre "$base/${a_src[i]:t}" $es_dir; dest=$REPLY
      k=${${dest#$destino/}%%/[0-9][0-9][0-9][0-9]/*}
      por_destino[$k]=$(( ${por_destino[$k]:-0} + 1 ))
      [[ ${a_tipo[i]} == (paquete*|proyecto*|carpeta con editables) ]] && paquetes+=( "${a_src[i]:t}  ->  ${dest#$destino/}  (${a_tipo[i]})" )
    else
      dest=-
      pendientes+=( "[${a_accion[i]}] ${a_src[i]}: ${a_motivo[i]}" )
    fi
    filas+=( "${a_accion[i]}${TAB}${a_tipo[i]}${TAB}${a_marca[i]}${TAB}$mes${TAB}${a_src[i]}${TAB}$dest${TAB}${a_motivo[i]}" )
  done
  print -rl -- $filas > $plan

  {
    print -r -- "Plan del $(strftime '%Y-%m-%d %H:%M' $EPOCHSECONDS) — no se movió nada todavía."
    print -r -- "Destino: $destino"
    print
    print -r -- "Elementos revisados: $#a_src"
    print -r -- "  para mover: ${#${(@M)a_accion:#mover}}"
    print -r -- "  quedan donde están: $(( $#a_accion - ${#${(@M)a_accion:#mover}} ))"
    print
    print -r -- "Adónde va cada cosa:"
    for k in ${(ko)por_destino}; do print -r -- "  $k: ${por_destino[$k]}"; done
    if (( $#paquetes )); then
      print
      print -r -- "Paquetes y carpetas de proyecto (se mueven enteros, sin tocar lo de adentro):"
      print -rl -- "  "${^paquetes}
    fi
    if (( $#pendientes )); then
      print
      print -r -- "Quedan donde están hasta que decidas:"
      print -rl -- "  "${^pendientes}
    fi
    print
    print -r -- "Lista completa: $plan"
    print -r -- "Para moverlos: zsh $SCRIPT aplicar \"$plan\""
  } | tee $resumen
}

# --- aplicar ----------------------------------------------------------------

cmd_aplicar() {
  local plan=$1
  [[ -f $plan ]] || die "no encuentro el plan $plan"
  local reg=${plan:a:h} ts=$(strftime %Y%m%d-%H%M%S $EPOCHSECONDS)
  local deshacer=$reg/deshacer-$ts.tsv
  local accion tipo marca mes origen destino motivo
  local -i ok=0 faltan=0 fallos=0 primera=1
  : > $deshacer || die "no puedo escribir $deshacer"
  while IFS=$TAB read -r accion tipo marca mes origen destino motivo; do
    if (( primera )); then primera=0; continue; fi
    [[ $accion == mover ]] || continue
    if [[ ! -e $origen && ! -L $origen ]]; then
      print -u2 -r -- "No está: $origen"; (( faltan++ )); continue
    fi
    if [[ $destino == - || $destino != /* ]]; then
      print -u2 -r -- "Sin destino válido, lo salteo: $origen"; (( fallos++ )); continue
    fi
    if [[ -d $origen ]]; then destino_libre $destino 1; else destino_libre $destino 0; fi
    destino=$REPLY
    if mkdir -p -- ${destino:h} && mv -- $origen $destino && [[ -e $destino || -L $destino ]]; then
      print -r -- "$destino$TAB$origen" >> $deshacer
      (( ok++ ))
    else
      print -u2 -r -- "No pude mover: $origen"; (( fallos++ ))
    fi
  done < $plan
  info "Movidos: $ok   Ya no estaban: $faltan   Con error: $fallos"
  info "Para deshacer todo: zsh $SCRIPT deshacer \"$deshacer\""
  (( fallos == 0 ))
}

# --- deshacer ---------------------------------------------------------------

cmd_deshacer() {
  local reg=$1
  [[ -f $reg ]] || die "no encuentro el registro $reg"
  local raiz=${reg:a:h:h} linea destino origen d
  local -i i
  local -a lineas
  local -i ok=0 saltados=0
  lineas=( "${(@f)$(<$reg)}" )
  for (( i = $#lineas; i >= 1; i-- )); do
    linea=${lineas[i]}
    [[ -n $linea ]] || continue
    destino=${linea%%$TAB*}; origen=${linea#*$TAB}
    if [[ ( -e $destino || -L $destino ) && ! -e $origen && ! -L $origen ]]; then
      mkdir -p -- ${origen:h} && mv -- $destino $origen && (( ok++ ))
      d=${destino:h}
      while [[ $d == $raiz/* ]]; do rmdir -- $d 2>/dev/null || break; d=${d:h}; done
    else
      print -u2 -r -- "Lo salteo (no está en el archivo o ya hay algo en su lugar original): $destino"
      (( saltados++ ))
    fi
  done
  info "Devueltos a su lugar: $ok   Salteados: $saltados"
}

case ${1-} in
  plan)     shift; cmd_plan "$@" ;;
  aplicar)  shift; cmd_aplicar "$@" ;;
  deshacer) shift; cmd_deshacer "$@" ;;
  *) print -r -- "Uso:
  zsh ${0:t} plan [--destino DIR] [--marcas ARCHIVO] ORIGEN...
  zsh ${0:t} aplicar PLAN.tsv
  zsh ${0:t} deshacer REGISTRO.tsv"; exit 2 ;;
esac
