import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';

/// Represents a per-document error within a bulk write operation response.
///
/// Documents that could not be written are reported here, alongside any documents that were.
final class BulkOperationErrorDTO
{
    /// The ID of the document that failed.
    String id = '';
    /// The error message.
    String message = '';

    /// Maps a plain JSON object into a [BulkOperationErrorDTO].
    ///
    /// [json] is the raw JSON of the entry.
    ///
    /// Returns a populated instance.
    @internal
    static BulkOperationErrorDTO fromJson({required Map<String, Object?> json})
    {
        final dto = BulkOperationErrorDTO();

        final idValue = json['id'].tryConvertId();

        if (idValue != null)
        {
            dto.id = idValue;
        }

        final messageValue = json['message'].tryConvertString();

        if (messageValue != null)
        {
            dto.message = messageValue;
        }

        return dto;
    }
}
