import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';
import '../collection/document_dto.dart';

/// Represents the response from a Payload CMS `login` endpoint.
final class LoginResultDTO
{
    /// The JWT token issued on login.
    String token = '';
    /// The token expiration as a Unix timestamp, in seconds.
    int exp = 0;
    /// The authenticated user document.
    DocumentDTO user = DocumentDTO();
    /// The message returned by the endpoint.
    String message = '';

    /// Maps a plain JSON object into a [LoginResultDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS `login` endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static LoginResultDTO fromJson({required Map<String, Object?> json})
    {
        final dto = LoginResultDTO();

        final tokenValue = json['token'].tryConvertString();

        if (tokenValue != null)
        {
            dto.token = tokenValue;
        }

        dto.exp = json['exp'].tryConvertInt() ?? dto.exp;

        final userObject = json['user'];

        if (userObject is Map<String, Object?>)
        {
            dto.user = DocumentDTO.fromJson(json: userObject);
        }

        final messageValue = json['message'].tryConvertString();

        if (messageValue != null)
        {
            dto.message = messageValue;
        }

        return dto;
    }
}
