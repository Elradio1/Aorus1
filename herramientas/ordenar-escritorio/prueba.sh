#!/usr/bin/env bash
# Prueba de ordenar.zsh con un Escritorio y unas Descargas falsos (corre en Linux con zsh).
# Comprueba que el plan no mueve nada, que los paquetes llegan intactos,
# que lo dudoso queda en su lugar y que "deshacer" deja todo como estaba.
set -euo pipefail
AQUI=$(cd "$(dirname "$0")" && pwd)
ORDENAR="$AQUI/ordenar.zsh"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
ESC="$T/Escritorio" DES="$T/Descargas" ARCH="$T/Archivo"
mkdir -p "$ESC" "$DES" "$ARCH"
fallas=0
ok()   { echo "  ok    $1"; }
mal()  { echo "  FALLA $1"; fallas=$((fallas + 1)); }
hay()  { [[ -e "$1" ]] && ok "$2" || mal "$2 (no existe $1)"; }
nohay(){ [[ ! -e "$1" ]] && ok "$2" || mal "$2 (sigue existiendo $1)"; }
f()    { mkdir -p "$(dirname "$1")"; printf '%s\n' "$1" > "$1"; touch -d "$2" "$1"; }

cat > "$ARCH/marcas.txt" <<'EOF'
# Marca: otros nombres
Acme: acme, acm
Globex: globex, glbx
Initech
EOF

# Paquete de InDesign: el nombre no dice la marca, los archivos de adentro sí.
f "$ESC/Catalogo Folder/Catalogo acme.indd"            "2026-10-20 10:00"
f "$ESC/Catalogo Folder/Links/foto 1.jpg"              "2026-10-02 10:00"
f "$ESC/Catalogo Folder/Document fonts/Fuente.otf"     "2026-10-02 10:00"
f "$ESC/Catalogo Folder/Instructions.txt"              "2026-10-20 10:00"
# Collect Files de After Effects con la marca en el nombre.
f "$ESC/Spot Globex/spot.aep"                          "2026-11-15 10:00"
f "$ESC/Spot Globex/(Footage)/clip.mov"                "2026-11-01 10:00"
# Fototeca de macOS: se mueve como un solo archivo.
f "$ESC/Fotos.photoslibrary/database/x.db"             "2025-08-01 10:00"
# Mismo proyecto en tres archivos sueltos, con nombres distintos.
f "$ESC/acme_post_navidad_v1.png"                      "2026-11-28 09:00"
f "$ESC/Acme post navidad FINAL.jpg"                   "2026-12-02 09:00"
f "$ESC/AcmePostNavidad copia.psd"                     "2026-11-30 09:00"
# Tildes como las guarda macOS (n + tilde suelta).
f "$ESC/Campan"$'\xcc\x83'"a Globex verano.pdf"        "2026-09-10 09:00"
f "$DES/globex campaña verano v2.pdf"                  "2026-09-12 09:00"
# Capturas de pantalla de dos meses.
f "$ESC/Captura de pantalla 2026-11-03 a la(s) 10.22.33.png" "2026-11-03 10:22"
f "$ESC/Captura de pantalla 2026-11-04 a la(s) 11.00.00.png" "2026-11-04 11:00"
f "$ESC/Captura de pantalla 2026-12-01 a la(s) 09.00.00.png" "2026-12-01 09:00"
# Editable suelto: tiene que quedarse.
f "$ESC/logo acme.ai"                                  "2026-12-01 09:00"
# Varias marcas en el nombre: tiene que quedarse.
f "$ESC/comparativa acme vs globex.xlsx"               "2026-12-01 09:00"
# Sin marca, sueltos.
f "$DES/factura luz.pdf"                               "2025-12-15 09:00"
f "$DES/presupuesto.pdf"                               "2026-06-01 09:00"
f "$ESC/presupuesto.pdf"                               "2026-06-03 09:00"
# Descarga a medio bajar y enlace simbólico: se quedan.
f "$DES/video.mov.crdownload"                          "2026-12-05 09:00"
ln -s "$DES/factura luz.pdf" "$ESC/atajo factura"
# Ocultos: ni aparecen.
f "$ESC/.DS_Store"                                     "2026-12-05 09:00"
# Carpeta con archivos de dos marcas: se queda para revisar.
f "$ESC/Varios/acme logo.png"                          "2026-12-01 09:00"
f "$ESC/Varios/globex logo.png"                        "2026-12-01 09:00"
# Nombre con corchetes y emoji.
f "$DES/foto [1] initech 🎉.jpg"                       "2026-07-07 09:00"

foto() { (cd "$T" && find Escritorio Descargas -mindepth 1 -printf '%P|%y|%T@|%s\n' | sort; \
          find Escritorio Descargas -type f -exec md5sum {} + | sort -k2); }
antes=$(foto)
paquete_antes=$(cd "$ESC/Catalogo Folder" && find . -printf '%P|%T@|%s\n' | sort)

