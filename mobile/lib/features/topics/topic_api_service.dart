import 'dart:convert';
import 'dart:developer' as developer;

import 'package:http/http.dart' as http;

import 'topic.dart';

class TopicApiService {
  TopicApiService({http.Client? client, String baseUrl = defaultBaseUrl})
    : _client = client ?? http.Client(),
      _topicsUri = _resolveTopicsUri(baseUrl);

  /// Empty unless the build sets a server, for example with
  /// `--dart-define=API_BASE_URL=http://localhost:8000`.
  static const defaultBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const _timeout = Duration(seconds: 5);

  final http.Client _client;
  final Uri? _topicsUri;

  static Uri? _resolveTopicsUri(String baseUrl) {
    if (baseUrl.isEmpty) return null;
    final uri = Uri.tryParse(baseUrl);
    if (uri == null ||
        !(uri.isScheme('http') || uri.isScheme('https')) ||
        uri.host.isEmpty) {
      developer.log(
        'API_BASE_URL is not a valid HTTP address',
        name: 'sprechraum',
      );
      return null;
    }
    return uri.resolve('/api/v1/topics');
  }

  /// Returns an empty list without any request when no server is configured.
  Future<List<Topic>> fetchTopics() async {
    final topicsUri = _topicsUri;
    if (topicsUri == null) return const [];
    final response = await _client
        .get(topicsUri, headers: const {'Accept': 'application/json'})
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw http.ClientException('HTTP ${response.statusCode}', topicsUri);
    }
    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    if (decoded is! List) {
      throw const FormatException('Themenliste erwartet.');
    }
    return decoded.map(Topic.fromJson).toList();
  }
}
