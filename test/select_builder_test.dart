import 'package:payload_cms_flutter_sdk/public/query/query_builder.dart';
import 'package:payload_cms_flutter_sdk/src/http/query_string_encoder.dart';
import 'package:test/test.dart';

final _encoder = QueryStringEncoder(addQueryPrefix: false, strictEncoding: false);

void main()
{
    test('select should serialize as bracket notation', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['title', 'author'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'select[title]=true&select[author]=true');
    });

    test('select with dot notation should serialize as nested bracket notation', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['title', 'group.number'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'select[title]=true&select[group][number]=true');
    });

    test('select with sibling nested fields should deep merge under shared parent', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['group.number', 'group.text'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'select[group][number]=true&select[group][text]=true');
    });

    test('exclude should serialize as false', ()
    {
        final params = QueryBuilder()
            .exclude(fields: <String>['content'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'select[content]=false');
    });

    test('mixed select and exclude should serialize correctly', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['title'])
            .exclude(fields: <String>['content'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'select[title]=true&select[content]=false');
    });

    test('empty select should produce no output', ()
    {
        final params = QueryBuilder()
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('multiple select calls should accumulate fields', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['title'])
            .select(fields: <String>['author'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'select[title]=true&select[author]=true');
    });

    for (final field in <String>['', 'a..b', '.title', 'title.'])
    {
        test('select with empty field or empty path segment should produce no output: "$field"', ()
        {
            final params = QueryBuilder()
                .select(fields: <String>[field])
                .build();

            final actual = _encoder.stringify(obj: params);

            expect(actual, '');
        });
    }

    test('select should keep valid fields when another field is skipped', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['title', 'a..b', 'group.number'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'select[title]=true&select[group][number]=true');
    });

    for (final field in <String>['', 'a..b', '.title', 'title.'])
    {
        test('exclude with empty field or empty path segment should produce no output: "$field"', ()
        {
            final params = QueryBuilder()
                .exclude(fields: <String>[field])
                .build();

            final actual = _encoder.stringify(obj: params);

            expect(actual, '');
        });
    }

    test('exclude should keep valid fields when another field is skipped', ()
    {
        final params = QueryBuilder()
            .exclude(fields: <String>['content', 'a..b'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'select[content]=false');
    });

    test('populate with empty field should produce no output', ()
    {
        final params = QueryBuilder()
            .populate(collection: 'users', fields: <String>[''])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('limit zero should still serialize', ()
    {
        final params = QueryBuilder()
            .limit(value: 0)
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'limit=0');
    });

    test('select parent then nested field should keep the nested field', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['group'])
            .select(fields: <String>['group.number'])
            .build();

        expect(_encoder.stringify(obj: params), 'select[group][number]=true');
    });

    test('select nested field then parent should keep the parent', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['group.number'])
            .select(fields: <String>['group'])
            .build();

        expect(_encoder.stringify(obj: params), 'select[group]=true');
    });

    test('exclude after select of the same field should win and keep the position', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['title', 'author'])
            .exclude(fields: <String>['title'])
            .build();

        expect(_encoder.stringify(obj: params), 'select[title]=false&select[author]=true');
    });

    test('select after exclude of the same field should win', ()
    {
        final params = QueryBuilder()
            .exclude(fields: <String>['title'])
            .select(fields: <String>['title'])
            .build();

        expect(_encoder.stringify(obj: params), 'select[title]=true');
    });

    test('select and exclude of sibling nested fields should merge across calls', ()
    {
        final params = QueryBuilder()
            .select(fields: <String>['group.number'])
            .exclude(fields: <String>['group.text'])
            .build();

        expect(_encoder.stringify(obj: params), 'select[group][number]=true&select[group][text]=false');
    });
}
