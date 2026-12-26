import '../../public/query/query_builder.dart';
import '../extensions/http_extensions.dart';
import 'query_string_encoder.dart';

/// Builds request URLs for a Payload CMS instance, such as `https://cms.example.com/api/posts/123?depth=1`.
///
/// Start with [setCollection], [setGlobal] or [setPath], then chain on the
/// returned [Endpoint]. Each start returns a new endpoint, so one builder can serve concurrent requests.
///
/// Used internally by [PayloadSDK].
class UrlBuilder
{
    final String _baseUrl;
    final QueryStringEncoder _encoder;

    /// Creates a new [UrlBuilder].
    ///
    /// [baseUrl] is the base URL of the Payload CMS instance (e.g. `https://cms.example.com`).
    /// Trailing slashes are removed; it is not otherwise parsed or validated.
    /// [strictEncoding] percent-encodes brackets and commas in query strings; `false` leaves `[`, `]` and `,` literal.
    UrlBuilder({required String baseUrl, required bool strictEncoding}) :
        _baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), ''),
        _encoder = QueryStringEncoder(strictEncoding: strictEncoding);

    /// Whether any path segment is `.` or `..`, which would point the request at another path.
    ///
    /// [segments] is the path segments to check.
    ///
    /// Returns `true` if a segment is `.` or `..`.
    static bool _hasDotSegment({required List<String> segments})
    {
        return segments.contains('.') || segments.contains('..');
    }

    /// Starts the URL of a `collection`.
    ///
    /// e.g. `posts` starts `{baseUrl}/api/posts`. The slug is percent-encoded.
    ///
    /// [slug] is the `collection` slug.
    ///
    /// Returns a new [Endpoint] instance.
    ///
    /// Throws an [ArgumentError] if the slug is empty, `.` or `..`.
    Endpoint setCollection({required String slug})
    {
        return setPath(path: '/api').addSegment(value: slug);
    }

    /// Starts the URL of a `global`.
    ///
    /// e.g. `header` starts `{baseUrl}/api/globals/header`. The slug is percent-encoded.
    ///
    /// [slug] is the `global` slug.
    ///
    /// Returns a new [Endpoint] instance.
    ///
    /// Throws an [ArgumentError] if the slug is empty, `.` or `..`.
    Endpoint setGlobal({required String slug})
    {
        return setPath(path: '/api/globals').addSegment(value: slug);
    }

    /// Starts a URL from any path on the Payload CMS instance.
    ///
    /// The path is appended to the base URL as written: it is not encoded, and `/api` is not added.
    ///
    /// [path] is the path to append (e.g. `/api/custom-endpoint`).
    ///
    /// Returns a new [Endpoint] instance.
    ///
    /// Throws an [ArgumentError] if a segment of the path is `.` or `..`, also when written with `%2e`.
    Endpoint setPath({required String path})
    {
        if (_hasDotSegment(segments: path.toPathSegments()))
        {
            throw ArgumentError("'$path' is not a valid path.");
        }

        return Endpoint(url: '$_baseUrl$path', encoder: _encoder);
    }
}

/// Builds the URL of a single request from path segments and query parameters.
///
/// Created by [UrlBuilder.setCollection], [UrlBuilder.setGlobal] and [UrlBuilder.setPath].
class Endpoint
{
    final QueryStringEncoder _encoder;
    String _url;
    QueryBuilder? _query;

    /// Creates a new [Endpoint].
    ///
    /// [url] is the URL to append segments to, without a query string, and
    /// [encoder] the [QueryStringEncoder] that serializes the query parameters.
    Endpoint({required String url, required QueryStringEncoder encoder}) :
        _url = url,
        _encoder = encoder;

    /// Appends one segment to the path.
    ///
    /// The value is percent-encoded, so a `/` inside it does not start another segment.
    ///
    /// Segments appear in the order they are added.
    ///
    /// [value] is the segment to append, not yet encoded, such as an ID or `"versions"`.
    ///
    /// Returns the current [Endpoint] instance.
    ///
    /// Throws an [ArgumentError] if the value is empty, `.` or `..`.
    Endpoint addSegment({required String value})
    {
        if (value.isEmpty || UrlBuilder._hasDotSegment(segments: <String>[value]))
        {
            throw ArgumentError("'$value' is not a valid slug, id or token.");
        }

        _url += '/${value.percentEncode()}';

        return this;
    }

    /// Sets the query parameters, replacing any set before.
    ///
    /// They always follow the path, wherever this is called in the chain.
    ///
    /// [query] is the [QueryBuilder] to serialize, or `null` for no query string.
    ///
    /// Returns the current [Endpoint] instance.
    Endpoint setQueryParameters({required QueryBuilder? query})
    {
        _query = query;

        return this;
    }

    /// Builds the final URL from the path and the query parameters.
    ///
    /// The query parameters are read when this is called. Spaces, tabs and line breaks at the end of the URL are removed.
    ///
    /// Returns the URL, with a query string if any parameters were configured.
    String build()
    {
        final query = _query;
        var url = _url;

        if (query != null)
        {
            url += _encoder.stringify(obj: query.build());
        }

        // [Uri] would encode whitespace at the end instead of dropping it.
        return url.replaceFirst(RegExp(r'[ \t\r\n]+$'), '');
    }
}
