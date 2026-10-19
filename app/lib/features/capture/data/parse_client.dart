import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';

/// What came back from `parse-order` (ARCH §6.3/§6.7).
sealed class ParseOutcome {
  const ParseOutcome();
}

/// The validated result (ARCH §6.5 JSON).
class ParseOk extends ParseOutcome {
  const ParseOk(this.result);
  final Map<String, Object?> result;
}

/// A stable server error code (`quota_exceeded`, `ai_busy`, …).
class ParseFailed extends ParseOutcome {
  const ParseFailed(this.code, {this.retryAfter});
  final String code;
  final Duration? retryAfter;
}

/// No network: the draft stays queued.
class ParseOffline extends ParseOutcome {
  const ParseOffline();
}

/// No answer in time — often a paused free-tier project waking up.
class ParseTimedOut extends ParseOutcome {
  const ParseTimedOut();
}

/// Sends one request body to `parse-order`.
typedef ParseClient = Future<ParseOutcome> Function(Map<String, Object?> body);

/// Calls the edge function with the user's session (JWT added by
/// supabase_flutter). Never logs the body.
class SupabaseParseClient {
  SupabaseParseClient(
    this._client, {
    this.timeout = const Duration(seconds: 40),
  });

  final SupabaseClient _client;
  final Duration timeout;

  Future<ParseOutcome> parse(Map<String, Object?> body) async {
    try {
      final res = await _client.functions
          .invoke('parse-order', body: body)
          .timeout(timeout);
      final data = res.data;
      return data is Map<String, Object?>
          ? ParseOk(data)
          : const ParseFailed('ai_failed');
    } on FunctionException catch (e) {
      return failureFrom(e.status, e.details);
    } on TimeoutException {
      return const ParseTimedOut();
    } on SocketException {
      return const ParseOffline();
    } on http.ClientException {
      return const ParseOffline();
    }
  }
}

/// Maps an HTTP status + body to a [ParseOutcome].
ParseOutcome failureFrom(int status, Object? details) {
  final body = details is Map ? details : const <String, Object?>{};
  final code = body['code'] is String ? body['code'] as String : null;
  final after = body['retryAfter'];
  if (code != null) {
    return ParseFailed(
      code,
      retryAfter: after is num ? Duration(seconds: after.ceil()) : null,
    );
  }
  // Gateway errors without our JSON: the project is starting up.
  if (status == 502 || status == 503 || status == 504 || status == 546) {
    return const ParseTimedOut();
  }
  return ParseFailed(status == 401 ? 'unauthorized' : 'internal');
}

final parseClientProvider = Provider<ParseClient>(
  (ref) => SupabaseParseClient(Supabase.instance.client).parse,
);
