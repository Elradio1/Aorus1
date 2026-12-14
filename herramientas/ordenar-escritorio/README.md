# Ordenar el Escritorio y Descargas (macOS)

`ordenar.zsh` ordena carpetas como el Escritorio y Descargas por marca y por año-mes, sin desarmar paquetes de editables. Solo usa zsh y comandos que ya vienen en todas las Mac.

Funciona en tres pasos: **plan** (no mueve nada), **aplicar** y, si hace falta, **deshacer**.

## Cómo queda

```
~/Documents/Archivo/
  Marcas/
    <Marca>/
      2026/
        2026-11/
          Spot de verano/            ← carpeta que estaba en el Escritorio, entera
          Post navidad/              ← archivos sueltos del mismo proyecto, juntos
          volante.pdf
  Personal/                          ← lo que no menciona ninguna marca
    2026/
      2026-11/
        Capturas de pantalla/
  _registro/                         ← planes, resúmenes y registros para deshacer
  marcas.txt
```

## Reglas

- **Fecha:** el mes en que se trabajó por última vez, según la fecha de modificación. En una carpeta cuenta el archivo modificado más recientemente adentro. Un proyecto de archivos sueltos va al mes de su último cambio. Las capturas de pantalla se agrupan por mes.
- **Marca:** se busca en el nombre, con los alias de `marcas.txt`, sin importar mayúsculas ni tildes, también pegada (`AcmeNavidad`). Si una carpeta no la dice en su nombre, se buscan los nombres de los archivos de adentro.
- **Proyecto:** dos o más archivos sueltos de la misma marca cuyas dos primeras palabras útiles coinciden (se ignoran `v2`, `final`, `copia`, números, fechas, etc.) van a una carpeta con ese nombre.
- **Las carpetas se mueven enteras.** Nunca se entra a reordenar lo de adentro. El plan señala cuáles son paquetes de InDesign/Illustrator (con `Links` o `Document fonts`), Collect Files de After Effects, proyectos de Premiere o paquetes de macOS (`.fcpbundle`, `.photoslibrary`, `.logicx`…).
- **Se quedan donde están, para decidir a mano:**
  - editables sueltos que suelen vincular archivos por ruta (`.indd`, `.ai`, `.aep`, `.prproj`, `.c4d`…), porque moverlos sin sus imágenes rompería los vínculos;
  - archivos o carpetas que mencionan más de una marca;
  - enlaces simbólicos y descargas sin terminar.
- **Nada se borra ni se pisa:** si ya existe un archivo con el mismo nombre, el nuevo se guarda como `nombre (2).ext`. La fecha de modificación se conserva.

## Uso

1. Crear `~/Documents/Archivo/marcas.txt`, una marca por línea con sus otros nombres:

   ```
   # Marca: otros nombres, separados por coma
   Acme: acme, acme corp
   Globex: globex, glbx
   ```

   Este archivo vive solo en la Mac; no lo subas al repo.

2. Armar el plan. No mueve nada:

   ```bash
   zsh ordenar.zsh plan ~/Desktop ~/Downloads
   ```

   Muestra un resumen y guarda la lista completa en `~/Documents/Archivo/_registro/plan-….tsv`. La lista se puede editar antes de aplicarla: cambiar `revisar` por `mover` y completar el destino, o cambiar `mover` por `dejar`.

3. Aplicar el plan:

   ```bash
   zsh ordenar.zsh aplicar ~/Documents/Archivo/_registro/plan-AAAAMMDD-HHMMSS.tsv
   ```

4. Para deshacer, usar el registro que indica el paso anterior:

   ```bash
   zsh ordenar.zsh deshacer ~/Documents/Archivo/_registro/deshacer-AAAAMMDD-HHMMSS.tsv
   ```

Con `--destino DIR` se usa otra carpeta de archivo, y con `--marcas ARCHIVO`, otra lista de marcas.

## Antes de usarlo en una Mac

- La primera vez, macOS pregunta si la Terminal (o Claude) puede acceder al Escritorio y a Descargas. Hay que permitirlo.
- Si el Escritorio y Documentos se sincronizan con iCloud, `~/Documents/Archivo` también queda en iCloud. Lo que venga de Descargas, que no se sincroniza, se sube a iCloud y ocupa espacio ahí.

## Prueba

`prueba.sh` arma un Escritorio y unas Descargas falsos y comprueba que:

- el plan no mueve nada;
- los paquetes llegan idénticos;
- los proyectos se agrupan;
- lo dudoso se queda en su lugar;
- ningún archivo pisa a otro;
- las fechas se conservan;
- `deshacer` deja todo como estaba.

Corre en Linux con zsh:

```bash
bash prueba.sh
```
