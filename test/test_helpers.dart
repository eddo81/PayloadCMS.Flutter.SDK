import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:payload_cms_flutter_sdk/public/config/payload_sdk_config.dart';
import 'package:payload_cms_flutter_sdk/public/payload_sdk.dart';

abstract final class TestHelpers
{
    /// Sorts query string segments alphabetically so tests are order-independent.
    static String normalize({required String qs})
    {
        final withoutPrefix = qs.startsWith('?') ? qs.substring(1) : qs;
        final segments = withoutPrefix.split('&').where((segment) => segment.isNotEmpty).toList();

        segments.sort();

        final joined = segments.join('&');

        return qs.startsWith('?') ? '?$joined' : joined;
    }
}

/// Mock HTTP client that returns a preset response for every request.
/// Captures the last outbound request and its body for assertion.
final class MockClient extends http.BaseClient
{
    final int _statusCode;
    final List<int> _responseBytes;

    http.BaseRequest? lastRequest;
    String lastBody = '';

    /// [responseBytes] is sent instead of [responseBody], for a body that is not valid UTF-8.
    MockClient({required int statusCode, String responseBody = '', List<int>? responseBytes}) :
        _statusCode = statusCode,
        _responseBytes = responseBytes ?? utf8.encode(responseBody);

    @override
    Future<http.StreamedResponse> send(http.BaseRequest request) async
    {
        final bytes = await request.finalize().toBytes();

        lastRequest = request;
        lastBody = utf8.decode(bytes);

        return http.StreamedResponse(Stream.value(_responseBytes), _statusCode, headers: <String, String>{'content-type': 'application/json; charset=utf-8'});
    }
}

/// Builds a [PayloadSDK] wired to a [MockClient].
final class SdkFactory
{
    final PayloadSDK sdk;
    final MockClient client;

    SdkFactory._({required this.sdk, required this.client});

    static SdkFactory create({required int statusCode, required String responseBody, PayloadSDKConfig? config})
    {
        final client = MockClient(statusCode: statusCode, responseBody: responseBody);
        final sdk = PayloadSDK(baseUrl: 'http://localhost:3000', config: config, httpClient: client);

        return SdkFactory._(sdk: sdk, client: client);
    }
}
