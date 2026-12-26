import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:payload_cms_flutter_sdk/public/config/api_key_auth.dart';
import 'package:payload_cms_flutter_sdk/public/config/jwt_auth.dart';
import 'package:payload_cms_flutter_sdk/public/config/payload_sdk_config.dart';
import 'package:payload_cms_flutter_sdk/public/config/request_config.dart';
import 'package:payload_cms_flutter_sdk/public/enums/http_method.dart';
import 'package:payload_cms_flutter_sdk/public/extensions/query_builder_extensions.dart';
import 'package:payload_cms_flutter_sdk/public/payload_sdk.dart';
import 'package:payload_cms_flutter_sdk/public/payload_sdk_error.dart';
import 'package:payload_cms_flutter_sdk/public/query/query_builder.dart';
import 'package:payload_cms_flutter_sdk/public/upload/file_upload.dart';
import 'package:payload_cms_flutter_sdk/src/http/default_http_client.dart';
import 'package:payload_cms_flutter_sdk/src/http/url_builder.dart';
import 'package:test/test.dart';

import 'test_helpers.dart';

const _onePageOfPosts = '''
    {
      "docs": [{ "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }],
      "totalDocs": 1, "limit": 10, "totalPages": 1, "page": 1,
      "pagingCounter": 1, "hasPrevPage": false, "hasNextPage": false,
      "prevPage": null, "nextPage": null
    }
    ''';

const _createdDocJson = '''
    { "doc": { "id": "new1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
    ''';

// A partially-failing bulk operation is answered with 400, not 200 — the body shape below is
// the one Payload actually sends, captured from a live instance.
const _partialBulkFailure = '''
    {
      "docs": [
        { "id": "ok1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" },
        { "id": "ok2", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
      ],
      "errors": [
        { "id": "bad1", "message": "The following field is invalid: Parity Bulk Guard" }
      ],
      "message": "Something went wrong."
    }
    ''';

const _anonymousMe = '''
    { "user": null, "collection": "users", "token": "", "exp": 0 }
    ''';

/// Runs the action and returns the [PayloadSDKError] it throws.
Future<PayloadSDKError> _errorOf({required Future<Object?> Function() action}) async
{
    try
    {
        await action();
    }
    on PayloadSDKError catch (error)
    {
        return error;
    }

    throw TestFailure('Expected a PayloadSDKError.');
}

/// Nests a list in itself until it is the given number of levels deep.
Object _nestedList({required int levels})
{
    var deep = <Object?>[];

    for (var level = 1; level < levels; level++)
    {
        deep = <Object?>[deep];
    }

    return deep;
}

