import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// The transport `PayloadSDK` sends requests through when no [http.Client] is passed.
///
/// Shared by every `PayloadSDK` instance in the process: connections are reused, and no cookies are stored.
/// There is no time limit: a request runs until it completes, fails or is cancelled.
///
/// In a browser, the browser itself follows redirects and decides about cookies.
abstract final class DefaultHttpClient
{
    static const bool _isBrowser = bool.fromEnvironment('dart.library.js_interop');

    static final http.Client _httpClient = _isBrowser ? http.Client() : RedirectHandler(inner: http.Client());

    /// Returns the shared client.
    ///
    /// Returns the [http.Client] shared by every `PayloadSDK` instance.
    static http.Client get()
    {
        return _httpClient;
    }
}

/// Follows up to 20 redirects, keeping credentials on the same origin only. Never follows HTTPS to another scheme.
final class RedirectHandler extends http.BaseClient
{
    final http.Client _inner;

    /// Creates a new [RedirectHandler].
    ///
    /// [inner] is the client that sends each request.
    RedirectHandler({required http.Client inner}) :
        _inner = inner;

    /// Sends one request, without following a redirect.
    ///
    /// A request object can be sent only once, so each redirect needs a new one.
    Future<http.StreamedResponse> _sendOnce({required String method, required Uri url, required Map<String, String> headers, required Uint8List body, required Future<void>? abortTrigger})
    {
        final request = http.AbortableRequest(method, url, abortTrigger: abortTrigger);

        request.followRedirects = false;
        request.headers.addAll(headers);
        request.bodyBytes = body;

        return _inner.send(request);
    }

    @override
    Future<http.StreamedResponse> send(http.BaseRequest request) async
    {
        final abortTrigger = request is http.Abortable ? request.abortTrigger : null;
        var method = request.method;
        var currentUrl = request.url;
        var body = await request.finalize().toBytes();

        // Read after finalize(), which adds the Content-Type of an upload.
        final headers = request.headers;
        var response = await _sendOnce(method: method, url: currentUrl, headers: headers, body: body, abortTrigger: abortTrigger);

        for (var redirectCount = 0; redirectCount < 20; redirectCount++)
        {
            final status = response.statusCode;
            final location = response.headers['location'];
            final isRedirect = status == 301 || status == 302 || status == 303 || status == 307 || status == 308;

            if (!isRedirect || location == null)
            {
                return response;
            }

            // Headers are read as Latin-1, but an address in one is UTF-8.
            final nextUrl = currentUrl.resolve(utf8.decode(latin1.encode(location), allowMalformed: true));

            if (currentUrl.scheme == 'https' && nextUrl.scheme != 'https')
            {
                return response;
            }

            // Reading the response to its end lets its connection be reused.
            await response.stream.drain<void>();

            final isPostMoved = (status == 301 || status == 302) && method == 'POST';
            final isSeeOther = status == 303 && method != 'HEAD';

            if (isPostMoved || isSeeOther)
            {
                method = 'GET';
                body = Uint8List(0);
                headers.remove('Content-Type');
            }

            if (currentUrl.scheme != nextUrl.scheme || currentUrl.host != nextUrl.host || currentUrl.port != nextUrl.port)
            {
                headers.remove('Authorization');
                headers.remove('Proxy-Authorization');
                headers.remove('Cookie');
                headers.remove('Host');
            }

            currentUrl = nextUrl;
            response = await _sendOnce(method: method, url: currentUrl, headers: headers, body: body, abortTrigger: abortTrigger);
        }

        return response;
    }
}
