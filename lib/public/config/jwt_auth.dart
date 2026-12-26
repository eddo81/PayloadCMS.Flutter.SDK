import '../../src/contracts/i_auth_credential.dart';

/// Authenticates with a Payload CMS JWT.
///
/// Sets the `Authorization` header to: `Bearer {token}`
///
/// See https://payloadcms.com/docs/authentication/token-data
class JwtAuth implements IAuthCredential
{
    final String _token;

    /// [token] is the JWT bearer token.
    JwtAuth({required String token}) :
        _token = token;

    @override
    void apply({required Map<String, String> headers})
    {
        headers['Authorization'] = 'Bearer $_token';
    }
}
