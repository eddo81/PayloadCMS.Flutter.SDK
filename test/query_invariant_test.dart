/// Invariants of query building that hold whatever the builders use internally. Each test reads
/// its result through the request URL the SDK sends, or through the JSON text of a built query, so
/// it does not depend on the type `build()` returns.
library;

import 'dart:convert';

import 'package:payload_cms_flutter_sdk/public/extensions/query_builder_extensions.dart';
import 'package:payload_cms_flutter_sdk/public/query/query_builder.dart';
import 'package:payload_cms_flutter_sdk/public/query/where_builder.dart';
import 'package:test/test.dart';

import 'test_helpers.dart';

Future<String> _sentQuery({required QueryBuilder query}) async
{
    final mock = SdkFactory.create(statusCode: 200, responseBody: '{ "docs": [] }');

    await mock.sdk.find(slug: 'posts', query: query);

    final url = mock.client.lastRequest!.url.toString();

    return url.substring(url.indexOf('?'));
}

QueryBuilder _sampleQuery()
{
    return QueryBuilder()
        .limit(value: 10)
        .select(fields: <String>['title', 'meta.description'])
        .populate(collection: 'users', fields: <String>['name', 'profile.avatar'])
        .where(callback: (where) => where
            .field(field: 'title').isEqualTo(value: 'Hello')
            .field(field: 'views').isIn(values: <Object?>[1, 2])
            .and(callback: (group) => group.field(field: 'status').isEqualTo(value: 'published'))
            .or(callback: (alternative) => alternative.field(field: 'featured').isEqualTo(value: true)))
        .join(callback: (join) => join
            .limit(on: 'comments', value: 5)
            .where(on: 'comments', callback: (where) => where.field(field: 'approved').isEqualTo(value: true)))
        .addCustomParam(key: 'ids', value: <Object?>[1, 2]);
}

