import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';

/// A denied, malformed or changed snapshot is not a usable cached read.
bool _invalidatesRead(Object error) =>
    error is FormatException ||
    error is SessionRevoked ||
    (error is ApiException &&
        (error.status == 401 ||
            error.status == 403 ||
            error.status == 404 ||
            error.code == 'invalid_response' ||
            error.code == 'portfolio_version_conflict' ||
            error.code == 'financial_snapshot_changed'));

/// Only recognized transport/service interruptions may retain records already
/// shown, after a quiet refresh or a later page fails.
/// Unknown errors fail closed rather than assuming data is still authorized.
bool canRetainRead(Object error) {
  if (_invalidatesRead(error)) return false;
  return error is TimeoutException ||
      error is http.ClientException ||
      (error is ApiException &&
          (error.status == 408 ||
              error.status == 429 ||
              const {500, 502, 503, 504}.contains(error.status)));
}
