/// How responses become DTOs. Each test feeds a raw response body through the public SDK method and
/// checks the DTO it returns, so it does not depend on how the SDK represents JSON internally.
library;

import 'package:payload_cms_flutter_sdk/public/models/collection/document_dto.dart';
import 'package:payload_cms_flutter_sdk/public/models/collection/paginated_docs_dto.dart';
import 'package:payload_cms_flutter_sdk/public/payload_sdk_error.dart';
import 'package:payload_cms_flutter_sdk/public/query/query_builder.dart';
import 'package:test/test.dart';

import 'test_helpers.dart';

Future<PaginatedDocsDTO> _findWith({required String body})
{
    return SdkFactory.create(statusCode: 200, responseBody: body).sdk.find(slug: 'posts');
}

Future<DocumentDTO> _findByIdWith({required String body})
{
    return SdkFactory.create(statusCode: 200, responseBody: body).sdk.findById(slug: 'posts', id: 'x');
}

// Only these types may appear anywhere inside a DTO's json.
void _expectPlainJsonValues({required Object? value, required String path})
{
    if (value is Map<String, Object?>)
    {
        for (final entry in value.entries)
        {
            _expectPlainJsonValues(value: entry.value, path: '$path.${entry.key}');
        }

        return;
    }

    if (value is List<Object?>)
    {
        for (var index = 0; index < value.length; index++)
        {
            _expectPlainJsonValues(value: value[index], path: '$path[$index]');
        }

        return;
    }

    final allowed = value == null || value is String || value is bool || value is int || value is double;

    expect(allowed, isTrue, reason: '$path holds a ${value.runtimeType}');
}

