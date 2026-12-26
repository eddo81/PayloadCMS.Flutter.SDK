import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';

/// Represents one entry in the `errors[]` array from a failed Payload CMS response, or the
/// response's top-level `message` when it has no `errors` array.
///
/// Payload's error response shape is intentionally dynamic — [name], [message],
/// and [field] are modeled when present. The raw [json] property gives
/// access to the full entry, including the `data` block present on `ValidationError`
/// and `APIError` responses, which consumers can inspect and map to their own types.
final class RequestErrorDTO
{
    /// The full raw JSON for this entry; `{ "message": … }` for an entry made from a
    /// top-level `message`.
    Map<String, Object?> json = <String, Object?>{};

    /// The error class name from the wire format, if present
    /// (e.g. `"ValidationError"`, `"QueryError"`).
    /// Sourced from `errors[n].name`.
    String? name;

    /// The human-readable error message. Sourced from `errors[n].message`, or the top-level `message`.
    String? message;

    /// The field path associated with the error, if present.
    /// Sourced from `errors[n].field` — set on Mongoose validation error items only.
    String? field;

    /// Maps a plain JSON object into a [RequestErrorDTO].
    ///
    /// [json] is the raw JSON of the entry.
    ///
    /// Returns a populated instance.
    @internal
    static RequestErrorDTO fromJson({required Map<String, Object?> json})
    {
        final dto = RequestErrorDTO();

        dto.json = json;

        final nameValue = json['name'].tryConvertString();

        if (nameValue != null)
        {
            dto.name = nameValue;
        }

        final messageValue = json['message'].tryConvertString();

        if (messageValue != null)
        {
            dto.message = messageValue;
        }

        final fieldValue = json['field'].tryConvertString();

        if (fieldValue != null)
        {
            dto.field = fieldValue;
        }

        return dto;
    }
}
