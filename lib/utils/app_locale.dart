/// Normalizes an app-interface language saved by an earlier Mornye build.
/// The old pt_PT option was displayed as "Português (Brasil)".
/// Do not use this for OS locales or explicit lyrics translation targets:
/// Portuguese (Portugal) remains a valid lyrics translation language.
String normalizeAppLocaleSetting(String value) => switch (value) {
  'pt_PT' || 'pt-PT' || 'pt-BR' || 'pt' => 'pt_BR',
  _ => value,
};
