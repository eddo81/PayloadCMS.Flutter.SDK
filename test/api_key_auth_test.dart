import 'package:payload_cms_flutter_sdk/public/config/api_key_auth.dart';
import 'package:test/test.dart';

void main()
{
    test('api key auth should set authorization header in payload cms format', ()
    {
        final auth = ApiKeyAuth(collectionSlug: 'users', apiKey: 'abc123');
        final headers = <String, String>{};

        auth.apply(headers: headers);

        expect(headers['Authorization'], 'users API-Key abc123');
    });

    test('api key auth should overwrite an existing authorization header', ()
    {
        final auth = ApiKeyAuth(collectionSlug: 'users', apiKey: 'abc123');
        final headers = <String, String>
        {
            'Authorization': 'Bearer old-token'
        };

        auth.apply(headers: headers);

        expect(headers['Authorization'], 'users API-Key abc123');
    });

    test('api key auth should preserve other headers', ()
    {
        final auth = ApiKeyAuth(collectionSlug: 'users', apiKey: 'abc123');
        final headers = <String, String>
        {
            'Accept': 'application/json',
            'X-Custom': 'value'
        };

        auth.apply(headers: headers);

        expect(headers['Accept'], 'application/json');
        expect(headers['X-Custom'], 'value');
        expect(headers['Authorization'], 'users API-Key abc123');
    });

    test('api key auth should use collection slug and key values as provided', ()
    {
        final auth = ApiKeyAuth(collectionSlug: 'admin-users', apiKey: 'key-with-dashes-123');
        final headers = <String, String>{};

        auth.apply(headers: headers);

        expect(headers['Authorization'], 'admin-users API-Key key-with-dashes-123');
    });
}