echo "== plan"
zsh "$ORDENAR" plan --destino "$ARCH" "$ESC" "$DES" > "$T/salida-plan.txt"
cat "$T/salida-plan.txt"
plan=$(ls "$ARCH"/_registro/plan-*.tsv)
[[ "$(foto)" == "$antes" ]] && ok "el plan no movió nada" || mal "el plan cambió archivos"

echo "== aplicar"
zsh "$ORDENAR" aplicar "$plan" | tee "$T/salida-aplicar.txt"
reg=$(ls "$ARCH"/_registro/deshacer-*.tsv)

echo "== comprobaciones"
M="$ARCH/Marcas"
hay "$M/Acme/2026/2026-10/Catalogo Folder/Links/foto 1.jpg"          "paquete InDesign entero en Acme, mes de su último cambio"
paquete_despues=$(cd "$M/Acme/2026/2026-10/Catalogo Folder" && find . -printf '%P|%T@|%s\n' | sort)
[[ "$paquete_antes" == "$paquete_despues" ]] && ok "paquete InDesign idéntico por dentro (nombres, fechas, tamaños)" || mal "el paquete cambió por dentro"
hay "$M/Globex/2026/2026-11/Spot Globex/(Footage)/clip.mov"          "Collect Files de After Effects entero en Globex"
hay "$ARCH/Personal/2025/2025-08/Fotos.photoslibrary/database/x.db"  "fototeca entera en Personal"
hay "$M/Acme/2026/2026-12/Post navidad/acme_post_navidad_v1.png"     "proyecto suelto agrupado (1/3)"
hay "$M/Acme/2026/2026-12/Post navidad/Acme post navidad FINAL.jpg"  "proyecto suelto agrupado (2/3)"
hay "$M/Acme/2026/2026-12/Post navidad/AcmePostNavidad copia.psd"    "proyecto suelto agrupado (3/3)"
camp=$(find "$M/Globex/2026/2026-09" -mindepth 1 -maxdepth 1 -type d -printf '%f\n')
[[ "$(printf '%s' "$camp" | sed 's/\xcc\x83//; s/ñ/n/')" == "Campana verano" ]] && ok "proyecto con tilde agrupado entre Escritorio y Descargas ($camp)" || mal "proyecto con tilde: '$camp'"
[[ $(find "$M/Globex/2026/2026-09" -type f | wc -l) == 2 ]] && ok "los dos PDF de la campaña juntos" || mal "campaña separada"
hay "$ARCH/Personal/2026/2026-11/Capturas de pantalla/Captura de pantalla 2026-11-03 a la(s) 10.22.33.png" "capturas de noviembre juntas"
hay "$ARCH/Personal/2026/2026-12/Captura de pantalla 2026-12-01 a la(s) 09.00.00.png" "captura sola de diciembre en su mes"
hay "$ESC/logo acme.ai"                       "editable suelto se queda"
hay "$ESC/comparativa acme vs globex.xlsx"    "archivo con dos marcas se queda"
hay "$ESC/Varios/acme logo.png"               "carpeta con dos marcas se queda"
hay "$DES/video.mov.crdownload"               "descarga incompleta se queda"
[[ -L "$ESC/atajo factura" ]] && ok "enlace simbólico se queda" || mal "enlace simbólico movido"
hay "$ARCH/Personal/2025/2025-12/factura luz.pdf" "suelto sin marca en Personal por mes"
n_pres=$(find "$ARCH/Personal/2026/2026-06" -name 'presupuesto*.pdf' | wc -l)
[[ $n_pres == 2 ]] && ok "dos archivos con el mismo nombre: ninguno pisó al otro" || mal "presupuestos: $n_pres"
hay "$M/Initech/2026/2026-07/foto [1] initech 🎉.jpg" "nombre con corchetes y emoji, marca sin alias"
nohay "$ESC/acme_post_navidad_v1.png" "el original ya no está en el Escritorio"
[[ $(stat -c %Y "$M/Acme/2026/2026-12/Post navidad/acme_post_navidad_v1.png") == $(date -d "2026-11-28 09:00" +%s) ]] && ok "la fecha de modificación no cambia al mover" || mal "cambió la fecha"

echo "== segundo plan (lo que quedó)"
zsh "$ORDENAR" plan --destino "$ARCH" "$ESC" "$DES" > /dev/null
plan2=$(ls -t "$ARCH"/_registro/plan-*.tsv | head -1)
[[ $(awk -F'\t' 'NR>1 && $1=="mover"' "$plan2" | wc -l) == 0 ]] && ok "no propone mover nada más" || mal "segundo plan propone movimientos"

echo "== deshacer"
zsh "$ORDENAR" deshacer "$reg"
[[ "$(foto)" == "$antes" ]] && ok "todo volvió exactamente a como estaba" || { mal "deshacer no dejó todo igual"; diff <(echo "$antes") <(foto) || true; }
[[ -z "$(find "$ARCH/Marcas" "$ARCH/Personal" -type f 2>/dev/null)" ]] && ok "el archivo quedó vacío" || mal "quedaron archivos en el archivo"

echo
if (( fallas )); then echo "FALLARON $fallas comprobaciones"; exit 1; else echo "Todas las comprobaciones pasaron"; fi
