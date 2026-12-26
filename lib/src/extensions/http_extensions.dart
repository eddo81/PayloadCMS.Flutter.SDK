import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Puts headers into a request.
extension HttpExtensions on http.BaseRequest
{
    /// Adds the headers to this request.
    ///
    /// Spaces, tabs and line breaks at either end of a value are removed.
    ///
    /// [headers] is the headers to add.
    void addHeaders({required Map<String, String> headers})
    {
        for (final entry in headers.entries)
        {
            final value = entry.value.replaceAll(RegExp(r'^[ \t\r\n]+|[ \t\r\n]+$'), '');

            this.headers[entry.key] = value;
        }
    }
}

/// Puts a file and its data into an upload request.
extension HttpMultipartExtensions on http.MultipartRequest
{
    /// Adds a file part to this request.
    ///
    /// A MIME type that cannot be read is sent as `text/plain`. In the file name, a quote becomes `%22`, and a line break
    /// `%0D%0A`. Everything else is unchanged.
    ///
    /// [content] is the file's bytes, [fileName] the file name as the caller gave it, and
    /// [mimeType] the file's MIME type.
    void addFileContent({required Uint8List content, required String fileName, required String mimeType})
    {
        var mediaType = http.MediaType('text', 'plain');

        try
        {
            mediaType = http.MediaType.parse(mimeType);
        }
        on FormatException
        {
            // The type cannot be read: the part keeps text/plain.
        }

        // [http.MultipartFile] escapes the file name itself.
        files.add(http.MultipartFile.fromBytes('file', content, filename: fileName, contentType: mediaType));
    }

    /// Adds the document's data to this request, as the part named `_payload`.
    ///
    /// The part is sent as plain text, not marked as JSON.
    ///
    /// [json] is the document's data, as JSON text.
    void addDocumentContent({required String json})
    {
        fields['_payload'] = json;
    }
}

/// Encodes text for a request's URL, and splits a path into segments.
extension HttpTextExtensions on String
{
    /// Percent-encodes this text for use in a URL.
    ///
    /// Everything is encoded except letters, digits, `-`, `.`, `_` and `~`.
    String percentEncode()
    {
        // [Uri.encodeComponent] leaves these five characters as they are.
        return Uri.encodeComponent(this)
            .replaceAll('!', '%21')
            .replaceAll("'", '%27')
            .replaceAll('(', '%28')
            .replaceAll(')', '%29')
            .replaceAll('*', '%2A');
    }

    /// Splits this path into the segments [Uri] reads in it.
    ///
    /// Whitespace at the end and everything from the first `?` or `#` are left out, `\` separates segments as
    /// `/` does, and `%2e` is read as a dot. Nothing else is decoded.
    ///
    /// Returns the segments, including empty ones.
    List<String> toPathSegments()
    {
        final pathname = trimRight().split(RegExp(r'[?#]'))[0];

        return pathname.replaceAll(RegExp('%2e', caseSensitive: false), '.').split(RegExp(r'[/\\]'));
    }
}
