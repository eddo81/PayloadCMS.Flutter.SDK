import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';

/// Represents a simple message response from Payload CMS.
///
/// Used by `forgot-password`, `verify-email`, `logout`,
/// and `unlock` endpoints.
final class MessageDTO
{
    /// The message returned by the endpoint.
    String message = '';

    /// Maps a plain JSON object into a [MessageDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static MessageDTO fromJson({required Map<String, Object?> json})
    {
        final dto = MessageDTO();

        final messageValue = json['message'].tryConvertString();

        if (messageValue != null)
        {
            dto.message = messageValue;
        }

        return dto;
    }
}
