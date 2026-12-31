# Changelog

## 0.1.0 - 2026-12-31

### Añadido

- `Ean13`: genera números EAN-13 al azar con el prefijo de uso interno (`generate`), los valida (`parse`, `tryParse`), calcula el dígito de control (`fromPayload`, `checkDigitOf`) y los agrupa para leerlos (`grouped`).
- `Ean13.modules`: los 95 módulos que codifican el número, y `Ean13Layout`, las medidas del símbolo con sus zonas en blanco.
