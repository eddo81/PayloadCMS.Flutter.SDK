import '../../src/contracts/i_auth_credential.dart';

/// Authenticates with a Payload CMS API key.
///
/// Sets the `Authorization` header to:
/// `{collectionSlug} API-Key {apiKey}`
///
/// See https://payloadcms.com/docs/authentication/api-keys
class ApiKeyAuth implements IAuthCredential
{
    final String _collectionSlug;
    final String _apiKey;

    /// [collectionSlug] is the slug of the auth-enabled collection (e.g. `users`), and
    /// [apiKey] the API key to authenticate with.
    ApiKeyAuth({required String collectionSlug, required String apiKey}) :
        _collectionSlug = collectionSlug,
        _apiKey = apiKey;

    @override
    void apply({required Map<String, String> headers})
    {
        headers['Authorization'] = '$_collectionSlug API-Key $_apiKey';
    }
}
