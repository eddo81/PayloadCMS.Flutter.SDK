import '../enums/http_method.dart';
import '../query/query_builder.dart';
import '../upload/file_upload.dart';

/// Options object for `PayloadSDK.request`.
final class RequestConfig
{
    /// The HTTP method to use.
    final HttpMethod method;

    /// URL path appended to the base URL (e.g. `/api/custom-endpoint`).
    ///
    /// It must not have a `.` or `..` segment.
    final String path;

    /// Optional JSON body to send.
    final Map<String, Object?>? body;

    /// Optional [QueryBuilder] for query parameters.
    final QueryBuilder? query;

    /// Optional [FileUpload].
    ///
    /// When set, the request is sent as multipart, with [body] as its data.
    final FileUpload? file;

    /// Optional headers for this request only.
    ///
    /// They override the custom headers and the credential on any name they share, matched case-insensitively.
    final Map<String, String>? headers;

    /// Creates a new [RequestConfig].
    ///
    /// Only [method] and [path] are required.
    RequestConfig({required this.method, required this.path, this.body, this.query, this.file, this.headers});
}
