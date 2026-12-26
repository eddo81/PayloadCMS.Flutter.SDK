import 'package:http/http.dart' as http;

import '../../public/enums/http_method.dart';
import '../contracts/i_file_upload.dart';
import '../extensions/http_extensions.dart';
import '../extensions/json_extensions.dart';

/// Constructs the multipart request of a file upload.
///
/// Payload CMS expects a part named `file`, with the file, and one named `_payload`,
/// with the document's data as JSON text.
abstract final class FormDataBuilder
{
    /// Builds the multipart request from a file and its document's data.
    ///
    /// [method] is the HTTP method, [url] the address to send to, [file] the file to upload, and
    /// [data] the document's data. The request is cancelled when [abortTrigger] completes.
    ///
    /// Returns the multipart request, without headers of its own.
    ///
    /// Throws a [JsonUnsupportedObjectError] if a value cannot be written as JSON, such as `NaN`,
    /// infinity or a [BigInt], and a [JsonCyclicError] if a value contains itself.
    static http.AbortableMultipartRequest build({required HttpMethod method, required String url, required IFileUpload file, required Map<String, Object?> data, Future<void>? abortTrigger})
    {
        final request = http.AbortableMultipartRequest(method.value, Uri.parse(url), abortTrigger: abortTrigger);

        request.addFileContent(content: file.content, fileName: file.fileName, mimeType: file.mimeType);

        request.addDocumentContent(json: data.toJsonString());

        return request;
    }
}
