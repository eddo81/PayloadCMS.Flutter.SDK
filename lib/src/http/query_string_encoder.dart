import '../extensions/http_extensions.dart';

/// Serializes nested objects into Payload CMS query strings.
///
/// Preserves Payload's bracketed syntax (e.g. `where[title][equals]=foo`)
/// while URL-encoding values. Square brackets `[]` and commas `,` are
/// percent-encoded with strict encoding, and left literal without it.
class QueryStringEncoder
{
    final bool _addQueryPrefix;
    final bool _strictEncoding;
    String get _prefix
    {
        return _addQueryPrefix ? '?' : '';
    }

    /// Creates a new [QueryStringEncoder].
    ///
    /// [addQueryPrefix] prefixes the output with `?`. Defaults to `true`.
    /// [strictEncoding] percent-encodes brackets and commas. Defaults to `true`; `false` leaves `[`, `]` and `,` literal.
    QueryStringEncoder({bool? addQueryPrefix, bool? strictEncoding}) :
        _addQueryPrefix = addQueryPrefix ?? true,
        _strictEncoding = strictEncoding ?? true;

    /// Converts an object into a Payload-compatible query string.
    ///
    /// Returns the query string of [obj] (prefixed with `?`), or an empty string.
    String stringify({required Map<String, Object?> obj})
    {
        final result = _serialize(obj: obj, parentKey: '') ?? '';

        if (result.isEmpty)
        {
            return '';
        }

        return '$_prefix$result';
    }

    /// Appends a bracketed key segment to a key path.
    ///
    /// Both [parentKey], the accumulated key path, and [segment] are already encoded.
    /// Returns the extended key path.
    String _bracket({required String parentKey, required String segment})
    {
        final openBracket = _safeEncode(value: '[');
        final closeBracket = _safeEncode(value: ']');

        return '$parentKey$openBracket$segment$closeBracket';
    }

    /// Encodes a string for safe query string inclusion.
    ///
    /// Without strict encoding, `[`, `]` and `,` in [value] are left literal.
    String _safeEncode({required String value})
    {
        final encoded = value.percentEncode();

        if (_strictEncoding)
        {
            return encoded;
        }

        return encoded
            .replaceAll('%5B', '[')
            .replaceAll('%5D', ']')
            .replaceAll('%2C', ',');
    }

    /// Recursively serializes an object into query string segments.
    ///
    /// [parentKey] is the accumulated key path (e.g. `where[title]`).
    /// Returns a query string fragment, or `null` if [obj] writes nothing.
    String? _serialize({required Map<String, Object?> obj, required String parentKey})
    {
        final segments = <String>[];

        for (final entry in obj.entries)
        {
            final value = entry.value;

            // Build the current key path, preserving bracket notation.
            var encodedKey = _safeEncode(value: entry.key);

            if (parentKey.isNotEmpty)
            {
                encodedKey = _bracket(parentKey: parentKey, segment: encodedKey);
            }

            // A null keeps its key and renders as an empty value. Dropping it would remove the
            // filter and return more documents than the caller asked for.
            if (value == null)
            {
                segments.add('$encodedKey=');
                continue;
            }

            // Handle primitive values first — these are terminal nodes in the structure.
            if (value is String || value is num || value is bool)
            {
                segments.add(_serializePrimitive(key: encodedKey, value: value));
                continue;
            }

            // Handle arrays recursively.
            if (value is List<Object?>)
            {
                _serializeArray(arr: value, parentKey: encodedKey, segments: segments);
                continue;
            }

            // Recursively serialize nested objects into query segments.
            if (value is Map<String, Object?>)
            {
                final nested = _serialize(obj: value, parentKey: encodedKey);
                if (nested != null)
                {
                    segments.add(nested);
                }
            }
        }

        final joined = segments.join('&');
        return joined.isEmpty ? null : joined;
    }

    /// Serializes an array using index-based notation.
    ///
    /// An empty array is written as its key followed by `[]`, with no value.
    /// [parentKey] is the current key path (e.g. `where[tags]`).
    /// The segments of [arr] are appended to [segments].
    void _serializeArray({required List<Object?> arr, required String parentKey, required List<String> segments})
    {
        if (arr.isEmpty)
        {
            segments.add(_bracket(parentKey: parentKey, segment: ''));
            return;
        }

        for (var i = 0; i < arr.length; i++)
        {
            final value = arr[i];
            final elementKey = _bracket(parentKey: parentKey, segment: '$i');

            // A null keeps its key and renders as an empty value.
            if (value == null)
            {
                segments.add('$elementKey=');
                continue;
            }

            // Handle primitive values first — these are terminal nodes in the structure.
            if (value is String || value is num || value is bool)
            {
                segments.add(_serializePrimitive(key: elementKey, value: value));
                continue;
            }

            // Handle nested arrays recursively.
            if (value is List<Object?>)
            {
                _serializeArray(arr: value, parentKey: elementKey, segments: segments);
                continue;
            }

            // Recursively serialize nested objects into query segments.
            if (value is Map<String, Object?>)
            {
                final nested = _serialize(obj: value, parentKey: elementKey);
                if (nested != null)
                {
                    segments.add(nested);
                }
            }
        }
    }

    /// Serializes a primitive into a `key=value` pair.
    ///
    /// [key] is the full key path (e.g. `where[title][equals]`), and [value] a string, number or boolean.
    String _serializePrimitive({required String key, required Object value})
    {
        var text = value.toString();

        // A whole number held as a double is written without its fraction.
        if (value is double && text.endsWith('.0'))
        {
            text = text.substring(0, text.length - 2);
        }

        return '$key=${_safeEncode(value: text)}';
    }
}
