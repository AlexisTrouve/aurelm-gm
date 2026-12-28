/// Addresses of the optional services an Aurelm build can be tied to.
///
/// WHY compile-time: they belong to whoever distributes a build, not to a game.
/// All are empty by default, which switches the matching feature off. Set one with
/// `--dart-define=AURELM_UPDATE_URL=https://...` on `flutter run` / `flutter build`.
class ServiceEndpoints {
  /// JSON manifest of the latest release. Empty: the app never checks for updates.
  static const updateManifest = String.fromEnvironment('AURELM_UPDATE_URL');

  /// Server trading a one-time activation code for an LLM key. Empty: the wizard
  /// asks for the LLM service itself instead of a code.
  static const enrollment = String.fromEnvironment('AURELM_ENROLLMENT_URL');

  /// LLM service used when the user configured none (needed with an activation code,
  /// which only yields a key).
  static const llmBaseUrl = String.fromEnvironment('AURELM_LLM_BASE_URL');
  static const llmModel = String.fromEnvironment('AURELM_LLM_MODEL');

  /// Page opened by Settings > About. Empty: no link.
  static const sourceCode = String.fromEnvironment('AURELM_SOURCE_URL');
}
