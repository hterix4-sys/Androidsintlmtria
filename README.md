# LD9 Lite

Administrador ligero para instalaciones oficiales de **LDPlayer 9** en Windows.

## Funciones actuales
- Detecta la ruta de ldconsole.exe mediante el registro y rutas habituales.
- Lista instancias existentes con indice, nombre, estado y PID.
- Permite iniciar y cerrar varias instancias seleccionadas.
- Aplica un perfil de **2 nucleos** y una memoria elegida a varias instancias.
- Incluye registro de errores visible y confirmacion antes de aplicar cambios.

## Perfil de memoria de 3 GB: advertencia de compatibilidad
La interfaz incluye 3072 MB como opcion experimental porque es el objetivo del proyecto. Sin embargo, la documentacion publica de la linea de comandos de LDPlayer enumera valores como 2048 y 4096 MB, pero no 3072 MB. Por tanto, algunas versiones pueden rechazarlo o ignorarlo. Si ocurre, usa 2048 o 4096 MB, o configura 3 GB manualmente desde la interfaz de LDPlayer si tu version lo permite.

Referencia oficial: https://www.ldplayer.net/support/introduction-to-ldplayer-command-line-interface.html

## Ejecutar
1. Instala LDPlayer 9 desde su pagina oficial.
2. Descarga este repositorio como ZIP y extraelo.
3. Ejecuta **Iniciar-LD9-Lite.bat**.
4. Selecciona una o varias instancias en la lista.
5. Elige memoria y pulsa **Aplicar a seleccionadas**.

No requiere instalar librerias adicionales. Usa Windows PowerShell 5.1 y Windows Forms.

## Seguridad y limites
- No desinstala LDPlayer ni altera sus binarios.
- No desactiva servicios de Windows ni elimina telemetria de forma indiscriminada.
- No borra datos ni instancias.
- Cerrar una instancia puede interrumpir una tarea activa; por eso solicita confirmacion.
- Los cambios de CPU/RAM se envian a la herramienta oficial ldconsole.exe; comprueba el resultado en la configuracion del emulador y reinicia la instancia si es necesario.
- Un proceso del emulador puede consumir mas RAM que la asignada a Android: 3 GB por instancia no equivale al consumo total de Windows.

## Proyecto independiente
LD9 Lite no esta afiliado a LDPlayer. No incluye ni redistribuye componentes propietarios.
