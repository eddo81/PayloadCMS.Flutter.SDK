import 'dart:convert';

/// Converts any value into a JSON tree.
///
/// A JSON tree is made of plain Dart values: `Map<String, Object?>`, `List<Object?>`, [String],
/// [num], [bool] and `null`.
extension JsonExtensions on Object?
{
    /// Converts this value into a new JSON tree.
    ///
    /// A [DateTime] becomes a UTC instant with millisecond precision ending in `Z`, and a
    /// [BigInt] its digits as text.
    ///
    /// Throws a [JsonUnsupportedObjectError] if a value cannot be written as JSON, such as `NaN`
    /// or infinity, and a [JsonCyclicError] if a value contains itself.
    Object? toNode()
    {
        return jsonDecode(jsonEncode(this, toEncodable: _toNodeEncodable));
    }
}

/// Reads values from a JSON tree.
extension JsonNodeExtensions on Object?
{
    /// Attempts to read a JSON number as an [int].
    ///
    /// A fraction is truncated.
    ///
    /// Returns the integer value, or `null` if this value is not a finite number.
    int? tryConvertInt()
    {
        final value = this;

        if (value is! num || !value.isFinite)
        {
            return null;
        }

        return value.toInt();
    }

    /// Attempts to read a JSON string.
    ///
    /// Returns the string, or `null` if this value is not a string.
    String? tryConvertString()
    {
        final value = this;

        if (value is! String)
        {
            return null;
        }

        return value;
    }

    /// Attempts to read a JSON boolean.
    ///
    /// Returns the boolean, or `null` if this value is not `true` or `false`.
    bool? tryConvertBool()
    {
        final value = this;

        if (value is! bool)
        {
            return null;
        }

        return value;
    }

    /// Attempts to read a document's id, which is a JSON string or number.
    ///
    /// A whole number is written without a fraction, so `3.0` gives `3`.
    ///
    /// Returns the id as text, or `null` if this value is neither a string nor a number.
    String? tryConvertId()
    {
        final value = this;

        if (value is num)
        {
            final text = value.toString();

            if (value is double && text.endsWith('.0'))
            {
                return text.substring(0, text.length - 2);
            }

            return text;
        }

        return value.tryConvertString();
    }

    /// Attempts to read a date from a JSON string.
    ///
    /// A date ending in `Z` is read as UTC.
    ///
    /// Returns the date, or `null` if this value is not a string that holds one.
    DateTime? tryConvertDate()
    {
        final text = tryConvertString();

        if (text == null)
        {
            return null;
        }

        return DateTime.tryParse(text);
    }
}

/// Writes a request's data as JSON.
extension JsonDataExtensions on Map<String, Object?>
{
    /// Serializes this map into a JSON string.
    ///
    /// A [DateTime] is written as a UTC instant with millisecond precision ending in `Z`.
    ///
    /// Throws a [JsonUnsupportedObjectError] if a value cannot be written as JSON, such as `NaN`,
    /// infinity or a [BigInt], and a [JsonCyclicError] if a value contains itself.
    String toJsonString()
    {
        return jsonEncode(this, toEncodable: _toEncodable);
    }
}

/// Reads a JSON object from text.
extension JsonTextExtensions on String
{
    /// Parses this JSON string into a JSON object.
    ///
    /// A key that appears more than once keeps its last value.
    ///
    /// Returns the parsed object, or `null` if the root is not a JSON object.
    ///
    /// Throws a [FormatException] if the JSON is malformed.
    Map<String, Object?>? parseJson()
    {
        final value = jsonDecode(this);

        if (value is! Map<String, Object?>)
        {
            return null;
        }

        return value;
    }
}

/// Converts a value [jsonEncode] cannot write itself, for a JSON tree.
///
/// A [BigInt] is written as its digits. Every other value is converted by [_toEncodable].
Object? _toNodeEncodable(Object? value)
{
    if (value is BigInt)
    {
        return value.toString();
    }

    return _toEncodable(value);
}

/// Converts a value [jsonEncode] cannot write itself.
///
/// A [DateTime] is written as a UTC ISO 8601 instant, with the fractional part cut to three
/// digits. Any other object is written as the result of its `toJson` method.
Object? _toEncodable(Object? value)
{
    if (value is DateTime)
    {
        final universalValue = DateTime.fromMillisecondsSinceEpoch(value.millisecondsSinceEpoch, isUtc: true);

        return universalValue.toIso8601String();
    }

    return (value as dynamic).toJson();
}
