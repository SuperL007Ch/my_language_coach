import 'dart:convert';
import 'dart:js_interop';
import 'dart:developer' as developer;

import 'package:web/web.dart' as web;

import 'correction_model.dart';

@JS('coachBase')
external JSString get _coachBase;
@JS('coachDesktop')
external JSBoolean get _coachDesktop;

@JS('streamGerman')
external JSPromise<JSString> _stream(
  JSString text,
  JSFunction callback,
  JSString language,
);

@JS('coachDb.manage')
external JSPromise<JSString> _manage(JSString account, JSString action);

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
  static bool get remote => web.window.location.protocol == 'https:';
  static bool get desktop => _coachDesktop.toDart;
  String get _base => _coachBase.toDart;
  void reconnect() => web.window.location.replace('/');
  Future<Map<String, dynamic>> devices(String action, [String? id]) =>
      _request('POST', '/devices/$action', body: {'id': id});
  String? selectedModel;

  String get currentUrl => web.window.location.href;
  void clearUrlQuery() => web.window.history.replaceState(
    web.window.history.state,
    '',
    web.window.location.pathname,
  );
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

  Future<void> quit() async {
    await _request('POST', '/app/shutdown', body: const {});
  }

  Future<void> dismissWelcome() async {
    await _request('POST', '/auth/welcome-dismiss', body: const {});
  }

  Future<String> history(String account, String action) async =>
      (await _manage(account.toJS, action.toJS).toDart).toDart;

  Future<CorrectionResult> correct(
    String text, {
    required String language,
    required void Function(String corrected, String? improved) onPreview,
  }) async {
    void receive(JSString raw) {
      final item = jsonDecode(raw.toDart) as Map<String, dynamic>;
      onPreview(
        item['correctedText'] as String,
        item['improvedText'] as String?,
      );
    }

    try {
      final raw = await _stream(text.toJS, receive.toJS, language.toJS).toDart;
      final event = jsonDecode(raw.toDart) as Map<String, dynamic>;
      if (event['error'] is String) {
        throw CorrectionException(event['error'] as String);
      }
      return CorrectionResult.fromJson(event['result']);
    } on CorrectionException {
      rethrow;
    } catch (_) {
      throw const CorrectionException(
        'Correction interrupted. Check the backend and retry.',
      );
    }
  }

  Future<Map<String, dynamic>> practice(
    String action,
    Map<String, dynamic> body,
  ) => _request('POST', '/api/practice/$action', body: body);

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
      if (remote && response.status == 401) reconnect();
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
