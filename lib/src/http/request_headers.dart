import 'dart:collection';

import '../contracts/i_auth_credential.dart';

/// The headers a request sends: custom headers and a credential.
///
/// Header names are matched case-insensitively. [build] and [merge] return a new
/// set each time and change nothing, so one instance can serve concurrent requests.
///
/// Used internally by [PayloadSDK].
class RequestHeaders
{
    Map<String, String> _headers = <String, String>{};
    IAuthCredential? _auth;

    /// Creates a new [RequestHeaders].
    ///
    /// Without an argument it has no custom headers.
    ///
    /// [headers] is the optional custom headers, as set with [setHeaders].
    RequestHeaders({Map<String, String>? headers})
    {
        if (headers != null)
        {
            setHeaders(headers: headers);
        }
    }

    /// Sets the custom headers, replacing any set before.
    ///
    /// The map is read each time [build] is called.
    ///
    /// [headers] is the custom headers to set.
    void setHeaders({required Map<String, String> headers})
    {
        _headers = headers;
    }

    /// Sets the credential, replacing any set before.
    ///
    /// [auth] is the credential to set.
    void setAuth({required IAuthCredential auth})
    {
        _auth = auth;
    }

    /// Clears the credential set with [setAuth].
    void clearAuth()
    {
        _auth = null;
    }

    /// Builds these headers, then the given ones over them.
    ///
    /// The given headers replace these on any name they share. Neither instance is changed.
    ///
    /// [overrides] is the headers to put on top, such as those of a single request.
    ///
    /// Returns a new set of headers, with names matched case-insensitively.
    Map<String, String> merge({required RequestHeaders overrides})
    {
        final mergedHeaders = build();
        final overrideHeaders = overrides.build();

        for (final entry in overrideHeaders.entries)
        {
            mergedHeaders[entry.key] = entry.value;
        }

        return mergedHeaders;
    }

    /// Builds the headers to send.
    ///
    /// The custom headers come first, and the credential replaces their `Authorization`.
    /// `Content-Type` is left out: the body sets its own.
    ///
    /// Returns a new set of headers, with names matched case-insensitively.
    Map<String, String> build()
    {
        final result = LinkedHashMap<String, String>(equals: (first, second) => first.toLowerCase() == second.toLowerCase(), hashCode: (name) => name.toLowerCase().hashCode);

        for (final entry in _headers.entries)
        {
            result[entry.key] = entry.value;
        }

        _auth?.apply(headers: result);

        result.remove('Content-Type');

        return result;
    }
}