void main()
{
    // ── build() ─────────────────────────────────────────────────

    test('build called twice returns equal results', ()
    {
        final query = _sampleQuery();

        final first = jsonEncode(query.build());
        final second = jsonEncode(query.build());

        expect(second, first);
    });

    test('build later builder calls do not change an earlier result', ()
    {
        final query = _sampleQuery();
        final earlier = query.build();
        final earlierText = jsonEncode(earlier);

        query
            .limit(value: 99)
            .where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'Changed'))
            .select(fields: <String>['title']);

        expect(jsonEncode(earlier), earlierText);
    });

    test('build changing a result does not change the builder', ()
    {
        final query = _sampleQuery();
        final expected = jsonEncode(query.build());
        final result = query.build();

        result['limit'] = 99;
        result.remove('where');

        expect(jsonEncode(query.build()), expected);
    });

    test('build changing a nested part of a result does not change the builder', ()
    {
        final query = _sampleQuery();
        final expected = jsonEncode(query.build());
        final dynamic result = query.build();

        result['where']['views']['in'].add(3);

        expect(jsonEncode(query.build()), expected);
    });

    for (final part in <String>['select', 'populate', 'where.and', 'where.or', 'joins.where', 'customParam'])
    {
        test('build changing any nested part of a result does not change the builder: $part', ()
        {
            final query = _sampleQuery();
            final expected = jsonEncode(query.build());
            final dynamic result = query.build();

            if (part == 'select')
            {
                result['select']['meta']['description'] = false;
            }

            if (part == 'populate')
            {
                result['populate']['users']['name'] = false;
            }

            if (part == 'where.and')
            {
                result['where']['and'][0]['status']['equals'] = 'draft';
            }

            if (part == 'where.or')
            {
                result['where']['or'][0]['featured']['equals'] = false;
            }

            if (part == 'joins.where')
            {
                result['joins']['comments']['where']['approved']['equals'] = false;
            }

            if (part == 'customParam')
            {
                result['ids'].add(3);
            }

            expect(jsonEncode(result), isNot(expected));
            expect(jsonEncode(query.build()), expected);
        });
    }

    for (final part in <String>['select', 'populate', 'where.and', 'where.or', 'joins.where', 'customParam'])
    {
        test('build later calls to any nested part do not change an earlier result: $part', ()
        {
            final query = _sampleQuery();
            final earlier = query.build();
            final earlierText = jsonEncode(earlier);

            if (part == 'select')
            {
                query.exclude(fields: <String>['meta.description']);
            }

            if (part == 'populate')
            {
                query.populate(collection: 'users', fields: <String>['email']);
            }

            if (part == 'where.and')
            {
                query.where(callback: (where) => where.and(callback: (group) => group.field(field: 'pinned').isEqualTo(value: true)));
            }

            if (part == 'where.or')
            {
                query.where(callback: (where) => where.or(callback: (alternative) => alternative.field(field: 'pinned').isEqualTo(value: true)));
            }

            if (part == 'joins.where')
            {
                query.join(callback: (join) => join.where(on: 'comments', callback: (where) => where.field(field: 'approved').isEqualTo(value: false)));
            }

            if (part == 'customParam')
            {
                query.addCustomParam(key: 'ids', value: <Object?>[3]);
            }

            expect(jsonEncode(query.build()), isNot(earlierText));
            expect(jsonEncode(earlier), earlierText);
        });
    }

    // ── Values are read when they are passed ────────────────────

    test('field value changed by the caller afterwards does not change the query', () async
    {
        final tags = <Object?>['a'];
        final query = QueryBuilder().where(callback: (where) => where.field(field: 'tags').isIn(values: tags));

        tags.add('b');

        expect(await _sentQuery(query: query), '?where%5Btags%5D%5Bin%5D%5B0%5D=a');
    });

    test('add custom param value changed by the caller afterwards does not change the query', ()
    {
        final values = <Object?>[1];
        final query = QueryBuilder().addCustomParam(key: 'ids', value: values);
        final expected = jsonEncode(query.build());

        values.add(2);

        expect(jsonEncode(query.build()), expected);
    });

    for (final value in <double>[double.nan, double.infinity, double.negativeInfinity])
    {
        test('field with a number json cannot represent throws when passed: $value', ()
        {
            final where = WhereBuilder();

            expect(() => where.field(field: 'views').isEqualTo(value: value), throwsA(isA<JsonUnsupportedObjectError>()));
        });
    }

    test('field with a value that contains itself throws when passed', ()
    {
        final cyclic = <String, Object?>{};
        cyclic['self'] = cyclic;
        final where = WhereBuilder();

        expect(() => where.field(field: 'data').isEqualTo(value: cyclic), throwsA(isA<JsonCyclicError>()));
    });

    // ── Reuse ───────────────────────────────────────────────────

    test('find reusing a query builder sends the same query each time', () async
    {
        final query = _sampleQuery();

        final first = await _sentQuery(query: query);
        final second = await _sentQuery(query: query);

        expect(second, first);
    });

    // ── Joins ───────────────────────────────────────────────────

    test('join disable wins regardless of call order', () async
    {
        final disabledFirst = await _sentQuery(query: QueryBuilder()
            .join(callback: (join) => join.disable(on: 'comments').limit(on: 'comments', value: 5)));
        final disabledLast = await _sentQuery(query: QueryBuilder()
            .join(callback: (join) => join.limit(on: 'comments', value: 5).disable(on: 'comments')));

        expect(disabledFirst, '?joins%5Bcomments%5D=false');
        expect(disabledLast, disabledFirst);
    });

    // ── Wire output ─────────────────────────────────────────────

    test('find with every supported value and parameter sends the recorded query', () async
    {
        final polygon = <String, Object?>{
            'type': 'Polygon',
            'coordinates': <Object?>[
                <Object?>[
                    <Object?>[12, 55],
                    <Object?>[13, 55],
                    <Object?>[12, 56],
                    <Object?>[12, 55],
                ],
            ],
        };

        final query = QueryBuilder()
            .limit(value: 10)
            .page(value: 2)
            .pagination(value: false)
            .sort(field: 'title')
            .sortByDescending(field: 'views')
            .depth(value: 1)
            .locale(value: 'sv')
            .fallbackLocale(value: 'en')
            .select(fields: <String>['title', 'meta.description'])
            .populate(collection: 'users', fields: <String>['name'])
            .where(callback: (where) => where
                .field(field: 'title').isEqualTo(value: 'Hello & ü, [x]')
                .field(field: 'views').isGreaterThan(value: 10)
                .field(field: 'views').isLessThan(value: 42)
                .field(field: 'rating').isLessThan(value: 3.14)
                .field(field: 'ratio').isEqualTo(value: 0.5)
                .field(field: 'big').isEqualTo(value: BigInt.parse('12345678901234567890'))
                .field(field: 'featured').isEqualTo(value: true)
                .field(field: 'publishedAt').isGreaterThan(value: DateTime.utc(2026, 3, 15, 10, 30))
                .field(field: 'deletedAt').isEqualTo(value: null)
                .field(field: 'tags').isIn(values: <Object?>['a', 'b', null])
                .field(field: 'location').isWithin(value: polygon)
                .and(callback: (group) => group.field(field: 'status').isEqualTo(value: 'published'))
                .or(callback: (alternative) => alternative.field(field: 'author').exists(value: true))
                .or(callback: (alternative) => alternative.field(field: 'editor').exists(value: false)))
            .join(callback: (join) => join
                .limit(on: 'comments', value: 5)
                .sort(on: 'comments', field: 'createdAt')
                .count(on: 'comments')
                .where(on: 'comments', callback: (where) => where.field(field: 'approved').isEqualTo(value: true)))
            .draft(value: true);

        final sent = await _sentQuery(query: query);

        final expected = <String>[
            'limit=10',
            'page=2',
            'pagination=false',
            'sort=title%2C-views',
            'depth=1',
            'locale=sv',
            'fallback-locale=en',
            'select%5Btitle%5D=true',
            'select%5Bmeta%5D%5Bdescription%5D=true',
            'populate%5Busers%5D%5Bname%5D=true',
            'where%5Btitle%5D%5Bequals%5D=Hello%20%26%20%C3%BC%2C%20%5Bx%5D',
            'where%5Bviews%5D%5Bgreater_than%5D=10',
            'where%5Bviews%5D%5Bless_than%5D=42',
            'where%5Brating%5D%5Bless_than%5D=3.14',
            'where%5Bratio%5D%5Bequals%5D=0.5',
            'where%5Bbig%5D%5Bequals%5D=12345678901234567890',
            'where%5Bfeatured%5D%5Bequals%5D=true',
            'where%5BpublishedAt%5D%5Bgreater_than%5D=2026-03-15T10%3A30%3A00.000Z',
            'where%5BdeletedAt%5D%5Bequals%5D=',
            'where%5Btags%5D%5Bin%5D%5B0%5D=a',
            'where%5Btags%5D%5Bin%5D%5B1%5D=b',
            'where%5Btags%5D%5Bin%5D%5B2%5D=',
            'where%5Blocation%5D%5Bwithin%5D%5Btype%5D=Polygon',
            'where%5Blocation%5D%5Bwithin%5D%5Bcoordinates%5D%5B0%5D%5B0%5D%5B0%5D=12',
            'where%5Blocation%5D%5Bwithin%5D%5Bcoordinates%5D%5B0%5D%5B0%5D%5B1%5D=55',
            'where%5Blocation%5D%5Bwithin%5D%5Bcoordinates%5D%5B0%5D%5B1%5D%5B0%5D=13',
            'where%5Blocation%5D%5Bwithin%5D%5Bcoordinates%5D%5B0%5D%5B1%5D%5B1%5D=55',
            'where%5Blocation%5D%5Bwithin%5D%5Bcoordinates%5D%5B0%5D%5B2%5D%5B0%5D=12',
            'where%5Blocation%5D%5Bwithin%5D%5Bcoordinates%5D%5B0%5D%5B2%5D%5B1%5D=56',
            'where%5Blocation%5D%5Bwithin%5D%5Bcoordinates%5D%5B0%5D%5B3%5D%5B0%5D=12',
            'where%5Blocation%5D%5Bwithin%5D%5Bcoordinates%5D%5B0%5D%5B3%5D%5B1%5D=55',
            'where%5Band%5D%5B0%5D%5Bstatus%5D%5Bequals%5D=published',
            'where%5Bor%5D%5B0%5D%5Bauthor%5D%5Bexists%5D=true',
            'where%5Bor%5D%5B1%5D%5Beditor%5D%5Bexists%5D=false',
            'joins%5Bcomments%5D%5Blimit%5D=5',
            'joins%5Bcomments%5D%5Bsort%5D=createdAt',
            'joins%5Bcomments%5D%5Bcount%5D=true',
            'joins%5Bcomments%5D%5Bwhere%5D%5Bapproved%5D%5Bequals%5D=true',
            'draft=true',
        ].join('&');

        expect(sent, '?$expected');
    });
}
