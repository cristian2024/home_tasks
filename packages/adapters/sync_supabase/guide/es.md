# Preparar el servidor para sincronizar fuera de casa

[English](en.md)

Con un servidor, los teléfonos del hogar se ponen al día aunque no estén en la misma WiFi. Lo prepara una sola vez quien creó el hogar, mejor en un ordenador. Basta el plan gratuito de Supabase.

## 1. Crea el servidor

1. Entra en [supabase.com](https://supabase.com) y crea una cuenta, si no tienes.
2. Crea un proyecto nuevo. Elige la región más cercana a tu casa. El nombre da igual.
3. Supabase pide una contraseña para la base de datos. Guárdala, pero no la pongas en la app: no la necesita.

Supabase tarda unos minutos en tenerlo listo.

## 2. Pega el archivo

1. Abre [este archivo](../server/home_tasks_mailbox.sql) y cópialo entero. El botón para copiarlo está arriba a la derecha.
2. En tu proyecto de Supabase, abre **SQL Editor**.
3. Pega el archivo y pulsa **Run**.

Si Supabase avisa de que unas funciones `home_tasks_mailbox_*` son públicas, es a propósito: cada una comprueba que quien llama es de tu hogar. Puedes repetir este paso sin perder nada.

## 3. Copia los dos datos

En tu proyecto, pulsa **Connect** y copia:

- **Project URL**, la dirección. Se parece a `https://abcd.supabase.co`.
- **Publishable key**, la clave pública. Empieza por `sb_publishable_`.

No uses la clave secreta, la que empieza por `sb_secret_`: da acceso a todo el proyecto. La app no la acepta.

Envíate los dos datos al teléfono, por ejemplo en un mensaje para ti.

## 4. Ponlos en la app

En el teléfono que creó el hogar, abre **Configuración → Sincronización → Sincronizar fuera de casa**, pega los dos datos y pulsa **Comprobar y guardar**.

Los demás teléfonos lo reciben al sincronizar en casa o al escanear el código del hogar.

## Si algo no funciona

| La app dice | Qué hacer |
| :--- | :--- |
| Falta preparar el servidor | Repite el paso 2. Comprueba que pegaste el archivo entero. |
| El servidor no acepta esta clave | Copia otra vez la **Publishable key**. |
| No se pudo comprobar | Revisa tu conexión y que la dirección sea la de tu proyecto. |
| Supabase pausó el servidor | El plan gratuito pausa los proyectos que se usan poco. Entra en supabase.com y reactívalo. |
| El servidor no tiene espacio | Libera espacio en supabase.com o usa otro proyecto. |

## Tus datos

Los teléfonos cifran los datos antes de enviarlos, y Supabase no puede leerlos. Sí ve cuándo hay cambios, cuántos y de qué dispositivo. El código del hogar permite ver y cambiar los datos: dáselo solo a los tuyos.
