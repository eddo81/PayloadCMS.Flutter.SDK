import 'package:payload_cms_flutter_sdk/public/payload_sdk_error.dart';
import 'package:test/test.dart';

void main()
{
    // ── body is null or non-JSON ──────────────────────────────────

    test('result when body is null returns empty list', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: null);

        expect(error.result, isEmpty);
    });

    test('result when body is not json returns empty list', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: 'Internal Server Error');

        expect(error.result, isEmpty);
    });

    test('result when body has no errors key returns empty list', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"status":400}');

        expect(error.result, isEmpty);
    });

    test('result when errors array is empty returns empty list', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":[]}');

        expect(error.result, isEmpty);
    });

    test('result when body is json null returns empty list', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: 'null');

        expect(error.result, isEmpty);
    });

    // ── top-level message without an errors array ─────────────────

    test('result when body has only top level message has one entry with that message', ()
    {
        // Payload's answer to an unknown collection, global or route.
        final error = PayloadSDKError(statusCode: 404, body: r'{"message":"Route not found \"/api/post\""}');

        final entry = error.result.single;
        expect(entry.message, 'Route not found "/api/post"');
        expect(entry.name, isNull);
        expect(entry.field, isNull);
    });

    test('result top level message entry json holds only the message', ()
    {
        // Other top-level keys stay out of the entry; they are on body.
        final body = '{"message":"Unknown error","noJobsRemaining":true}';
        final error = PayloadSDKError(statusCode: 500, body: body);

        final entry = error.result.single;
        expect(entry.json, <String, Object?>{'message': 'Unknown error'});
    });

    test('result when errors is null and top level message present has one entry', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":null,"message":"Top level"}');

        expect(error.result.single.message, 'Top level');
    });

    test('result when errors is not an array and top level message present has one entry', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":{"message":"Nested"},"message":"Top level"}');

        expect(error.result.single.message, 'Top level');
    });

    test('result when errors array is empty ignores top level message', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":[],"message":"Top level"}');

        expect(error.result, isEmpty);
    });

    test('result when errors array has entries ignores top level message', ()
    {
        // A partly-failed bulk write carries both; only errors[] becomes entries.
        final body = '{"docs":[],"errors":[{"id":"a1","message":"Locked"}],"message":"Unable to update 1 out of 1 Posts"}';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.result.single.message, 'Locked');
    });

    test('result when top level message is not a string returns empty list', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"message":5}');

        expect(error.result, isEmpty);
    });

    // ── base fields ───────────────────────────────────────────────

    test('result populates name', ()
    {
        final body = '{"errors":[{"name":"ValidationError","message":"The following field is invalid: title"}]}';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.result, hasLength(1));
        expect(error.result[0].name, 'ValidationError');
    });

    test('result populates message', ()
    {
        final body = '{"errors":[{"name":"Forbidden","message":"You are not allowed to perform this action."}]}';
        final error = PayloadSDKError(statusCode: 403, body: body);

        expect(error.result[0].message, 'You are not allowed to perform this action.');
    });

    test('result populates field for mongoose validation items', ()
    {
        final body = '{"errors":[{"message":"Value must be unique","field":"email"}]}';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.result[0].field, 'email');
    });

    test('result null name when name absent', ()
    {
        final body = '{"errors":[{"message":"Something went wrong"}]}';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.result[0].name, isNull);
    });

    test('result null field when field absent', ()
    {
        final body = '{"errors":[{"name":"Forbidden","message":"No access."}]}';
        final error = PayloadSDKError(statusCode: 403, body: body);

        expect(error.result[0].field, isNull);
    });

    // ── json escape hatch ─────────────────────────────────────────

    test('result json contains raw entry', ()
    {
        final body = '''
            {
              "errors": [{
                "name": "ValidationError",
                "message": "The following field is invalid: title",
                "data": {
                  "collection": "posts",
                  "errors": [{ "message": "Required", "path": "title" }]
                }
              }]
            }
            ''';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.result[0].json.containsKey('data'), isTrue);
    });

    test('result json allows consumer to read data block', ()
    {
        final body = '''
            {
              "errors": [{
                "name": "ValidationError",
                "message": "The following field is invalid: title",
                "data": {
                  "collection": "posts",
                  "errors": [{ "message": "Required", "path": "title" }]
                }
              }]
            }
            ''';
        final error = PayloadSDKError(statusCode: 400, body: body);
        final data = error.result[0].json['data'] as Map<String, Object?>?;

        expect(data, isNotNull);
        expect(data!['collection'], 'posts');
    });

    // ── multiple errors ───────────────────────────────────────────

    test('result multiple items all populated', ()
    {
        final body = '''
            {
              "errors": [
                { "name": "Forbidden", "message": "No access." },
                { "message": "Something went wrong" }
              ]
            }
            ''';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.result.length, 2);
        expect(error.result[0].name, 'Forbidden');
        expect(error.result[1].name, isNull);
    });

    test('result skips null items in errors array', ()
    {
        final body = '''
            {
              "errors": [
                null,
                { "name": "Forbidden", "message": "No access." }
              ]
            }
            ''';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.result, hasLength(1));
        expect(error.result[0].name, 'Forbidden');
    });

    // ── body and serverStack passthrough ────────────────────────────────

    test('body is preserved verbatim', ()
    {
        final body = '{"errors":[{"name":"Forbidden","message":"No access."}]}';
        final error = PayloadSDKError(statusCode: 403, body: body);

        expect(error.body, body);
    });

    test('server stack is null when absent', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":[]}');

        expect(error.serverStack, isNull);
    });

    test('server stack is populated from body', ()
    {
        final body = r'{"errors":[],"stack":"Error\n    at Object.<anonymous>"}';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.serverStack, 'Error\n    at Object.<anonymous>');
    });

    // ── statusCode and message ────────────────────────────────────

    test('status code is set', ()
    {
        final error = PayloadSDKError(statusCode: 422);

        expect(error.statusCode, 422);
    });

    test('message defaults to status code message', ()
    {
        final error = PayloadSDKError(statusCode: 404);

        expect(error.message, '[PayloadSDKError] Request failed with status: 404');
    });

    test('message is first entry message when errors array has entries', ()
    {
        final body = '{"errors":[{"message":"First"},{"message":"Second"}]}';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.message, 'First');
    });

    test('message is top level message when body has no errors array', ()
    {
        final error = PayloadSDKError(statusCode: 404, body: r'{"message":"Route not found \"/api/post\""}');

        expect(error.message, 'Route not found "/api/post"');
    });

    test('message is empty when first entry message is empty', ()
    {
        // Only a missing message falls back, not an empty one.
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":[{"message":""}]}');

        expect(error.message, '');
    });

    test('message falls back to status code message when first entry has no message', ()
    {
        final body = '{"errors":[{"name":"APIError"},{"message":"Second"}]}';
        final error = PayloadSDKError(statusCode: 400, body: body);

        expect(error.message, '[PayloadSDKError] Request failed with status: 400');
    });

    test('message falls back to status code message when errors array is empty', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":[]}');

        expect(error.message, '[PayloadSDKError] Request failed with status: 400');
    });

    test('message falls back to status code message when body is not json', ()
    {
        // An HTML page, e.g. from a wrong base URL.
        final error = PayloadSDKError(statusCode: 404, body: '<html><body>Not Found</body></html>');

        expect(error.message, '[PayloadSDKError] Request failed with status: 404');
    });

    // ── result is read-only ───────────────────────────────────────

    test('result cannot be changed', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":[{"message":"First"}]}');

        expect(() => error.result.clear(), throwsUnsupportedError);
    });

    // ── toString ──────────────────────────────────────────────────

    test('to string returns the message', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '{"errors":[{"message":"First"}]}');

        expect(error.toString(), 'First');
    });
}
