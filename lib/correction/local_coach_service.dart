import 'dart:convert';
import 'dart:js_interop';
import 'dart:developer' as developer;

import 'package:web/web.dart' as web;

import 'correction_model.dart';

class ChatGptAccountStatus {
  const ChatGptAccountStatus({
    required this.connected,
    required this.email,
    required this.accountId,
    required this.planUsageEnabled,
    required this.welcomePending,
  });

  final bool connected;
  final String? email;
  final String? accountId;
  final bool planUsageEnabled;
  final bool welcomePending;

  factory ChatGptAccountStatus.fromJson(Map<String, dynamic> json) =>
      ChatGptAccountStatus(
        connected: json['connected'] == true,
        email: json['email'] as String?,
        accountId: json['accountId'] as String? ?? json['email'] as String?,
        planUsageEnabled: json['planUsageEnabled'] == true,
        welcomePending: json['welcomePending'] == true,
      );
}

class LocalChatGptService {
  static const _base = 'http://127.0.0.1:1455';
  String? selectedModel;

  String get currentUrl => web.window.location.href;
  void clearUrlQuery() =>
      web.window.history.replaceState(null, '', web.window.location.pathname);
  void openUsageSettings() =>
      web.window.open('https://chatgpt.com/settings/usage', '_blank');

  Future<ChatGptAccountStatus> status() async =>
      ChatGptAccountStatus.fromJson(await _request('GET', '/auth/status'));

  Future<void> startSignIn() async {
    final result = await _request('POST', '/auth/start', body: const {});
    final authorizationUrl = result['authorizationUrl'];
    if (authorizationUrl is! String) {
      throw const CorrectionException('ChatGPT sign-in could not be started.');
    }
    web.window.location.assign(authorizationUrl);
  }

  Future<bool> logout() async =>
      (await _request(
        'POST',
        '/auth/logout',
        body: const {},
      ))['remoteRevocationConfirmed'] ==
      true;

  Future<void> dismissWelcome() async {
    await _request('POST', '/auth/welcome-dismiss', body: const {});
  }

  Future<CorrectionResult> correct(String text) async =>
      CorrectionResult.fromJson(
        await _request('POST', '/correction', body: {'text': text}),
      );

  Future<List<Map<String, String>>> models() async {
    final response = await _request('GET', '/models');
    selectedModel = response['preferredModel'] as String?;
    return (response['models'] as List? ?? const [])
        .whereType<Map>()
        .map(
          (row) => {
            'slug': row['slug'].toString(),
            'displayName': row['displayName'].toString(),
          },
        )
        .toList();
  }

  Future<void> setModel(String slug) async {
    await _request('POST', '/models/preferred', body: {'model': slug});
  }

  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Object? body,
  }) async {
    final requestStarted = DateTime.now();
    DateTime? bodyFinished;
    DateTime? parseStarted;
    late web.Response response;
    late String responseText;
    try {
      final headers = web.Headers();
      headers.set('content-type', 'application/json');
      headers.set('x-local-coach', '1');
      response = await web.window
          .fetch(
            '$_base$path'.toJS,
            web.RequestInit(
              method: method,
              headers: headers,
              body: body == null ? null : jsonEncode(body).toJS,
            ),
          )
          .toDart;
      responseText = (await response.text().toDart).toDart;
      bodyFinished = DateTime.now();
    } catch (_) {
      throw const CorrectionException(
        'Could not reach the local backend. Start it with npm start and try again.',
      );
    }
    try {
      parseStarted = DateTime.now();
      final decoded = jsonDecode(responseText);
      final parsedAt = DateTime.now();
      // These durations contain no request body or credential data.
      developer.log(
        '[performance] frontend_body_ms=${bodyFinished.difference(requestStarted).inMilliseconds} json_parse_ms=${parsedAt.difference(parseStarted).inMilliseconds}',
        name: 'learning_coach',
      );
      if (decoded is! Map<String, dynamic>) {
        throw const CorrectionException(
          'The local service returned invalid data.',
        );
      }
      if (!response.ok) {
        final message = decoded['error'];
        throw CorrectionException(
          message is String
              ? message
              : 'The local ChatGPT service could not complete the request.',
        );
      }
      return decoded;
    } on FormatException {
      throw const CorrectionException(
        'The local service returned invalid data.',
      );
    }
  }
}
