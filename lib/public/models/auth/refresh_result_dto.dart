import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';
import '../collection/document_dto.dart';

/// Represents the response from a Payload CMS `refresh-token` endpoint.
final class RefreshResultDTO
{
    /// The new JWT token.
    String refreshedToken = '';
    /// The token expiration as a Unix timestamp, in seconds.
    int exp = 0;
    /// The authenticated user document.
    DocumentDTO user = DocumentDTO();
    /// Whether the server also set the token as a cookie.
    bool setCookie = false;
    /// The authentication strategy in use.
    String strategy = '';

    /// Maps a plain JSON object into a [RefreshResultDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS `refresh-token` endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static RefreshResultDTO fromJson({required Map<String, Object?> json})
    {
        final dto = RefreshResultDTO();

        final refreshedTokenValue = json['refreshedToken'].tryConvertString();

        if (refreshedTokenValue != null)
        {
            dto.refreshedToken = refreshedTokenValue;
        }

        dto.exp = json['exp'].tryConvertInt() ?? dto.exp;

        final userObject = json['user'];

        if (userObject is Map<String, Object?>)
        {
            dto.user = DocumentDTO.fromJson(json: userObject);
        }

        final setCookieValue = json['setCookie'].tryConvertBool();

        if (setCookieValue != null)
        {
            dto.setCookie = setCookieValue;
        }

        final strategyValue = json['strategy'].tryConvertString();

        if (strategyValue != null)
        {
            dto.strategy = strategyValue;
        }

        return dto;
    }
}
