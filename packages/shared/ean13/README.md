# ean13

Números EAN-13: generarlos, validarlos, agruparlos para leerlos y obtener las barras que los codifican. Dart puro.

## Contenido

- **`Ean13.generate(random:, prefix:)`**: un número al azar con su dígito de control. Por defecto empieza por `2`, el prefijo que GS1 reserva para uso interno, así que no coincide con el de un producto comercial.
- **`Ean13.parse(value)`** y **`Ean13.tryParse(value)`**: validan los 13 dígitos y el de control. `Ean13.fromPayload(payload)` lo calcula a partir de los 12 primeros.
- **`digits`**: los 13 dígitos seguidos, lo que devuelve un lector. **`grouped`**: como se imprimen bajo las barras (`2 034819 273650`).
- **`modules`**: los 95 módulos del código, `true` si es barra. `Ean13Layout` da las medidas, con las zonas en blanco de los lados.

## Uso

```dart
final Ean13 code = Ean13.generate(random: Random.secure());
print(code.grouped);
```

El paquete no sabe qué números están en uso: quien los guarda comprueba que el nuevo no se repita. Tampoco dibuja nada.

## Tests

```sh
dart test
```

Cobertura: 100 %.
