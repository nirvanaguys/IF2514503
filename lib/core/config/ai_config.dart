class AiConfig {
  AiConfig._();

  /// URL dasar server REST API DaunKu AI (`uvicorn daunku_ai.api.app:app`).
  /// Dapat dioverride saat build/run dengan `--dart-define=DAUNKU_AI_URL=http://<IP_SERVER>:8000`.
  static const String defaultBaseUrl = 'http://10.0.2.2:8000';
  static const Duration requestTimeout = Duration(seconds: 30);

  static String get baseUrl {
    const fromEnv = String.fromEnvironment('DAUNKU_AI_URL');
    final raw = fromEnv.isNotEmpty ? fromEnv : defaultBaseUrl;
    return cleanBaseUrl(raw);
  }

  static Uri get predictUri => Uri.parse('$baseUrl/predict');
  static Uri get healthUri => Uri.parse('$baseUrl/health');
  static Uri get modelInfoUri => Uri.parse('$baseUrl/model-info');

  static String cleanBaseUrl(String rawUrl) {
    var trimmed = rawUrl.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }
}
