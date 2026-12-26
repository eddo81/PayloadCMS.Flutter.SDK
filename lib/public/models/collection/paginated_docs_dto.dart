import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';
import 'document_dto.dart';

/// Represents a paginated collection of Payload CMS documents.
final class PaginatedDocsDTO
{
    /// The documents in the current page.
    List<DocumentDTO> docs = <DocumentDTO>[];
    /// Whether a next page exists.
    bool hasNextPage = false;
    /// Whether a previous page exists.
    bool hasPrevPage = false;
    /// The maximum number of documents per page.
    int limit = 10;
    /// The total number of documents matching the query.
    int totalDocs = 0;
    /// The total number of pages.
    int totalPages = 1;
    /// The current page number.
    int? page;
    /// The next page number, if one exists.
    int? nextPage;
    /// The previous page number, if one exists.
    int? prevPage;
    /// The 1-based position, in the whole result, of the first document on this page.
    int pagingCounter = 1;

    /// Maps a paginated JSON response into a [PaginatedDocsDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static PaginatedDocsDTO fromJson({required Map<String, Object?> json})
    {
        final dto = PaginatedDocsDTO();

        final docList = json['docs'];

        if (docList is List<Object?>)
        {
            for (final item in docList)
            {
                if (item is Map<String, Object?>)
                {
                    dto.docs.add(DocumentDTO.fromJson(json: item));
                }
            }
        }

        final hasNextPageValue = json['hasNextPage'].tryConvertBool();

        if (hasNextPageValue != null)
        {
            dto.hasNextPage = hasNextPageValue;
        }

        final hasPrevPageValue = json['hasPrevPage'].tryConvertBool();

        if (hasPrevPageValue != null)
        {
            dto.hasPrevPage = hasPrevPageValue;
        }

        dto.limit = json['limit'].tryConvertInt() ?? dto.limit;
        dto.totalDocs = json['totalDocs'].tryConvertInt() ?? dto.totalDocs;
        dto.totalPages = json['totalPages'].tryConvertInt() ?? dto.totalPages;
        dto.page = json['page'].tryConvertInt();
        dto.nextPage = json['nextPage'].tryConvertInt();
        dto.prevPage = json['prevPage'].tryConvertInt();
        dto.pagingCounter = json['pagingCounter'].tryConvertInt() ?? dto.pagingCounter;

        return dto;
    }
}
