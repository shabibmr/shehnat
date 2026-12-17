import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:shehnat_investor/api/api_client.dart';

/// Only recognized transport and temporary HTTP service failures qualify.
/// Authorization denials, malformed responses, rate limits and unknown
/// failures must not cause an immediate retry.
bool isTransientRestoreTransportFailure(Object error) =>
    error is TimeoutException ||
    error is http.ClientException ||
    (error is ApiException &&
        const {408, 500, 502, 503, 504}.contains(error.status));
