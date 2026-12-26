import 'dart:typed_data';

import '../../src/contracts/i_file_upload.dart';

/// Represents a file to upload to a Payload CMS `upload` collection.
///
/// Pass to the `file` parameter of `PayloadSDK.create`,
/// `PayloadSDK.updateById` or `PayloadSDK.update`, or to `RequestConfig.file`.
final class FileUpload implements IFileUpload
{
    static const String _defaultMimeType = 'application/octet-stream';

    /// The binary content of the file.
    @override
    final Uint8List content;

    /// The filename sent with the file part (e.g. `photo.jpg`).
    @override
    final String fileName;

    /// The MIME type sent with the file part.
    ///
    /// When not supplied, or empty, `application/octet-stream` is used — a multipart part with
    /// no declared type is read as `text/plain` by the server.
    @override
    final String mimeType;

    /// Initializes a new [FileUpload].
    ///
    /// [content] is the binary content of the file, [fileName] the filename to send, and
    /// [mimeType] the MIME type (e.g. `image/jpeg`).
    FileUpload({required this.content, required this.fileName, String? mimeType}) :
        mimeType = (mimeType == null || mimeType.isEmpty) ? _defaultMimeType : mimeType;
}
