import 'package:plugin_item_tracker/plugin_item_tracker.dart';

/// Objetos de ejemplo para recorrer los criterios de aceptación a mano.
class DemoData {
  const DemoData(this._dependencies);

  final ItemTrackerDependencies _dependencies;

  /// Códigos sugeridos y qué deberían producir (genera un QR con el texto o
  /// escríbelo en el modo Código).
  static const List<(String, String)> codes = <(String, String)>[
    ('QR-123', 'QR de «Caja A»: abre su detalle (AC-03).'),
    ('UNKNOWN-99', 'QR sin registrar: ofrece crear o asociar (AC-04).'),
    ('QR-BED', 'QR de «Cama». Asocia después una etiqueta NFC a «Cama» (AC-05).'),
    ('QR-AA', 'QR de «Pilas AA»: tiene cantidad y se ajusta desde el detalle.'),
    ('049000000443', 'Código de barras de la caja de ropa de invierno.'),
  ];

  /// Crea los objetos que falten. Devuelve cuántos creó.
  Future<int> load() async {
    int created = 0;
    Future<void> create(
      String name, {
      String description = '',
      ItemProperties properties = const ItemProperties.empty(),
      bool isContainer = false,
      int? quantity,
      String unit = '',
      required ({String rawValue, IdentifierType type}) identifier,
    }) async {
      try {
        await _dependencies.createItem(
          name: name,
          description: description,
          properties: properties,
          isContainer: isContainer,
          quantity: quantity,
          unit: unit,
          identifiers: <IdentifierInput>[identifier],
        );
        created++;
      } on IdentifierAlreadyBoundException {
        // Ya estaba cargado.
      }
    }

    await create('Caja A', isContainer: true, identifier: (rawValue: 'QR-123', type: IdentifierType.qr));
    await create('Pilas AA', quantity: 12, unit: 'pilas', identifier: (rawValue: 'QR-AA', type: IdentifierType.qr));
    await create('Cama', identifier: (rawValue: 'QR-BED', type: IdentifierType.qr));
    await create(
      'Caja de Almacenamiento Ropa Invierno',
      description: 'Ubicada en el estante superior del armario principal.',
      properties: ItemProperties(const <ItemProperty>[
        SizeProperty(ItemSize.large),
        DimensionsProperty(height: 40, width: 60, depth: 35.5),
        CustomProperty(id: 'e0a5c0de-0000-4000-8000-000000000001', name: 'Color de la etiqueta', value: 'Azul'),
        CustomProperty(id: 'e0a5c0de-0000-4000-8000-000000000002', name: 'Frágil', value: false),
      ]),
      isContainer: true,
      identifier: (rawValue: '049000000443', type: IdentifierType.barcode),
    );
    return created;
  }
}
