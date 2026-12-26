import 'dart:typed_data';

/// Defines the shape of a file for Payload CMS `upload` collections.
abstract interface class IFileUpload
{
    /// The binary content of the file.
    Uint8List get content;

    /// The filename to use for the upload (e.g., "photo.jpg").
    String get fileName;

    /// The MIME type (e.g., "image/jpeg"). Defaults to `application/octet-stream`.
    String get mimeType;
}
