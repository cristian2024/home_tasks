/// Guía para preparar el servidor del hogar en un ordenador. Está publicada en
/// el repositorio, junto al archivo de tablas que hay que pegar en él.
abstract final class AwayGuide {
  static const String _folder =
      'https://github.com/cristian2024/home_tasks/blob/main/'
      'packages/adapters/sync_supabase/guide';
  static const String _fallbackLanguage = 'es';
  static const Set<String> _languages = <String>{_fallbackLanguage, 'en'};

  /// Dirección de la guía en [languageCode], o en español si no la hay.
  static String urlFor(String languageCode) {
    final String language = _languages.contains(languageCode)
        ? languageCode
        : _fallbackLanguage;
    return '$_folder/$language.md';
  }
}
