import 'package:meta/meta.dart';

import '../../../src/extensions/json_extensions.dart';
import '../collection/document_dto.dart';

/// Represents the response from a Payload CMS `me` endpoint.
final class MeResultDTO
{
    /// The authenticated user, or `null` when the request is not authenticated.
    DocumentDTO? user;
    /// The active JWT token.
    String token = '';
    /// The token expiration as a Unix timestamp, in seconds.
    int exp = 0;
    /// The collection the user belongs to.
    String collection = '';
    /// The authentication strategy in use.
    String strategy = '';
    /// The message returned by the endpoint.
    String message = '';

    /// Maps a plain JSON object into a [MeResultDTO].
    ///
    /// [json] is the raw JSON from a Payload CMS `me` endpoint.
    ///
    /// Returns a populated instance.
    @internal
    static MeResultDTO fromJson({required Map<String, Object?> json})
    {
        final dto = MeResultDTO();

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

        dto.exp = json['exp'].tryConvertInt() ?? dto.exp;

        final collectionValue = json['collection'].tryConvertString();

        if (collectionValue != null)
        {
            dto.collection = collectionValue;
        }

        final strategyValue = json['strategy'].tryConvertString();

        if (strategyValue != null)
        {
            dto.strategy = strategyValue;
        }

        final messageValue = json['message'].tryConvertString();

        if (messageValue != null)
        {
            dto.message = messageValue;
        }

        return dto;
    }
}
