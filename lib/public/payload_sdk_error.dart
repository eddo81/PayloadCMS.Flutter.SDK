import 'package:http/http.dart' as http;

import '../src/extensions/json_extensions.dart';
import 'models/errors/request_error_dto.dart';

/// A structured error thrown on failed Payload CMS requests.
///
/// Captures the HTTP status code, the originating response, the raw response
/// body, and a typed list of error entries parsed from that body.
///
/// Thrown by [PayloadSDK] on non-2xx responses, except a bulk
/// `update` or `delete` whose response reports per-document errors — those return their
/// result instead, even when no document was written.
class PayloadSDKError implements Exception
{
    /// The HTTP status code returned by the server.
    final int statusCode;

    /// The originating HTTP response, if available.
    ///
    /// Read the text from [body], which is always decoded as UTF-8.
    final http.Response? response;

    /// The raw unparsed response body, if available.
    /// Use this as an escape hatch to access undocumented or unrecognized top-level fields.
    final String? body;

    String? _serverStack;

    late final List<RequestErrorDTO> _result;

    late String _message;

    /// Initializes a new [PayloadSDKError].
    ///
    /// [statusCode] is the HTTP status code, [response] the originating HTTP response, and
    /// [body] the raw JSON response body string.
    PayloadSDKError({required this.statusCode, this.response, this.body})
    {
        Map<String, Object?>? json;

        try
        {
            json = body?.parseJson();
        }
        on FormatException
        {
            // Non-JSON body — leave json null, result will be empty
        }

        final stackValue = json?['stack'].tryConvertString();

        if (stackValue != null)
        {
            _serverStack = stackValue;
        }

        final result = <RequestErrorDTO>[];
        final errors = json?['errors'];

        if (errors is List<Object?>)
        {
            for (final item in errors)
            {
                if (item is! Map<String, Object?>)
                {
                    continue;
                }

                result.add(RequestErrorDTO.fromJson(json: item));
            }
        }

        final topLevelMessage = json?['message'].tryConvertString();

        // No errors array, but a top-level message: that message is the one entry.
        if (errors is! List<Object?> && topLevelMessage != null)
        {
            result.add(RequestErrorDTO.fromJson(json: <String, Object?>{'message': topLevelMessage}));
        }

        _result = List<RequestErrorDTO>.unmodifiable(result);
        _message = '[PayloadSDKError] Request failed with status: $statusCode';

        final firstMessage = result.firstOrNull?.message;

        if (firstMessage != null)
        {
            _message = firstMessage;
        }
    }

    /// The server-side stack trace, if present.
    /// Payload includes this only when its `debug` config option is on.
    String? get serverStack
    {
        return _serverStack;
    }

    /// The parsed error entries from `errors[]` in the response body. When the body has no
    /// `errors` array but a top-level `message`, one entry holding that message.
    /// Empty when the body has neither, such as a non-JSON body.
    /// Each entry exposes the common fields, when present
    /// ([RequestErrorDTO.name], [RequestErrorDTO.message],
    /// [RequestErrorDTO.field]), plus a [RequestErrorDTO.json]
    /// escape hatch for richer types such as `ValidationError`.
    ///
    /// The list cannot be changed.
    List<RequestErrorDTO> get result
    {
        return _result;
    }

    /// The message of the first entry in [result]. When [result] is empty or
    /// its first entry has no message: `[PayloadSDKError] Request failed with status: N`.
    String get message
    {
        return _message;
    }

    /// Returns [message].
    @override
    String toString()
    {
        return _message;
    }
}
