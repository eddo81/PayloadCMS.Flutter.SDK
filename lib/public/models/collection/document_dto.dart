import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';

/// Represents a Payload CMS document.
///
/// The [json] field retains the document's full raw JSON so
/// user-defined fields remain accessible without the
/// DTO modeling every possible schema.
final class DocumentDTO
{
    /// The document's full raw JSON.
    Map<String, Object?> json = <String, Object?>{};
    /// The document ID.
    String id = '';
    /// The UTC timestamp the document was created, if present.
    DateTime? createdAt;
    /// The UTC timestamp the document was last updated, if present.
    DateTime? updatedAt;

    /// Maps a plain JSON object into a [DocumentDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static DocumentDTO fromJson({required Map<String, Object?> json})
    {
        final dto = DocumentDTO();

        dto.json = json;

        final idValue = json['id'].tryConvertId();

        if (idValue != null)
        {
            dto.id = idValue;
        }

        dto.createdAt = json['createdAt'].tryConvertDate();
        dto.updatedAt = json['updatedAt'].tryConvertDate();

        return dto;
    }
}
