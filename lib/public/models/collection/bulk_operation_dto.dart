import 'package:meta/meta.dart';

import '../errors/bulk_operation_error_dto.dart';
import 'document_dto.dart';

/// Represents the result of a bulk write operation (update or delete).
/// Maps to Payload CMS's `BulkOperationResult` response shape.
final class BulkOperationDTO
{
    /// The documents that were successfully affected.
    List<DocumentDTO> docs = <DocumentDTO>[];
    /// Any per-document errors that occurred during the operation.
    List<BulkOperationErrorDTO> errors = <BulkOperationErrorDTO>[];

    /// Maps a plain JSON object into a [BulkOperationDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static BulkOperationDTO fromJson({required Map<String, Object?> json})
    {
        final dto = BulkOperationDTO();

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

        final errorList = json['errors'];

        if (errorList is List<Object?>)
        {
            for (final item in errorList)
            {
                if (item is Map<String, Object?>)
                {
                    dto.errors.add(BulkOperationErrorDTO.fromJson(json: item));
                }
            }
        }

        return dto;
    }
}
