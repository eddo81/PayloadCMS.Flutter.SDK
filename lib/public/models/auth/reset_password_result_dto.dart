import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';
import '../collection/document_dto.dart';

/// Represents the response from a Payload CMS `reset-password` endpoint.
final class ResetPasswordResultDTO
{
    /// The user document after the password reset.
    DocumentDTO user = DocumentDTO();
    /// The JWT token issued after the reset, if any.
    String token = '';

    /// Maps a plain JSON object into a [ResetPasswordResultDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS `reset-password` endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static ResetPasswordResultDTO fromJson({required Map<String, Object?> json})
    {
        final dto = ResetPasswordResultDTO();

        final userObject = json['user'];

        if (userObject is Map<String, Object?>)
        {
            dto.user = DocumentDTO.fromJson(json: userObject);
        }

        final tokenValue = json['token'].tryConvertString();

        if (tokenValue != null)
        {
            dto.token = tokenValue;
        }

        return dto;
    }
}
