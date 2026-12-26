import '../../public/payload_sdk_error.dart';
import 'json_extensions.dart';

/// Helpers for interpreting the response body carried by a [PayloadSDKError].
extension PayloadSDKErrorExtensions on PayloadSDKError
{
    /// Reads the bulk operation response body this error carries, if it carries one.
    ///
    /// Returns the parsed response body, or `null` when it was not a bulk response.
    Map<String, Object?>? asBulkOperationResult()
    {
        final body = this.body;

        if (statusCode != 400 || body == null)
        {
            return null;
        }

        Map<String, Object?>? json;

        try
        {
            json = body.parseJson();
        }
        on FormatException
        {
            return null;
        }

        // A bulk response reports the documents it wrote alongside the ones it could not. Every
        // other rejection Payload sends carries "errors" without "docs".
        if (json == null || !json.containsKey('docs') || !json.containsKey('errors'))
        {
            return null;
        }

        return json;
    }
}