void main()
{
    // ── Json ────────────────────────────────────────────────────

    test('document json holds only plain values with numbers as int or double', () async
    {
        final doc = await _findByIdWith(body: '''
            {
              "id": "a",
              "text": "hello",
              "flag": true,
              "nothing": null,
              "small": 7,
              "large": 9007199254740993,
              "fraction": 2.5,
              "whole": 3.0,
              "nested": { "list": [1, "two", [3, { "deep": false }], null] }
            }
            ''');

        _expectPlainJsonValues(value: doc.json, path: 'json');
        expect(doc.json['small'], isA<int>());
        expect(doc.json['large'], 9007199254740993);
        expect(doc.json['fraction'], isA<double>());
        expect(doc.json['whole'], isA<double>());
        expect(doc.json['nothing'], isNull);
        expect(doc.json['text'], 'hello');
        expect(doc.json['flag'], isTrue);
        expect(doc.json['nested'], <String, Object?>{'list': <Object?>[1, 'two', <Object?>[3, <String, Object?>{'deep': false}], null]});
    });

    test('document json keeps every property including the mapped ones', () async
    {
        final doc = await _findByIdWith(body: '{ "id": "a", "createdAt": "2024-01-01T00:00:00.000Z", "title": "T" }');

        expect(doc.json.keys, <String>['id', 'createdAt', 'title']);
        expect(doc.json['createdAt'], '2024-01-01T00:00:00.000Z');
    });

    test('document json with aduplicate key keeps the last value', () async
    {
        final doc = await _findByIdWith(body: '{ "id": "first", "title": "T", "id": "second" }');

        expect(doc.id, 'second');
        expect(doc.json['id'], 'second');
        expect(doc.json.length, 2);
    });

    // ── DocumentDTO.Id ──────────────────────────────────────────

    void testDocumentIdIsReadFromAStringOrNumber({required String raw, required String expected})
    {
        test('document id is read from astring or number: $raw, $expected', () async
        {
            final doc = await _findByIdWith(body: '{ "id": $raw }');

            expect(doc.id, expected);
        });
    }

    testDocumentIdIsReadFromAStringOrNumber(raw: '"abc"', expected: 'abc');
    testDocumentIdIsReadFromAStringOrNumber(raw: '42', expected: '42');
    testDocumentIdIsReadFromAStringOrNumber(raw: '9007199254740993', expected: '9007199254740993');
    testDocumentIdIsReadFromAStringOrNumber(raw: '3.5', expected: '3.5');
    testDocumentIdIsReadFromAStringOrNumber(raw: '3.0', expected: '3');
    testDocumentIdIsReadFromAStringOrNumber(raw: '1e3', expected: '1000');
    testDocumentIdIsReadFromAStringOrNumber(raw: 'true', expected: '');
    testDocumentIdIsReadFromAStringOrNumber(raw: 'null', expected: '');
    testDocumentIdIsReadFromAStringOrNumber(raw: '{}', expected: '');

    test('document id when missing is empty', () async
    {
        final doc = await _findByIdWith(body: '{ "title": "T" }');

        expect(doc.id, '');
    });

    // ── DocumentDTO dates ───────────────────────────────────────

    test('document dates with Z are utc', () async
    {
        final doc = await _findByIdWith(body: '{ "createdAt": "2024-01-01T00:00:00.000Z", "updatedAt": "2024-06-01T12:30:00.000Z" }');

        expect(doc.createdAt, DateTime.utc(2024, 1, 1));
        expect(doc.updatedAt, DateTime.utc(2024, 6, 1, 12, 30));
    });

    test('document dates with an offset are the same instant in utc', () async
    {
        final doc = await _findByIdWith(body: '{ "createdAt": "2024-01-01T02:00:00+02:00" }');

        expect(doc.createdAt, DateTime.utc(2024, 1, 1));
    });

    for (final raw in <String>['"2024-01-01T00:00:00"', '"2024-01-01"'])
    {
        test('document dates with no zone are local: $raw', () async
        {
            final doc = await _findByIdWith(body: '{ "createdAt": $raw }');

            expect(doc.createdAt, DateTime(2024, 1, 1));
            expect(doc.createdAt!.isUtc, isFalse);
        });
    }

    for (final raw in <String>['""', '"nope"', '5', 'null'])
    {
        test('document dates that are not date strings are null: $raw', () async
        {
            final doc = await _findByIdWith(body: '{ "createdAt": $raw, "updatedAt": $raw }');

            expect(doc.createdAt, isNull);
            expect(doc.updatedAt, isNull);
        });
    }

    // ── PaginatedDocsDTO ────────────────────────────────────────

    test('find maps every pagination field', () async
    {
        final page = await _findWith(body: '''
            {
              "docs": [{ "id": "a" }, { "id": "b" }],
              "totalDocs": 12, "limit": 2, "totalPages": 6, "page": 3,
              "hasNextPage": true, "hasPrevPage": true, "nextPage": 4, "prevPage": 2, "pagingCounter": 5
            }
            ''');

        expect(page.docs.map((doc) => doc.id), <String>['a', 'b']);
        expect(page.totalDocs, 12);
        expect(page.limit, 2);
        expect(page.totalPages, 6);
        expect(page.page, 3);
        expect(page.hasNextPage, isTrue);
        expect(page.hasPrevPage, isTrue);
        expect(page.nextPage, 4);
        expect(page.prevPage, 2);
        expect(page.pagingCounter, 5);
    });

    void testNumberFieldsAreReadAsInt({required String raw, required int expected})
    {
        test('find number fields are read as int: $raw', () async
        {
            final page = await _findWith(body: '{ "docs": [], "totalDocs": $raw, "page": $raw, "pagingCounter": $raw }');

            expect(page.totalDocs, expected);
            expect(page.page, expected);
            expect(page.pagingCounter, expected);
        });
    }

    testNumberFieldsAreReadAsInt(raw: '3', expected: 3);
    testNumberFieldsAreReadAsInt(raw: '3.0', expected: 3);
    testNumberFieldsAreReadAsInt(raw: '3.9', expected: 3);
    testNumberFieldsAreReadAsInt(raw: '-3.9', expected: -3);
    testNumberFieldsAreReadAsInt(raw: '1e3', expected: 1000);

    test('find number fields too large for a double keep their defaults', () async
    {
        final page = await _findWith(body: '{ "docs": [], "totalDocs": 1e400, "page": -1e400, "limit": 1e400 }');

        expect(page.totalDocs, 0);
        expect(page.page, isNull);
        expect(page.limit, 10);
    });

    for (final raw in <String>['"5"', 'null', 'true'])
    {
        test('find number fields that are not numbers keep their defaults: $raw', () async
        {
            final page = await _findWith(body: '{ "docs": [], "totalDocs": $raw, "limit": $raw, "totalPages": $raw, "page": $raw, "nextPage": $raw, "prevPage": $raw, "pagingCounter": $raw }');

            expect(page.totalDocs, 0);
            expect(page.limit, 10);
            expect(page.totalPages, 1);
            expect(page.page, isNull);
            expect(page.nextPage, isNull);
            expect(page.prevPage, isNull);
            expect(page.pagingCounter, 1);
        });
    }

    test('find boolean fields that are not booleans stay false', () async
    {
        final page = await _findWith(body: '{ "docs": [], "hasNextPage": "true", "hasPrevPage": 1 }');

        expect(page.hasNextPage, isFalse);
        expect(page.hasPrevPage, isFalse);
    });

    test('find docs that are not objects are skipped', () async
    {
        final page = await _findWith(body: '{ "docs": [{ "id": "a" }, 1, null, "x", [], { "id": "b" }] }');

        expect(page.docs.map((doc) => doc.id), <String>['a', 'b']);
    });

    test('find docs that are not alist give no docs', () async
    {
        final page = await _findWith(body: '{ "docs": { "id": "a" }, "totalDocs": 1 }');

        expect(page.docs, isEmpty);
        expect(page.totalDocs, 1);
    });

    // ── TotalDocsDTO ────────────────────────────────────────────

    void testCountReadsTotalDocs({required String body, required int expected})
    {
        test('count reads total docs: $body', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: body);

            expect((await mock.sdk.count(slug: 'posts')).totalDocs, expected);
        });
    }

    testCountReadsTotalDocs(body: '{ "totalDocs": 7 }', expected: 7);
    testCountReadsTotalDocs(body: '{ "totalDocs": 7.9 }', expected: 7);
    testCountReadsTotalDocs(body: '{ "totalDocs": "7" }', expected: 0);
    testCountReadsTotalDocs(body: '{ }', expected: 0);

    // ── doc / result unwrapping ─────────────────────────────────

    void testCreateUnwrapsDoc({required String body, required String expectedId, required int expectedKeys})
    {
        test('create unwraps doc: $body, $expectedId, $expectedKeys', () async
        {
            final mock = SdkFactory.create(statusCode: 201, responseBody: body);

            final doc = await mock.sdk.create(slug: 'posts', data: <String, Object?>{});

            expect(doc.id, expectedId);
            expect(doc.json.length, expectedKeys);
        });
    }

    testCreateUnwrapsDoc(body: '{ "doc": { "id": "a", "title": "T" }, "message": "Created" }', expectedId: 'a', expectedKeys: 2);
    testCreateUnwrapsDoc(body: '{ "message": "Created" }', expectedId: '', expectedKeys: 0);
    testCreateUnwrapsDoc(body: '{ "doc": "a" }', expectedId: '', expectedKeys: 0);
    testCreateUnwrapsDoc(body: '{ "doc": null }', expectedId: '', expectedKeys: 0);

    void testUpdateGlobalUnwrapsResult({required String body, required String expectedId, required int expectedKeys})
    {
        test('update global unwraps result: $body, $expectedId, $expectedKeys', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: body);

            final doc = await mock.sdk.updateGlobal(slug: 'settings', data: <String, Object?>{});

            expect(doc.id, expectedId);
            expect(doc.json.length, expectedKeys);
        });
    }

    testUpdateGlobalUnwrapsResult(body: '{ "result": { "id": "g", "title": "T" }, "message": "Updated" }', expectedId: 'g', expectedKeys: 2);
    testUpdateGlobalUnwrapsResult(body: '{ "doc": { "id": "g" } }', expectedId: '', expectedKeys: 0);

    // ── Bulk operations ─────────────────────────────────────────

    test('update maps docs and errors skipping items that are not objects', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '''
            {
              "docs": [{ "id": "a" }, 5, { "id": 7 }],
              "errors": [{ "id": 8, "message": "Locked" }, "x", { "id": "c", "message": 3 }]
            }
            ''');

        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'T'));
        final result = await mock.sdk.update(slug: 'posts', data: <String, Object?>{}, query: query);

        expect(result.docs.map((doc) => doc.id), <String>['a', '7']);
        expect(result.errors, hasLength(2));
        expect(result.errors[0].id, '8');
        expect(result.errors[0].message, 'Locked');
        expect(result.errors[1].id, 'c');
        expect(result.errors[1].message, '');
    });

    test('delete partial failure with 400 returns the result', () async
    {
        final mock = SdkFactory.create(statusCode: 400, responseBody: '{ "docs": [{ "id": "a" }], "errors": [{ "id": "b", "message": "Locked" }] }');

        final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'T'));
        final result = await mock.sdk.delete(slug: 'posts', query: query);

        expect(result.docs.single.id, 'a');
        expect(result.errors.single.id, 'b');
    });

    void testDeleteOtherFailuresThrow({required int status, required String body})
    {
        test('delete other failures throw: $status $body', () async
        {
            final mock = SdkFactory.create(statusCode: status, responseBody: body);
            final query = QueryBuilder().where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'T'));

            await expectLater(() => mock.sdk.delete(slug: 'posts', query: query), throwsA(isA<PayloadSDKError>()));
        });
    }

    testDeleteOtherFailuresThrow(status: 400, body: '{ "errors": [{ "message": "Missing where" }] }');
    testDeleteOtherFailuresThrow(status: 400, body: '{ "docs": [] }');
    testDeleteOtherFailuresThrow(status: 400, body: 'not json');
    testDeleteOtherFailuresThrow(status: 403, body: '{ "docs": [], "errors": [] }');

    // ── PayloadSDKError ────────────────────────────────────────────

    test('payload sdk error reads errors and stack skipping items that are not objects', ()
    {
        final error = PayloadSDKError(statusCode: 400, body: '''
            {
              "errors": [
                { "name": "ValidationError", "message": "Invalid", "field": "title", "data": { "path": "title" } },
                "x",
                { "message": 5, "name": null }
              ],
              "stack": "at somewhere"
            }
            ''');

        expect(error.serverStack, 'at somewhere');
        expect(error.result, hasLength(2));
        expect(error.result[0].name, 'ValidationError');
        expect(error.result[0].message, 'Invalid');
        expect(error.result[0].field, 'title');
        expect(error.result[0].json['data'], <String, Object?>{'path': 'title'});
        _expectPlainJsonValues(value: error.result[0].json, path: 'result[0].json');
        expect(error.result[1].name, isNull);
        expect(error.result[1].message, isNull);
    });

    for (final body in <String>['not json', '{ "errors": { "message": "x" } }', '[{ "message": "x" }]', '{ "stack": 5 }'])
    {
        test('payload sdk error with abody it cannot read has no result: $body', ()
        {
            final error = PayloadSDKError(statusCode: 500, body: body);

            expect(error.result, isEmpty);
            expect(error.serverStack, isNull);
        });
    }

    // ── Auth DTOs ───────────────────────────────────────────────

    test('login maps every field', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{ "token": "t", "exp": 1735689600, "user": { "id": "u", "email": "a@b.c" }, "message": "Auth Passed" }');

        final login = await mock.sdk.login(slug: 'users', data: <String, Object?>{});

        expect(login.token, 't');
        expect(login.exp, 1735689600);
        expect(login.user.id, 'u');
        expect(login.user.json['email'], 'a@b.c');
        expect(login.message, 'Auth Passed');
    });

    test('me maps every field and a missing user is null', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{ "user": { "id": "u" }, "token": "t", "exp": 17.9, "collection": "users", "strategy": "local-jwt", "message": "Account" }');

        final me = await mock.sdk.me(slug: 'users');

        expect(me.user!.id, 'u');
        expect(me.token, 't');
        expect(me.exp, 17);
        expect(me.collection, 'users');
        expect(me.strategy, 'local-jwt');
        expect(me.message, 'Account');

        final anonymousMock = SdkFactory.create(statusCode: 200, responseBody: '{ "user": null, "message": "Account" }');
        final anonymous = await anonymousMock.sdk.me(slug: 'users');

        expect(anonymous.user, isNull);
    });

    test('refresh token maps every field', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{ "refreshedToken": "r", "exp": 99, "setCookie": true, "strategy": "local-jwt", "user": { "id": "u" } }');

        final refresh = await mock.sdk.refreshToken(slug: 'users');

        expect(refresh.refreshedToken, 'r');
        expect(refresh.exp, 99);
        expect(refresh.user.id, 'u');
        expect(refresh.setCookie, isTrue);
        expect(refresh.strategy, 'local-jwt');

        final stringMock = SdkFactory.create(statusCode: 200, responseBody: '{ "refreshedToken": "r", "setCookie": "true" }');
        final stringFlag = await stringMock.sdk.refreshToken(slug: 'users');

        expect(stringFlag.setCookie, isFalse);
    });

    void testExpReadsWholeUnixSeconds({required String exp, required int expected})
    {
        test('exp reads whole unix seconds on every auth result: $exp', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: '{ "token": "t", "refreshedToken": "r", "exp": $exp }');

            final login = await mock.sdk.login(slug: 'users', data: <String, Object?>{});
            final me = await mock.sdk.me(slug: 'users');
            final refresh = await mock.sdk.refreshToken(slug: 'users');

            expect(login.exp, expected);
            expect(me.exp, expected);
            expect(refresh.exp, expected);
        });
    }

    testExpReadsWholeUnixSeconds(exp: '2200000000', expected: 2200000000);
    testExpReadsWholeUnixSeconds(exp: '1735689600', expected: 1735689600);
    testExpReadsWholeUnixSeconds(exp: '17.9', expected: 17);
    testExpReadsWholeUnixSeconds(exp: '"1735689600"', expected: 0);

    test('reset password maps every field', () async
    {
        final mock = SdkFactory.create(statusCode: 200, responseBody: '{ "user": { "id": "u" }, "token": "t" }');

        final reset = await mock.sdk.resetPassword(slug: 'users', data: <String, Object?>{});

        expect(reset.user.id, 'u');
        expect(reset.token, 't');
    });

    void testForgotPasswordReadsTheMessage({required String body, required String expected})
    {
        test('forgot password reads the message: $body, $expected', () async
        {
            final mock = SdkFactory.create(statusCode: 200, responseBody: body);

            final result = await mock.sdk.forgotPassword(slug: 'users', data: <String, Object?>{});

            expect(result.message, expected);
        });
    }

    testForgotPasswordReadsTheMessage(body: '{ "message": "Sent" }', expected: 'Sent');
    testForgotPasswordReadsTheMessage(body: '{ "message": 5 }', expected: '');
    testForgotPasswordReadsTheMessage(body: '{ }', expected: '');
}