void main()
{
    // ── encoding configuration ──────────────────────────────────

    test('find with default config percent encodes brackets', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _onePageOfPosts);

        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'foo'));
        await mock.sdk.find(slug: 'posts', query: query);

        // The default is strict encoding, which is what qs-esm produces and what a Payload
        // developer sees in the official documentation.
        expect(mock.client.lastRequest!.url.toString(), contains('where%5Btitle%5D%5Bequals%5D=foo'));
    });

    test('find with strict encoding disabled leaves brackets literal', () async
    {
        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'foo,bar'));
        final url = UrlBuilder(baseUrl: 'http://localhost:3000', strictEncoding: false).setCollection(slug: 'posts').setQueryParameters(query: query).build();

        expect(url, 'http://localhost:3000/api/posts?where[title][equals]=foo,bar');

        final mock = SdkFactory.create(statusCode: 200, responseBody: _onePageOfPosts, config: PayloadSDKConfig(strictEncoding: false));

        await mock.sdk.find(slug: 'posts', query: query);

        // Uri encodes the brackets again, but leaves the comma.
        expect(mock.client.lastRequest!.url.toString(), contains('where%5Btitle%5D%5Bequals%5D=foo,bar'));
    });

    test('find returns paginated docs dto', () async
    {
        const json = '''
            {
              "docs": [{ "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }],
              "totalDocs": 1, "limit": 10, "totalPages": 1, "page": 1,
              "pagingCounter": 1, "hasPrevPage": false, "hasNextPage": false,
              "prevPage": null, "nextPage": null
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.find(slug: 'posts');

        expect(result.totalDocs, 1);
        expect(result.docs, hasLength(1));
        expect(result.docs[0].id, 'abc123');
        expect(mock.client.lastRequest!.method, 'GET');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts'));
    });

    // ── FindById ────────────────────────────────────────────────

    test('find by id returns document dto', () async
    {
        const json = '''
            { "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.findById(slug: 'posts', id: 'abc123');

        expect(result.id, 'abc123');
        expect(mock.client.lastRequest!.method, 'GET');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts/abc123'));
    });

    test('find by id numeric id is normalized to string', () async
    {
        // Postgres/SQLite adapters return numeric ids instead of Mongo-style strings.
        const json = '''
            { "id": 42, "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.findById(slug: 'posts', id: '42');

        expect(result.id, '42');
    });

    // ── Create ──────────────────────────────────────────────────

    test('create posts json body and returns document dto', () async
    {
        const json = '''
            { "doc": { "id": "new1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 201, responseBody: json);

        final data = <String, Object?>{'title': 'Hello'};
        final result = await mock.sdk.create(slug: 'posts', data: data);

        expect(result.id, 'new1');
        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts'));
    });

    test('create with draft query appends draft param to url', () async
    {
        // Draft writes: saving a draft requires ?draft=true on the POST (Payload v3 drafts).
        const json = '''
            { "doc": { "id": "new1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 201, responseBody: json);

        final data = <String, Object?>{'title': 'Hello'};
        final query = QueryBuilder().draft(value: true);
        await mock.sdk.create(slug: 'posts', data: data, query: query);

        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.query, contains('draft=true'));
    });

    test('create with a local date time in body sends utc instant ending in Z', () async
    {
        final mock = SdkFactory.create(statusCode: 201, responseBody: _createdDocJson);
        final data = <String, Object?>{'publishedAt': DateTime.utc(2026, 3, 15, 10, 30).toLocal()};

        await mock.sdk.create(slug: 'posts', data: data);

        expect(mock.client.lastBody, '{"publishedAt":"2026-03-15T10:30:00.000Z"}');
    });

    test('create with big int in body throws before sending', () async
    {
        final mock = SdkFactory.create(statusCode: 201, responseBody: _createdDocJson);
        final data = <String, Object?>{'views': BigInt.parse('12345678901234567890')};

        await expectLater(() => mock.sdk.create(slug: 'posts', data: data), throwsA(isA<JsonUnsupportedObjectError>()));

        expect(mock.client.lastRequest, isNull);
    });

    test('create with nan in body throws before sending', () async
    {
        final mock = SdkFactory.create(statusCode: 201, responseBody: _createdDocJson);
        final data = <String, Object?>{'views': double.nan};

        await expectLater(() => mock.sdk.create(slug: 'posts', data: data), throwsA(isA<JsonUnsupportedObjectError>()));

        expect(mock.client.lastRequest, isNull);
    });

    test('create with file and date time sends utc instant in payload part', () async
    {
        final mock = SdkFactory.create(statusCode: 201, responseBody: _createdDocJson);
        final data = <String, Object?>{'takenAt': DateTime.utc(2026, 3, 15, 10, 30)};
        final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png', mimeType: 'image/png');

        await mock.sdk.create(slug: 'media', data: data, file: file);

        final multipart = mock.client.lastRequest! as http.MultipartRequest;

        expect(multipart.fields['_payload'], '{"takenAt":"2026-03-15T10:30:00.000Z"}');
    });

    test('create with file sends multipart with plain string payload part', () async
    {
        final mock = SdkFactory.create(statusCode: 201, responseBody: _createdDocJson);
        final data = <String, Object?>{'alt': 'My image'};
        final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png', mimeType: 'image/png');

        await mock.sdk.create(slug: 'media', data: data, file: file);

        final multipart = mock.client.lastRequest! as http.MultipartRequest;
        final filePart = multipart.files.single;

        expect(filePart.field, 'file');
        expect(filePart.contentType.toString(), 'image/png');

        // _payload must be a plain string field, not an application/json part: some multipart
        // parsers treat typed parts as files.
        expect(mock.client.lastBody, contains('name="_payload"'));
        expect(mock.client.lastBody, isNot(contains('application/json')));
        expect(multipart.fields['_payload'], contains('My image'));
    });

    test('create with file and no mime type declares octet stream on the file part', () async
    {
        final mock = SdkFactory.create(statusCode: 201, responseBody: _createdDocJson);
        final data = <String, Object?>{'alt': 'My image'};
        final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png');

        await mock.sdk.create(slug: 'media', data: data, file: file);

        // A part with no Content-Type is read as text/plain by the server, which is then stored as
        // the document's mimeType. The file part must always declare something.
        expect(mock.client.lastBody, contains('content-type: application/octet-stream\r\n'));
    });

    void testSendsTheMimeType({required String mimeType, required String expected})
    {
        test('create with file sends the mime type with its parameters: $mimeType', () async
        {
            final mock = SdkFactory.create(statusCode: 201, responseBody: '{ "doc": { "id": "new1" } }');
            final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'a.txt', mimeType: mimeType);

            await mock.sdk.create(slug: 'media', data: <String, Object?>{}, file: file);

            expect(mock.client.lastBody, contains('content-type: $expected\r\n'));
        });
    }

    testSendsTheMimeType(mimeType: 'text/plain; charset=utf-8', expected: 'text/plain; charset=utf-8');
    testSendsTheMimeType(mimeType: 'image/png; foo=bar', expected: 'image/png; foo=bar');
    testSendsTheMimeType(mimeType: ' image/png ', expected: 'image/png');

    for (final mimeType in <String>['png', 'image/png\r\nX-Evil: 1'])
    {
        test('create with a mime type that cannot be read sends the file part as text/plain: ${jsonEncode(mimeType)}', () async
        {
            final mock = SdkFactory.create(statusCode: 201, responseBody: '{ "doc": { "id": "new1" } }');
            final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'a.png', mimeType: mimeType);

            await mock.sdk.create(slug: 'media', data: <String, Object?>{}, file: file);

            expect(mock.client.lastBody, contains('content-type: text/plain'));
            expect(mock.client.lastBody, isNot(contains('X-Evil')));
        });
    }

    void testEscapesTheFileName({required String fileName, required String expected})
    {
        test('create with file escapes quotes and line breaks in the file name: ${jsonEncode(fileName)}', () async
        {
            final mock = SdkFactory.create(statusCode: 201, responseBody: '{ "doc": { "id": "new1" } }');
            final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: fileName);

            await mock.sdk.create(slug: 'media', data: <String, Object?>{}, file: file);

            expect(mock.client.lastBody, contains('filename="$expected"\r\n'));
        });
    }

    testEscapesTheFileName(fileName: 'a"b.png', expected: 'a%22b.png');
    testEscapesTheFileName(fileName: '"a"', expected: '%22a%22');
    testEscapesTheFileName(fileName: 'a\rb.png', expected: 'a%0D%0Ab.png');
    testEscapesTheFileName(fileName: 'a\nb.png', expected: 'a%0D%0Ab.png');
    testEscapesTheFileName(fileName: 'a%22b.png', expected: 'a%22b.png');

    test('create with data 1000 levels deep sends it', () async
    {
        final mock = SdkFactory.create(statusCode: 201, responseBody: '{ "doc": { "id": "new1" } }');

        await mock.sdk.create(slug: 'posts', data: <String, Object?>{'x': _nestedList(levels: 999)});

        expect(mock.client.lastBody, contains('[' * 999));
    });

    test('find by id with a response nested 1000 levels deep reads it', () async
    {
        final json = '{ "id": "abc123", "x": ${'[' * 999}${']' * 999} }';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.findById(slug: 'posts', id: 'abc123');

        expect(result.id, 'abc123');
    });

    test('find with a where value 1000 levels deep sends it', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _onePageOfPosts);
        final deep = _nestedList(levels: 999);

        await mock.sdk.find(slug: 'posts', query: QueryBuilder().where(callback: (where) => where.field(field: 'x').isEqualTo(value: deep)));

        expect(mock.client.lastRequest, isNotNull);
    });

    // ── UpdateById ──────────────────────────────────────────────

    test('update by id patches document and returns dto', () async
    {
        const json = '''
            { "doc": { "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final data = <String, Object?>{'title': 'Updated'};
        final result = await mock.sdk.updateById(slug: 'posts', id: 'abc123', data: data);

        expect(result.id, 'abc123');
        expect(mock.client.lastRequest!.method, 'PATCH');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts/abc123'));
    });

    test('update by id with draft query appends draft param to url', () async
    {
        const json = '''
            { "doc": { "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final data = <String, Object?>{'title': 'Draft edit'};
        final query = QueryBuilder().draft(value: true);
        await mock.sdk.updateById(slug: 'posts', id: 'abc123', data: data, query: query);

        expect(mock.client.lastRequest!.method, 'PATCH');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts/abc123'));
        expect(mock.client.lastRequest!.url.query, contains('draft=true'));
    });

    // ── DeleteById ──────────────────────────────────────────────

    test('delete by id deletes document and returns dto', () async
    {
        const json = '''
            { "doc": { "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.deleteById(slug: 'posts', id: 'abc123');

        expect(result.id, 'abc123');
        expect(mock.client.lastRequest!.method, 'DELETE');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts/abc123'));
    });

    test('delete by id with trash query appends trash param to url', () async
    {
        // Permanently deleting an already soft-deleted document requires trash=true —
        // without it, the server can't even find a trashed document by ID (404).
        const json = '''
            { "doc": { "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final query = QueryBuilder().trash(value: true);
        await mock.sdk.deleteById(slug: 'posts', id: 'abc123', query: query);

        expect(mock.client.lastRequest!.method, 'DELETE');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts/abc123'));
        expect(mock.client.lastRequest!.url.query, contains('trash=true'));
    });

    // ── Update (bulk) ───────────────────────────────────────────

    test('update patches and returns bulk operation dto', () async
    {
        const json = '''
            {
              "docs": [{ "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }],
              "errors": []
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final data = <String, Object?>{'published': false};
        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'Hello'));
        final result = await mock.sdk.update(slug: 'posts', data: data, query: query);

        expect(result.docs, hasLength(1));
        expect(result.errors, isEmpty);
        expect(mock.client.lastRequest!.method, 'PATCH');
    });

    test('update when some documents fail returns the result instead of throwing', () async
    {
        final mock = SdkFactory.create(statusCode: 400, responseBody: _partialBulkFailure);

        final data = <String, Object?>{'published': false};
        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'Hello'));
        final result = await mock.sdk.update(slug: 'posts', data: data, query: query);

        // The documents that did update are the part a caller needs in order to recover.
        expect(result.docs.length, 2);
        expect(result.errors, hasLength(1));
        expect(result.errors[0].id, 'bad1');
    });

    test('delete when some documents fail returns the result instead of throwing', () async
    {
        final mock = SdkFactory.create(statusCode: 400, responseBody: _partialBulkFailure);

        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'Hello'));
        final result = await mock.sdk.delete(slug: 'posts', query: query);

        expect(result.docs.length, 2);
        expect(result.errors, hasLength(1));
    });

    test('update with an ordinary bad request still throws', () async
    {
        // No 'docs' key, so this is a rejected request rather than a partial result.
        const json = '{ "errors": [{ "message": "Missing \'where\' query." }] }';
        final mock = SdkFactory.create(statusCode: 400, responseBody: json);

        final data = <String, Object?>{'published': false};
        final query = QueryBuilder();

        final error = await _errorOf(action: () => mock.sdk.update(slug: 'posts', data: data, query: query));

        expect(error.statusCode, 400);
    });

    test('update with anon json bad request still throws', () async
    {
        // A proxy or gateway can answer with HTML. Inspecting the body must not turn this into a
        // parse failure or a silent success.
        const html = '<html><body>400 Bad Request</body></html>';
        final mock = SdkFactory.create(statusCode: 400, responseBody: html);

        final data = <String, Object?>{'published': false};
        final query = QueryBuilder();

        final error = await _errorOf(action: () => mock.sdk.update(slug: 'posts', data: data, query: query));

        expect(error.statusCode, 400);
    });

    // ── Delete (bulk) ───────────────────────────────────────────

    test('delete deletes and returns bulk operation dto', () async
    {
        const json = '''
            {
              "docs": [{ "id": "abc123", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }],
              "errors": []
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').contains(value: 'Test'));
        final result = await mock.sdk.delete(slug: 'posts', query: query);

        expect(result.docs, hasLength(1));
        expect(result.errors, isEmpty);
        expect(mock.client.lastRequest!.method, 'DELETE');
    });

    // ── Count ───────────────────────────────────────────────────

    test('count returns total docs', () async
    {
        const json = '{ "totalDocs": 42 }';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.count(slug: 'posts');

        expect(result.totalDocs, 42);
    });

    // ── FindGlobal ──────────────────────────────────────────────

    test('find global returns document dto', () async
    {
        const json = '''
            { "id": "g1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.findGlobal(slug: 'site-settings');

        expect(result.id, 'g1');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/globals/site-settings'));
    });

    test('find global with query appends params to url', () async
    {
        const json = '''
            { "id": "g1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final query = QueryBuilder().depth(value: 1).locale(value: 'sv');
        await mock.sdk.findGlobal(slug: 'site-settings', query: query);

        expect(mock.client.lastRequest!.url.query, contains('depth=1'));
        expect(mock.client.lastRequest!.url.query, contains('locale=sv'));
    });

    // ── UpdateGlobal ────────────────────────────────────────────

    test('update global posts and returns document dto', () async
    {
        const json = '''
            { "result": { "id": "g1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final data = <String, Object?>{'siteName': 'Test'};
        final result = await mock.sdk.updateGlobal(slug: 'site-settings', data: data);

        expect(result.id, 'g1');
        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/globals/site-settings'));
    });

    test('update global with draft query appends draft param to url', () async
    {
        const json = '''
            { "result": { "id": "g1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final data = <String, Object?>{'siteName': 'Draft name'};
        final query = QueryBuilder().draft(value: true);
        await mock.sdk.updateGlobal(slug: 'site-settings', data: data, query: query);

        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.query, contains('draft=true'));
    });

    // ── FindVersions ────────────────────────────────────────────

    test('find versions returns paginated docs dto', () async
    {
        const json = '''
            {
              "docs": [{ "id": "v1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }],
              "totalDocs": 1, "limit": 10, "totalPages": 1, "page": 1,
              "pagingCounter": 1, "hasPrevPage": false, "hasNextPage": false,
              "prevPage": null, "nextPage": null
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.findVersions(slug: 'posts');

        expect(result.docs, hasLength(1));
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts/versions'));
    });

    // ── FindVersionById ─────────────────────────────────────────

    test('find version by id returns document dto', () async
    {
        const json = '''
            { "id": "v1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.findVersionById(slug: 'posts', id: 'v1');

        expect(result.id, 'v1');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts/versions/v1'));
    });

    test('find version by id with trash query appends trash param to url', () async
    {
        const json = '''
            { "id": "v1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final query = QueryBuilder().trash(value: true);
        await mock.sdk.findVersionById(slug: 'posts', id: 'v1', query: query);

        expect(mock.client.lastRequest!.url.query, contains('trash=true'));
    });

    // ── RestoreVersion ──────────────────────────────────────────

    test('restore version posts and returns document dto', () async
    {
        const json = '''
            { "id": "v1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.restoreVersion(slug: 'posts', id: 'v1');

        expect(result.id, 'v1');
        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/posts/versions/v1'));
    });

    test('restore version with locale query appends param to url', () async
    {
        const json = '''
            { "id": "v1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final query = QueryBuilder().locale(value: 'sv');
        await mock.sdk.restoreVersion(slug: 'posts', id: 'v1', query: query);

        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.query, contains('locale=sv'));
    });

    // ── FindGlobalVersions ──────────────────────────────────────

    test('find global versions returns paginated docs dto', () async
    {
        const json = '''
            {
              "docs": [{ "id": "gv1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }],
              "totalDocs": 1, "limit": 10, "totalPages": 1, "page": 1,
              "pagingCounter": 1, "hasPrevPage": false, "hasNextPage": false,
              "prevPage": null, "nextPage": null
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.findGlobalVersions(slug: 'site-settings');

        expect(result.docs, hasLength(1));
        expect(mock.client.lastRequest!.url.toString(), contains('/api/globals/site-settings/versions'));
    });

    // ── FindGlobalVersionById ───────────────────────────────────

    test('find global version by id returns document dto', () async
    {
        const json = '''
            { "id": "gv1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.findGlobalVersionById(slug: 'site-settings', id: 'gv1');

        expect(result.id, 'gv1');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/globals/site-settings/versions/gv1'));
    });

    test('find global version by id with depth query appends param to url', () async
    {
        const json = '''
            { "id": "gv1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final query = QueryBuilder().depth(value: 2);
        await mock.sdk.findGlobalVersionById(slug: 'site-settings', id: 'gv1', query: query);

        expect(mock.client.lastRequest!.url.query, contains('depth=2'));
    });

    // ── RestoreGlobalVersion ────────────────────────────────────

    test('restore global version posts and returns document dto', () async
    {
        const json = '''
            { "doc": { "id": "gv1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.restoreGlobalVersion(slug: 'site-settings', id: 'gv1');

        expect(result.id, 'gv1');
        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/globals/site-settings/versions/gv1'));
    });

    test('restore global version with locale query appends param to url', () async
    {
        const json = '''
            { "doc": { "id": "gv1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final query = QueryBuilder().locale(value: 'sv');
        await mock.sdk.restoreGlobalVersion(slug: 'site-settings', id: 'gv1', query: query);

        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.query, contains('locale=sv'));
    });

    // ── Login ───────────────────────────────────────────────────

    test('login returns login result dto', () async
    {
        const json = '''
            {
              "message": "Auth Passed",
              "token": "tok123",
              "exp": 1700000000,
              "user": { "id": "u1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final credentials = <String, Object?>{'email': 'a@b.com', 'password': 'pass'};
        final result = await mock.sdk.login(slug: 'users', data: credentials);

        expect(result.token, 'tok123');
        expect(result.exp, 1700000000);
        expect(result.user.id, 'u1');
        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/users/login'));
    });

    // ── Me ──────────────────────────────────────────────────────

    test('me returns me result dto', () async
    {
        const json = '''
            {
              "user": { "id": "u1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" },
              "collection": "users",
              "token": "tok123",
              "exp": 1700000000
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.me(slug: 'users');

        expect(result.user, isNotNull);
        expect(result.user!.id, 'u1');
        expect(result.collection, 'users');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/users/me'));
    });

    test('me when not authenticated returns null user', () async
    {
        const json = '''
            { "user": null, "message": "Account" }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.me(slug: 'users');

        expect(result.user, isNull);
    });

    // ── RefreshToken ────────────────────────────────────────────

    test('refresh token returns refresh result dto', () async
    {
        const json = '''
            {
              "message": "Token refresh successful",
              "refreshedToken": "newtok",
              "exp": 1700000999,
              "user": { "id": "u1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.refreshToken(slug: 'users');

        expect(result.refreshedToken, 'newtok');
        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/users/refresh-token'));
    });

    // ── ForgotPassword ──────────────────────────────────────────

    test('forgot password returns message dto', () async
    {
        const json = '{ "message": "Success" }';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final data = <String, Object?>{'email': 'a@b.com'};
        final result = await mock.sdk.forgotPassword(slug: 'users', data: data);

        expect(result.message, 'Success');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/users/forgot-password'));
    });

    // ── ResetPassword ───────────────────────────────────────────

    test('reset password returns reset password result dto', () async
    {
        const json = '''
            {
              "token": "tok999",
              "user": { "id": "u1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" }
            }
            ''';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final data = <String, Object?>{'token': 'reset-tok', 'password': 'newpass'};
        final result = await mock.sdk.resetPassword(slug: 'users', data: data);

        expect(result.user.id, 'u1');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/users/reset-password'));
    });

    // ── Logout ──────────────────────────────────────────────────

    test('logout returns message dto', () async
    {
        const json = '{ "message": "You have been logged out successfully." }';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final result = await mock.sdk.logout(slug: 'users');

        expect(result.message, 'You have been logged out successfully.');
        expect(mock.client.lastRequest!.method, 'POST');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/users/logout'));
    });

    // ── Unlock ──────────────────────────────────────────────────

    test('unlock returns message dto', () async
    {
        const json = '{ "message": "Success" }';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final data = <String, Object?>{'email': 'a@b.com'};
        final result = await mock.sdk.unlock(slug: 'users', data: data);

        expect(result.message, 'Success');
        expect(mock.client.lastRequest!.url.toString(), contains('/api/users/unlock'));
    });

    // ── Every method ────────────────────────────────────────────

    final query = QueryBuilder().depth(value: 1);
    final data = <String, Object?>{'title': 'T'};
    final headers = <String, String>{'X-Tenant': 'acme'};
    final abortTrigger = Completer<void>().future;

    void testSendsEveryArgument({required String name, required Future<Object?> Function(PayloadSDK) call, required String expected, String expectedBody = ''})
    {
        test('every method sends all its arguments: $name', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

            await call(mock.sdk);

            final request = mock.client.lastRequest! as http.AbortableRequest;

            expect('${request.method} ${request.url}', expected.replaceFirst(' ', ' http://localhost:3000'));
            expect(mock.client.lastBody, expectedBody);
            expect(request.headers['Content-Type'], expectedBody.isEmpty ? isNull : 'application/json');
            expect(request.headers['X-Tenant'], 'acme');
            expect(request.abortTrigger, same(abortTrigger));
        });
    }

    testSendsEveryArgument(name: 'find', call: (sdk) => sdk.find(slug: 'posts', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/posts?depth=1');
    testSendsEveryArgument(name: 'findById', call: (sdk) => sdk.findById(slug: 'posts', id: '1', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/posts/1?depth=1');
    testSendsEveryArgument(name: 'create', call: (sdk) => sdk.create(slug: 'posts', data: data, query: query, headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/posts?depth=1', expectedBody: '{"title":"T"}');
    testSendsEveryArgument(name: 'delete', call: (sdk) => sdk.delete(slug: 'posts', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'DELETE /api/posts?depth=1');
    testSendsEveryArgument(name: 'deleteById', call: (sdk) => sdk.deleteById(slug: 'posts', id: '1', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'DELETE /api/posts/1?depth=1');
    testSendsEveryArgument(name: 'update', call: (sdk) => sdk.update(slug: 'posts', data: data, query: query, headers: headers, abortTrigger: abortTrigger), expected: 'PATCH /api/posts?depth=1', expectedBody: '{"title":"T"}');
    testSendsEveryArgument(name: 'updateById', call: (sdk) => sdk.updateById(slug: 'posts', id: '1', data: data, query: query, headers: headers, abortTrigger: abortTrigger), expected: 'PATCH /api/posts/1?depth=1', expectedBody: '{"title":"T"}');
    testSendsEveryArgument(name: 'count', call: (sdk) => sdk.count(slug: 'posts', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/posts/count?depth=1');
    testSendsEveryArgument(name: 'findGlobal', call: (sdk) => sdk.findGlobal(slug: 'header', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/globals/header?depth=1');
    testSendsEveryArgument(name: 'updateGlobal', call: (sdk) => sdk.updateGlobal(slug: 'header', data: data, query: query, headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/globals/header?depth=1', expectedBody: '{"title":"T"}');
    testSendsEveryArgument(name: 'findVersions', call: (sdk) => sdk.findVersions(slug: 'posts', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/posts/versions?depth=1');
    testSendsEveryArgument(name: 'findVersionById', call: (sdk) => sdk.findVersionById(slug: 'posts', id: '1', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/posts/versions/1?depth=1');
    testSendsEveryArgument(name: 'restoreVersion', call: (sdk) => sdk.restoreVersion(slug: 'posts', id: '1', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/posts/versions/1?depth=1');
    testSendsEveryArgument(name: 'findGlobalVersions', call: (sdk) => sdk.findGlobalVersions(slug: 'header', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/globals/header/versions?depth=1');
    testSendsEveryArgument(name: 'findGlobalVersionById', call: (sdk) => sdk.findGlobalVersionById(slug: 'header', id: '1', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/globals/header/versions/1?depth=1');
    testSendsEveryArgument(name: 'restoreGlobalVersion', call: (sdk) => sdk.restoreGlobalVersion(slug: 'header', id: '1', query: query, headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/globals/header/versions/1?depth=1');
    testSendsEveryArgument(name: 'login', call: (sdk) => sdk.login(slug: 'users', data: data, headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/users/login', expectedBody: '{"title":"T"}');
    testSendsEveryArgument(name: 'me', call: (sdk) => sdk.me(slug: 'users', headers: headers, abortTrigger: abortTrigger), expected: 'GET /api/users/me');
    testSendsEveryArgument(name: 'refreshToken', call: (sdk) => sdk.refreshToken(slug: 'users', headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/users/refresh-token');
    testSendsEveryArgument(name: 'forgotPassword', call: (sdk) => sdk.forgotPassword(slug: 'users', data: data, headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/users/forgot-password', expectedBody: '{"title":"T"}');
    testSendsEveryArgument(name: 'resetPassword', call: (sdk) => sdk.resetPassword(slug: 'users', data: data, headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/users/reset-password', expectedBody: '{"title":"T"}');
    testSendsEveryArgument(name: 'verifyEmail', call: (sdk) => sdk.verifyEmail(slug: 'users', token: 'abc', headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/users/verify/abc');
    testSendsEveryArgument(name: 'logout', call: (sdk) => sdk.logout(slug: 'users', headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/users/logout');
    testSendsEveryArgument(name: 'unlock', call: (sdk) => sdk.unlock(slug: 'users', data: data, headers: headers, abortTrigger: abortTrigger), expected: 'POST /api/users/unlock', expectedBody: '{"title":"T"}');

    void testUploadSendsEveryArgument({required String name, required Future<Object?> Function(PayloadSDK, FileUpload) call, required String expectedBody})
    {
        test('every upload sends all its arguments: $name', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');
            final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png', mimeType: 'image/png');

            await call(mock.sdk, file);

            final request = mock.client.lastRequest! as http.AbortableMultipartRequest;

            expect(request.fields['_payload'], expectedBody);
            expect(request.files.single.filename, 'photo.png');
            expect(request.abortTrigger, same(abortTrigger));
        });
    }

    testUploadSendsEveryArgument(name: 'create', call: (sdk, file) => sdk.create(slug: 'media', data: data, file: file, abortTrigger: abortTrigger), expectedBody: '{"title":"T"}');
    testUploadSendsEveryArgument(name: 'update', call: (sdk, file) => sdk.update(slug: 'media', data: data, query: query, file: file, abortTrigger: abortTrigger), expectedBody: '{"title":"T"}');
    testUploadSendsEveryArgument(name: 'updateById', call: (sdk, file) => sdk.updateById(slug: 'media', id: '1', data: data, file: file, abortTrigger: abortTrigger), expectedBody: '{"title":"T"}');
    testUploadSendsEveryArgument(name: 'request', call: (sdk, file) => sdk.request(config: RequestConfig(method: HttpMethod.post, path: '/api/media', body: data, file: file), abortTrigger: abortTrigger), expectedBody: '{"title":"T"}');
    testUploadSendsEveryArgument(name: 'request without a body', call: (sdk, file) => sdk.request(config: RequestConfig(method: HttpMethod.post, path: '/api/media', file: file), abortTrigger: abortTrigger), expectedBody: '{}');

    test('request passes on its body type and abort trigger', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

        await mock.sdk.request(config: RequestConfig(method: HttpMethod.post, path: '/api/custom', body: data), abortTrigger: abortTrigger);

        final request = mock.client.lastRequest! as http.AbortableRequest;

        expect(request.headers['Content-Type'], 'application/json');
        expect(request.abortTrigger, same(abortTrigger));
    });

    // ── Request escape hatch ────────────────────────────────────

    test('request get returns response as received', () async
    {
        const json = '{ "docs": [] }';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final config = RequestConfig(method: HttpMethod.get, path: '/api/posts');
        final response = await mock.sdk.request(config: config);

        expect(response.statusCode, 200);
        expect(response.body, json);
        expect(mock.client.lastRequest!.method, 'GET');
    });

    test('request non success status throws payload sdk error', () async
    {
        const json = '{ "errors": [{ "message": "Not Found" }] }';
        final mock = SdkFactory.create(statusCode: 404, responseBody: json);

        final error = await _errorOf(action: () => mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: '/api/missing')));

        expect(error.statusCode, 404);
        expect(error.body, json);
        expect(error.result.single.message, 'Not Found');
        expect(error.response!.statusCode, 404);
    });

    test('request non success status with non json body throws payload sdk error', () async
    {
        const html = '<html><body>404</body></html>';
        final mock = SdkFactory.create(statusCode: 404, responseBody: html);

        final error = await _errorOf(action: () => mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: '/no-such-route')));

        expect(error.statusCode, 404);
        expect(error.body, html);
        expect(error.result, isEmpty);
    });

    test('request non success status leaves the body readable on the response', () async
    {
        const json = '{ "errors": [{ "message": "Forbidden" }] }';
        final mock = SdkFactory.create(statusCode: 403, responseBody: json);

        final error = await _errorOf(action: () => mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: '/api/posts')));

        expect(error.response!.body, json);
    });

    test('request success status returns the response unread', () async
    {
        const json = '{ "doc": {} }';
        final mock = SdkFactory.create(statusCode: 201, responseBody: json);

        final response = await mock.sdk.request(config: RequestConfig(method: HttpMethod.post, path: '/api/posts', body: <String, Object?>{}));

        expect(response.statusCode, 201);
        expect(response.body, json);
    });

    test('request without body or file sends no content', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

        await mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: '/api/posts'));

        expect(mock.client.lastBody, isEmpty);
        expect(mock.client.lastRequest!.headers.containsKey('Content-Type'), isFalse);
    });

    test('request put sends its method', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

        await mock.sdk.request(config: RequestConfig(method: HttpMethod.put, path: '/api/custom'));

        expect(mock.client.lastRequest!.method, 'PUT');
    });

    test('request with file sends multipart', () async
    {
        final mock = SdkFactory.create(statusCode: 201, responseBody: '{}');

        final file = FileUpload(content: Uint8List.fromList(<int>[1, 2, 3]), fileName: 'photo.png', mimeType: 'image/png');
        final body = <String, Object?>{'alt': 'A photo'};
        await mock.sdk.request(config: RequestConfig(method: HttpMethod.post, path: '/api/media', body: body, file: file));

        expect(mock.client.lastRequest, isA<http.MultipartRequest>());
        expect(mock.client.lastBody, contains('name="_payload"'));
        expect(mock.client.lastBody, contains('A photo'));
    });

    test('request post with body sends json', () async
    {
        const json = '{ "doc": { "id": "x1", "createdAt": "2024-01-01T00:00:00Z", "updatedAt": "2024-01-01T00:00:00Z" } }';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final requestBody = <String, Object?>{'title': 'Hello'};
        final config = RequestConfig(method: HttpMethod.post, path: '/api/posts', body: requestBody);
        await mock.sdk.request(config: config);

        expect(mock.client.lastRequest!.method, 'POST');
        final responseBody = mock.client.lastBody;
        expect(responseBody, contains('Hello'));
    });

    test('request with query appends query string', () async
    {
        const json = '{ "docs": [] }';
        final mock = SdkFactory.create(statusCode: 200, responseBody: json);

        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'Test'));
        final config = RequestConfig(method: HttpMethod.get, path: '/api/posts', query: query);
        await mock.sdk.request(config: config);

        expect(mock.client.lastRequest!.url.query, contains('where'));
    });

    // ── PayloadSDKError ────────────────────────────────────────────

    test('find non ok response throws payload sdk error', () async
    {
        const json = '{ "errors": [{ "message": "Not found" }] }';
        final mock = SdkFactory.create(statusCode: 404, responseBody: json);

        final error = await _errorOf(action: () => mock.sdk.find(slug: 'posts'));

        expect(error.statusCode, 404);
        expect(error.result, isNotEmpty);
    });

    test('find non ok response with non json body throws payload sdk error', () async
    {
        // A proxy or gateway can answer with an HTML error page. The status check must
        // run before JSON parsing so this still surfaces as PayloadSDKError, not JsonException.
        const html = '<html><body>502 Bad Gateway</body></html>';
        final mock = SdkFactory.create(statusCode: 502, responseBody: html);

        final error = await _errorOf(action: () => mock.sdk.find(slug: 'posts'));

        expect(error.statusCode, 502);
        expect(error.body, html);
        expect(error.result, isEmpty);
    });

    test('login unauthorized throws payload sdk error', () async
    {
        const json = '{ "errors": [{ "message": "Email or password is incorrect." }] }';
        final mock = SdkFactory.create(statusCode: 401, responseBody: json);

        final credentials = <String, Object?>{'email': 'a@b.com', 'password': 'wrong'};
        final error = await _errorOf(action: () => mock.sdk.login(slug: 'users', data: credentials));

        expect(error.statusCode, 401);
    });

    void testErrorBody({required String name, required int status, required List<int> bytes, required String? expected})
    {
        test('error body is read as UTF-8, and an empty one is null: $name', () async
        {
            final sdk = PayloadSDK(baseUrl: 'http://localhost:3000', httpClient: MockClient(statusCode: status, responseBytes: bytes));

            final findError = await _errorOf(action: () => sdk.find(slug: 'posts'));
            final requestError = await _errorOf(action: () => sdk.request(config: RequestConfig(method: HttpMethod.get, path: '/api/custom')));

            expect(findError.statusCode, status);
            expect(findError.body, expected);
            expect(requestError.statusCode, status);
            expect(requestError.body, expected);
        });
    }

    testErrorBody(name: 'empty', status: 500, bytes: <int>[], expected: null);
    testErrorBody(name: 'not followed redirect', status: 304, bytes: utf8.encode('å'), expected: 'å');
    testErrorBody(name: 'invalid bytes', status: 500, bytes: <int>[0x61, 0xFF], expected: 'a\uFFFD');

    // ── Auth credential lifecycle ───────────────────────────────

    test('set jwt auth adds authorization header', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setJwtAuth(auth: JwtAuth(token: 'tok123'));
        await mock.sdk.me(slug: 'users');

        expect(mock.client.lastRequest!.headers['Authorization'], 'Bearer tok123');
    });

    test('set api key auth adds api key header', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setApiKeyAuth(auth: ApiKeyAuth(collectionSlug: 'users', apiKey: 'key-abc'));
        await mock.sdk.me(slug: 'users');

        expect(mock.client.lastRequest!.headers['Authorization'], 'users API-Key key-abc');
    });

    test('clear auth removes authorization header', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setJwtAuth(auth: JwtAuth(token: 'tok123'));
        mock.sdk.clearAuth();
        await mock.sdk.me(slug: 'users');

        expect(mock.client.lastRequest!.headers.containsKey('Authorization'), isFalse);
    });

    // ── Custom and per-request headers ──────────────────────────

    void testHeaderValueIsTrimmed({required String value, required String expected})
    {
        test('header value with spaces or line breaks at the ends is trimmed: ${jsonEncode(value)}', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

            mock.sdk.setJwtAuth(auth: JwtAuth(token: value));
            await mock.sdk.me(slug: 'users', headers: <String, String>{'X-Tenant': value});

            expect(mock.client.lastRequest!.headers['Authorization'], expected);
            expect(mock.client.lastRequest!.headers['X-Tenant'], 'abc');
        });
    }

    testHeaderValueIsTrimmed(value: 'abc\n', expected: 'Bearer abc');
    testHeaderValueIsTrimmed(value: 'abc\r\n', expected: 'Bearer abc');
    // The spaces after "Bearer" are inside the value, so they stay.
    testHeaderValueIsTrimmed(value: '  abc\t', expected: 'Bearer   abc');

    test('set headers sent with every request', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setHeaders(headers: <String, String>{'X-Tenant': 'acme'});
        await mock.sdk.me(slug: 'users');
        expect(mock.client.lastRequest!.headers['X-Tenant'], 'acme');

        await mock.sdk.me(slug: 'users');
        expect(mock.client.lastRequest!.headers['X-Tenant'], 'acme');
    });

    test('per request headers override custom headers for that request only', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setHeaders(headers: <String, String>{'X-A': 'base', 'X-B': 'base'});
        await mock.sdk.me(slug: 'users', headers: <String, String>{'X-B': 'call', 'X-C': 'call'});

        expect(mock.client.lastRequest!.headers['X-A'], 'base');
        expect(mock.client.lastRequest!.headers['X-B'], 'call');
        expect(mock.client.lastRequest!.headers['X-C'], 'call');

        await mock.sdk.me(slug: 'users');

        expect(mock.client.lastRequest!.headers['X-B'], 'base');
        expect(mock.client.lastRequest!.headers['X-C'], isNull);
    });

    test('per request headers match names case insensitively', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setHeaders(headers: <String, String>{'X-B': 'base'});
        await mock.sdk.me(slug: 'users', headers: <String, String>{'x-b': 'call'});

        expect(mock.client.lastRequest!.headers['X-B'], 'call');
    });

    test('credential overrides custom authorization whatever its case', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setHeaders(headers: <String, String>{'authorization': 'Bearer custom'});
        mock.sdk.setJwtAuth(auth: JwtAuth(token: 'tok123'));
        await mock.sdk.me(slug: 'users');

        expect(mock.client.lastRequest!.headers['Authorization'], 'Bearer tok123');
    });

    test('per request authorization overrides credential for that request only', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setJwtAuth(auth: JwtAuth(token: 'tok123'));
        await mock.sdk.me(slug: 'users', headers: <String, String>{'Authorization': 'Bearer other'});
        expect(mock.client.lastRequest!.headers['Authorization'], 'Bearer other');

        await mock.sdk.me(slug: 'users');
        expect(mock.client.lastRequest!.headers['Authorization'], 'Bearer tok123');
    });

    test('per request accept overrides default', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        await mock.sdk.me(slug: 'users');
        expect(mock.client.lastRequest!.headers['Accept'], 'application/json');

        await mock.sdk.me(slug: 'users', headers: <String, String>{'accept': 'application/json; charset=utf-8'});
        expect(mock.client.lastRequest!.headers['Accept'], 'application/json; charset=utf-8');
    });

    test('custom accept overrides default', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: _anonymousMe);

        mock.sdk.setHeaders(headers: <String, String>{'accept': 'application/json; charset=utf-8'});
        await mock.sdk.me(slug: 'users');

        expect(mock.client.lastRequest!.headers['Accept'], 'application/json; charset=utf-8');
    });

    test('custom content type does not replace the body type', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{ "doc": { "id": "1" } }');

        mock.sdk.setHeaders(headers: <String, String>{'Content-Type': 'text/plain'});
        await mock.sdk.create(slug: 'posts', data: <String, Object?>{'title': 'x'});

        expect(mock.client.lastRequest!.headers['Content-Type'], 'application/json');
    });

    test('request config sends no default accept', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

        await mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: '/api/custom'));

        expect(mock.client.lastRequest!.headers['Accept'], isNull);
    });

    test('per request content type does not replace the body type', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{ "doc": { "id": "1" } }');

        await mock.sdk.create(slug: 'posts', data: <String, Object?>{'title': 'x'}, headers: <String, String>{'Content-Type': 'text/plain'});

        expect(mock.client.lastRequest!.headers['Content-Type'], 'application/json');
    });

    test('request config headers override custom headers and credential', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

        mock.sdk.setHeaders(headers: <String, String>{'X-A': 'base'});
        mock.sdk.setJwtAuth(auth: JwtAuth(token: 'tok123'));
        await mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: '/api/custom', headers: <String, String>{'x-a': 'call', 'Authorization': 'Bearer other'}));

        expect(mock.client.lastRequest!.headers['X-A'], 'call');
        expect(mock.client.lastRequest!.headers['Authorization'], 'Bearer other');
    });

    // ── CancellationToken propagation ───────────────────────────

    test('find with completed abort trigger throws request aborted exception', () async
    {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final sdk = PayloadSDK(baseUrl: 'http://127.0.0.1:${server.port}');

        await expectLater(() => sdk.find(slug: 'posts', abortTrigger: Future<void>.value()), throwsA(isA<http.RequestAbortedException>()));

        await server.close(force: true);
    });

    // ── Response body ───────────────────────────────────────────

    for (final responseBody in <String>['[1,2]', '42', 'null', ''])
    {
        test('find with non object body throws json exception: $responseBody', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: responseBody);

            await expectLater(() => mock.sdk.find(slug: 'posts'), throwsA(isA<FormatException>()));
        });
    }

    // ── Query values ────────────────────────────────────────────

    // ── Path segments ───────────────────────────────────────────

    void testInvalidPathSegmentThrowsBeforeSending({required String slug, required String id})
    {
        test('invalid path segment throws before sending: $slug, $id', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

            await expectLater(() => mock.sdk.deleteById(slug: slug, id: id), throwsA(isA<ArgumentError>()));

            expect(mock.client.lastRequest, isNull);
        });
    }

    testInvalidPathSegmentThrowsBeforeSending(slug: '', id: 'abc123');
    testInvalidPathSegmentThrowsBeforeSending(slug: '.', id: 'abc123');
    testInvalidPathSegmentThrowsBeforeSending(slug: '..', id: 'abc123');
    testInvalidPathSegmentThrowsBeforeSending(slug: 'posts', id: '');
    testInvalidPathSegmentThrowsBeforeSending(slug: 'posts', id: '.');
    testInvalidPathSegmentThrowsBeforeSending(slug: 'posts', id: '..');

    test('invalid global slug throws before sending', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

        await expectLater(() => mock.sdk.updateGlobal(slug: '..', data: <String, Object?>{}), throwsA(isA<ArgumentError>()));

        expect(mock.client.lastRequest, isNull);
    });

    void testValidPathSegmentIsEscaped({required String id, required String expected})
    {
        test('valid path segment is escaped: $id, $expected', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

            await mock.sdk.deleteById(slug: 'posts', id: id);

            expect(mock.client.lastRequest!.url.path, '/api/posts/$expected');
        });
    }

    testValidPathSegmentIsEscaped(id: ' ', expected: '%20');
    testValidPathSegmentIsEscaped(id: '...', expected: '...');
    testValidPathSegmentIsEscaped(id: '../users', expected: '..%2Fusers');
    testValidPathSegmentIsEscaped(id: "!'()*", expected: '%21%27%28%29%2A');

    for (final path in <String>['/api/posts/../users', '/api/posts/./1', '/api/..', '..', '/api/%2e%2E/users', '/api/.%2e/users', '/api\\..\\users', '/api/..?depth=1', '/api/..#top', '/api/.. ', '/api/..\t\r\n'])
    {
        test('request path with dot segment throws before sending: ${jsonEncode(path)}', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

            await expectLater(() => mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: path)), throwsArgumentError);

            expect(mock.client.lastRequest, isNull);
        });
    }

    test('path whitespace at the end is not sent', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

        await mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: '/api/posts \t\r\n'));

        expect(mock.client.lastRequest!.url.toString(), 'http://localhost:3000/api/posts');
    });

    for (final path in <String>['/api/files/..name', '/api/files/...', '/api/files/v1.2/a.png', '/api/files/%252e%252e', '/api/files/a%2F..%2Fb', '/api/files?next=/../users', '/api/files#/../users', '/api//files/'])
    {
        test('request path with other dots is sent as written: $path', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: '{}');

            await mock.sdk.request(config: RequestConfig(method: HttpMethod.get, path: path));

            expect(mock.client.lastRequest!.url.toString(), endsWith(path));
        });
    }

    for (final baseUrl in <String>['http://localhost:3000/', 'http://localhost:3000///'])
    {
        test('base url trailing slashes are trimmed: $baseUrl', () async
        {
            final client = MockClient(statusCode: 200, responseBody: '{}');
            final sdk = PayloadSDK(baseUrl: baseUrl, httpClient: client);

            await sdk.find(slug: 'posts');

            expect(client.lastRequest!.url.toString(), 'http://localhost:3000/api/posts');
        });
    }

    // ── Redirects ───────────────────────────────────────────────

    test('default client keeps the credential on a same origin redirect', () async
    {
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        final received = <String?>[];

        server.listen((request) async
        {
            received.add(request.headers.value('Authorization'));
            request.response.persistentConnection = false;

            if (request.uri.path != '/moved')
            {
                request.response.statusCode = 308;
                request.response.headers.set('Location', '/moved');
            }

            request.response.write('{}');
            await request.response.close();
        });

        final sdk = PayloadSDK(baseUrl: 'http://127.0.0.1:${server.port}');
        sdk.setJwtAuth(auth: JwtAuth(token: 'token'));

        await sdk.me(slug: 'users');
        await server.close(force: true);

        expect(received, <String>['Bearer token', 'Bearer token']);
    });

    void testFollowsWithTheMethodAndBody({required int status, required String method, required String expected})
    {
        test('redirect follows with the method and body of its status ($status, $method)', () async
        {
            final inner = RedirectingClient(status: status, location: '/moved');
            final abortTrigger = Completer<void>().future;
            final request = http.AbortableRequest(method, Uri.parse('https://cms.test/api'), abortTrigger: abortTrigger);
            request.headers['content-type'] = 'application/json';
            request.bodyBytes = utf8.encode('{}');

            await inner.follow(request: request);

            expect(inner.last.method, expected);
            expect(inner.last.body, method == expected ? '{}' : '');
            expect(inner.last.headers.containsKey('Content-Type'), method == expected);
            expect(inner.last.abortTrigger, same(abortTrigger));
            expect(inner.last.followRedirects, isFalse);
            expect(inner.isFirstRead, isTrue);
        });
    }

    testFollowsWithTheMethodAndBody(status: 301, method: 'POST', expected: 'GET');
    testFollowsWithTheMethodAndBody(status: 302, method: 'POST', expected: 'GET');
    testFollowsWithTheMethodAndBody(status: 302, method: 'PATCH', expected: 'PATCH');
    testFollowsWithTheMethodAndBody(status: 303, method: 'DELETE', expected: 'GET');
    testFollowsWithTheMethodAndBody(status: 303, method: 'HEAD', expected: 'HEAD');
    testFollowsWithTheMethodAndBody(status: 307, method: 'POST', expected: 'POST');
    testFollowsWithTheMethodAndBody(status: 308, method: 'PATCH', expected: 'PATCH');

    void testKeepsCredentialsOnlyOnTheSameOrigin({required String from, required String location, required bool kept})
    {
        test('redirect keeps credentials only on the same origin ($from, $location)', () async
        {
            final inner = RedirectingClient(status: 308, location: location);
            final request = http.Request('GET', Uri.parse(from));
            final names = ['authorization', 'proxy-authorization', 'cookie', 'host'];

            for (final name in names)
            {
                request.headers[name] = 'cms.test';
            }

            await inner.follow(request: request);

            expect(inner.last.url.path, '/moved');

            for (final name in names)
            {
                expect(inner.last.headers.containsKey(name), kept);
            }
        });
    }

    testKeepsCredentialsOnlyOnTheSameOrigin(from: 'https://cms.test/api', location: '/moved', kept: true);
    testKeepsCredentialsOnlyOnTheSameOrigin(from: 'https://cms.test/api', location: 'https://CMS.TEST:443/moved', kept: true);
    testKeepsCredentialsOnlyOnTheSameOrigin(from: 'https://cms.test/api', location: 'https://other.test/moved', kept: false);
    testKeepsCredentialsOnlyOnTheSameOrigin(from: 'https://cms.test/api', location: 'https://cms.test:8443/moved', kept: false);
    testKeepsCredentialsOnlyOnTheSameOrigin(from: 'http://cms.test:8080/api', location: 'https://cms.test:8080/moved', kept: false);

    void testIsReturnedUnread({required int status, required String? location})
    {
        test('redirect that is not followed is returned unread ($status, $location)', () async
        {
            final inner = RedirectingClient(status: status, location: location);

            final response = await inner.follow(request: http.Request('GET', Uri.parse('https://cms.test/api')));

            expect(inner.count, 1);
            expect(response.statusCode, status);
            expect(await response.stream.bytesToString(), 'redirect');
        });
    }

    testIsReturnedUnread(status: 300, location: '/moved');
    testIsReturnedUnread(status: 304, location: '/moved');
    testIsReturnedUnread(status: 302, location: null);
    testIsReturnedUnread(status: 307, location: 'http://cms.test/moved');
    testIsReturnedUnread(status: 307, location: 'ws://cms.test/moved');

    void testIsFollowedUpToTwentyTimes({required int redirects, required int expectedStatus})
    {
        test('redirect is followed up to twenty times ($redirects)', () async
        {
            final inner = RedirectingClient(status: 302, location: '/moved', redirects: redirects);

            final response = await inner.follow(request: http.Request('GET', Uri.parse('https://cms.test/api')));

            expect(inner.count, 21);
            expect(response.statusCode, expectedStatus);
        });
    }

    testIsFollowedUpToTwentyTimes(redirects: 20, expectedStatus: 200);
    testIsFollowedUpToTwentyTimes(redirects: 21, expectedStatus: 302);

    test('redirect reads its location as UTF-8', () async
    {
        final inner = RedirectingClient(status: 308, location: latin1.decode(utf8.encode('/å')));

        await inner.follow(request: http.Request('GET', Uri.parse('https://cms.test/api')));

        expect(inner.last.url.toString(), 'https://cms.test/%C3%A5');
    });

    test('redirect of an upload sends the same body and content type', () async
    {
        final inner = RedirectingClient(status: 307, location: '/moved');
        final request = http.MultipartRequest('POST', Uri.parse('https://cms.test/api'));
        request.files.add(http.MultipartFile.fromString('file', 'content', filename: 'a.txt'));

        await inner.follow(request: request);

        final boundary = inner.last.headers['content-type']!.split('boundary=')[1];
        expect(inner.last.body, contains('content'));
        expect(inner.last.body, startsWith('--$boundary'));
    });
}

class RedirectingClient extends http.BaseClient
{
    final int status;
    final String? location;
    final int redirects;
    int count = 0;
    bool isFirstRead = false;
    late http.AbortableRequest last;

    RedirectingClient({required this.status, required this.location, this.redirects = 1});

    Future<http.StreamedResponse> follow({required http.BaseRequest request})
    {
        return RedirectHandler(inner: this).send(request);
    }

    @override
    Future<http.StreamedResponse> send(http.BaseRequest request) async
    {
        count++;
        last = request as http.AbortableRequest;

        if (count > redirects)
        {
            return http.StreamedResponse(const Stream.empty(), 200);
        }

        final location = this.location;
        final headers = <String, String>{};

        if (location != null)
        {
            headers['location'] = location;
        }

        return http.StreamedResponse(_body(), status, headers: headers);
    }

    Stream<List<int>> _body() async*
    {
        yield utf8.encode('redirect');
        isFirstRead = true;
    }
}
