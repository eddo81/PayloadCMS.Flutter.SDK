import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';

/// Represents a total document count from a Payload CMS collection.
final class TotalDocsDTO
{
    /// The total number of documents matching the query.
    int totalDocs = 0;

    /// Maps a plain JSON object into a [TotalDocsDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS count endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static TotalDocsDTO fromJson({required Map<String, Object?> json})
    {
        final dto = TotalDocsDTO();

        dto.totalDocs = json['totalDocs'].tryConvertInt() ?? dto.totalDocs;

        return dto;
    }
}
