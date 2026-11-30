enum AltaAuthProvider { google, apple, facebook }

extension AltaAuthProviderLabel on AltaAuthProvider {
  String get label => switch (this) {
    AltaAuthProvider.google => 'Google',
    AltaAuthProvider.apple => 'Apple',
    AltaAuthProvider.facebook => 'Facebook',
  };
}

class SocialAuthSettings {
  const SocialAuthSettings({
    this.google = const bool.fromEnvironment('OAUTH_GOOGLE_ENABLED'),
    this.apple = const bool.fromEnvironment('OAUTH_APPLE_ENABLED'),
    this.facebook = const bool.fromEnvironment('OAUTH_FACEBOOK_ENABLED'),
    this.redirect = const String.fromEnvironment('OAUTH_REDIRECT_URL'),
  });
  final bool google, apple, facebook;
  final String redirect;
  bool enabled(AltaAuthProvider provider) => switch (provider) {
    AltaAuthProvider.google => google,
    AltaAuthProvider.apple => apple,
    AltaAuthProvider.facebook => facebook,
  };

  String redirectUrl({required bool web, required String origin}) {
    final value = redirect.isNotEmpty
        ? redirect
        : web
        ? '$origin/'
        : 'in.altaliving.alta://login-callback';
    final uri = Uri.tryParse(value);
    final local = uri?.host == 'localhost' || uri?.host == '127.0.0.1';
    final valid =
        uri != null &&
        uri.userInfo.isEmpty &&
        uri.hasAuthority &&
        uri.fragment.isEmpty &&
        uri.query.isEmpty &&
        (web
            ? uri.scheme == 'https' || (local && uri.scheme == 'http')
            : uri.scheme == 'in.altaliving.alta' &&
                  uri.host == 'login-callback' &&
                  (uri.path.isEmpty || uri.path == '/'));
    if (!valid) {
      throw StateError(
        'Set a valid OAuth redirect: an HTTPS web origin or in.altaliving.alta://login-callback on mobile.',
      );
    }
    return value;
  }
}

const profileLanguages = [
  'English',
  'Hindi',
  'Kannada',
  'Tamil',
  'Telugu',
  'Malayalam',
];
const profileAvatarStyles = ['forest', 'yellow', 'pale', 'ink'];

void validateProfileDetails(Map<String, dynamic> data) {
  for (final field in {
    'bio': 500,
    'occupation': 100,
    'hometown': 100,
  }.entries) {
    if (data.containsKey(field.key) &&
        (data[field.key] is! String ||
            (data[field.key] as String).runes.length > field.value)) {
      throw ArgumentError('Invalid profile ${field.key}.');
    }
  }
  if (data.containsKey('avatar_style') &&
      !profileAvatarStyles.contains(data['avatar_style'])) {
    throw ArgumentError('Choose a supported profile avatar colour.');
  }
  if (data.containsKey('languages')) {
    final languages = data['languages'];
    if (languages is! List ||
        languages.length > 6 ||
        languages.any((v) => v is! String || !profileLanguages.contains(v))) {
      throw ArgumentError('Choose up to six supported languages.');
    }
  }
}

String profileInitials(String name) {
  final words = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .take(2);
  return words.isEmpty
      ? 'A'
      : words
            .map((w) => String.fromCharCode(w.runes.first))
            .join()
            .toUpperCase();
}
