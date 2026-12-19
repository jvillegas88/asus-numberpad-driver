# Instalación con permisos mínimos

Fork de [asus-numberpad-driver](https://github.com/asus-linux-drivers/asus-numberpad-driver) con un instalador propio. El objetivo es que la seguridad no quede por debajo de la del driver oficial de ASUS en Windows.

El instalador original agrega el usuario a los grupos `input`, `i2c` y `uinput`. Con `input`, cualquier programa del usuario puede leer el teclado físico, incluso la pantalla de bloqueo y la contraseña de `sudo`. Con `i2c`, accede a todos los buses i2c del equipo. Además, el instalador original manda a Google Analytics el UUID de hardware sin preguntar.

## Qué cambia respecto del original

- El usuario no entra a ningún grupo. Mientras tiene la sesión abierta, recibe acceso solo a:
  - el touchpad,
  - el control de su luz (`hidraw`),
  - `/dev/uinput`, el teclado virtual por el que el driver manda las teclas.
- El driver no lee el teclado físico. Se pierden la sincronización con Bloq Num y las teclas co-activadoras.
- `numberpad.py` sigue funcionando si no puede abrir el teclado. El original se cae al arrancar.
- El código se instala en `/usr/local/lib/asus-numberpad-driver`, de root y de solo lectura. La configuración va en `~/.config/asus-numberpad-driver/`.
- Las dependencias se instalan desde los paquetes de Debian, no desde PyPI.
- No se envía ningún dato: este instalador no ejecuta los scripts de telemetría ni consulta linux-hardware.org.
- El servicio es de usuario, va atado a la sesión gráfica y no tiene acceso a la red.

## Qué riesgo queda

Cualquier programa del usuario puede escribir por él (con `uinput`) y leer el touchpad. Es lo mismo que permite Windows a cualquier programa sin ser administrador.

## Instalar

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

## Desinstalar

```bash
./uninstall_hardened.sh
```

El acceso a los dispositivos que ya se otorgó en la sesión desaparece al reiniciar.

## Traer una versión nueva del original

1. Traer las etiquetas: `git fetch upstream --tags`.
2. Revisar qué cambió, buscando conexiones de red, comandos nuevos o acceso a otros dispositivos: `git diff v7.3.1 <versión> -- numberpad.py layouts/`.
3. Mover los cambios de este fork: `git rebase --onto <versión> v7.3.1 hardened`.
4. Reinstalar: `./install_hardened.sh`.
