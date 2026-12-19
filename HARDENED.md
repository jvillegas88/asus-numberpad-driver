# Instalación con permisos mínimos

Fork de [asus-numberpad-driver](https://github.com/asus-linux-drivers/asus-numberpad-driver), el driver de la comunidad para el NumberPad de ASUS. El driver es el del proyecto original: este fork solo agrega un instalador alternativo, pensado para dar los permisos mínimos. El objetivo es que la seguridad no quede por debajo de la del driver oficial de ASUS en Windows.

Las dos diferencias de fondo con el instalador original:

- **Permisos:** el original agrega el usuario a los grupos `input`, `i2c`, `uinput` y `numberpad`, lo que da acceso a todos los dispositivos de entrada, incluido el teclado físico, y a los buses i2c. Este da acceso solo al touchpad.
- **Datos de la instalación:** el original envía a Google Analytics el modelo, la distribución, el touchpad y un identificador del equipo, como explica su README. Este no envía datos.

## Qué cambia respecto del original

- El usuario no entra a ningún grupo. Quien tenga la sesión local activa recibe acceso solo a:
  - el touchpad (lectura de sus eventos),
  - el dispositivo HID del touchpad (`hidraw`, lectura y escritura), que hace falta para controlar la luz,
  - `/dev/uinput`, el teclado virtual por el que el driver manda las teclas.
- El usuario no tiene permiso sobre el teclado físico, así que el driver no puede leerlo. `numberpad.py` sigue funcionando en ese caso. Ese cambio está propuesto al proyecto original en el [PR #331](https://github.com/asus-linux-drivers/asus-numberpad-driver/pull/331).
- El estado de Bloq Num se lee del LED del teclado en `/sys`, que es de lectura pública. La sincronización entre Bloq Num y el teclado numérico funciona igual que en el original.
- El código se instala en `/usr/local/lib/asus-numberpad-driver`, de root y de solo lectura. La configuración va en `~/.config/asus-numberpad-driver/`.
- Las dependencias se instalan desde los paquetes de Debian, no desde PyPI.
- No se envía ningún dato: este instalador no ejecuta los scripts de telemetría ni consulta linux-hardware.org.
- El servicio va atado a la sesión gráfica y no puede abrir conexiones de red (IPv4 e IPv6 bloqueados). Conserva el D-Bus de la sesión.

## Qué se pierde

- Las teclas co-activadoras: si se configura una, el teclado numérico no se activa.
- Las sesiones X11: este instalador solo instala lo necesario para Wayland.
- El control de la luz por i2c, que el original usa como respaldo si falla `hidraw`.
- La detección automática de la distribución de teclas: hay que indicarla con `LAYOUT_NAME`.
- Los agregados opcionales del original: reglas para teclado externo, ahorro con batería y el script de la calculadora. En GNOME, la calculadora se abre igual con el atajo que ya trae.

## Qué riesgo queda

Cualquier programa del usuario puede escribir por él (con `uinput`) y leer el touchpad. Es comparable a lo que Windows permite a cualquier programa sin ser administrador, con una diferencia: en Windows, las teclas simuladas no llegan a las ventanas de administrador.

Este instalador no hace el chequeo de versión de libinput del original (CVE-2026-50292). En Debian 13 está corregido desde libinput `1.28.1-1+deb13u1`.

## Instalar

Si antes se usó el instalador original, primero hay que desinstalarlo y sacar al usuario de los grupos: este instalador no lo comprueba.

```bash
./install_hardened.sh
```

Variables opcionales:

- `LAYOUT_NAME`: distribución de teclas, de `layouts/`. Por defecto, `up5401ea`.
- `DECIMAL_SEPARATOR`: `period` (por defecto) o `comma`.

Para ver si funciona:

```bash
systemctl --user status asus-numberpad-driver.service
journalctl --user -u asus-numberpad-driver.service -f
```

Como en el original, los errores no capturados del driver no quedan en el log. Para verlos hay que detener el servicio y ejecutarlo a mano:

```bash
systemctl --user stop asus-numberpad-driver.service
python3 /usr/local/lib/asus-numberpad-driver/numberpad.py up5401ea ~/.config/asus-numberpad-driver/
```

## Desinstalar

```bash
./uninstall_hardened.sh
```

El acceso a los dispositivos que ya se otorgó desaparece al reiniciar.

## Tests

Se corren de a un archivo. `tests/test_brightness.py` no es un test: es un script manual que escribe en el touchpad por i2c, y se ejecuta si se corre la carpeta entera.

```bash
python3 -m unittest discover -s tests -p 'test_numlock_led.py' -v
```

## Traer una versión nueva del original

1. Traer las etiquetas: `git fetch upstream --tags`.
2. Ver sobre qué versión está la rama: `git describe --tags --abbrev=0 hardened`.
3. Revisar qué cambió, buscando conexiones de red, comandos nuevos o acceso a otros dispositivos: `git diff <versión actual> <versión nueva> -- numberpad.py layouts/`.
4. Mover los cambios de este fork: `git rebase --onto <versión nueva> <versión actual> hardened`.
5. Subir la rama, que quedó reescrita: `git push --force-with-lease`.
6. Reinstalar: `./install_hardened.sh`.
