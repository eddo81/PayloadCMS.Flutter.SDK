import 'dart:convert';

import 'package:payload_cms_flutter_sdk/public/query/join_builder.dart';
import 'package:payload_cms_flutter_sdk/public/query/query_builder.dart';
import 'package:payload_cms_flutter_sdk/public/query/where_builder.dart';
import 'package:payload_cms_flutter_sdk/src/http/query_string_encoder.dart';
import 'package:test/test.dart';

final _encoder = QueryStringEncoder(addQueryPrefix: false, strictEncoding: false);

void main()
{
    test('join builder should produce correct nested object structure', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .where(on: 'posts', callback: (where) => where.field(field: 'author').isEqualTo(value: 'Alice'))
                    .sortByDescending(on: 'posts', field: 'title')
                    .limit(on: 'posts', value: 1);
            })
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'joins[posts][limit]=1&joins[posts][sort]=-title&joins[posts][where][author][equals]=Alice';

        expect(actual, expected);
    });

    test('join builder should disable a single join field', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder) => joinBuilder.disable(on: 'posts'))
            .build();

        // Payload tests joins[<field>] === 'false' per field. A top-level joins=false matches no
        // schema path and is discarded, so the field name has to be named.
        expect(_encoder.stringify(obj: params), 'joins[posts]=false');
    });

    test('join builder should disable only the named field', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .disable(on: 'posts')
                    .limit(on: 'comments', value: 2);
            })
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'joins[posts]=false&joins[comments][limit]=2');
    });

    test('join builder disable should override other options whatever the order', ()
    {
        final disableLast = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .limit(on: 'posts', value: 5)
                    .sort(on: 'posts', field: 'title')
                    .disable(on: 'posts');
            })
            .build();

        final disableFirst = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .disable(on: 'posts')
                    .limit(on: 'posts', value: 5)
                    .sort(on: 'posts', field: 'title');
            })
            .build();

        // Disabling a field and configuring it are mutually exclusive on the wire, so disable wins
        // either way rather than depending on call order.
        expect(_encoder.stringify(obj: disableLast), 'joins[posts]=false');
        expect(_encoder.stringify(obj: disableFirst), 'joins[posts]=false');
    });

    test('join builder disable should override where whatever the order', ()
    {
        final disableLast = QueryBuilder()
            .join(callback: (joinBuilder) => joinBuilder
                .where(on: 'posts', callback: (where) => where.field(field: 'status').isEqualTo(value: 'published'))
                .disable(on: 'posts'))
            .build();

        final disableFirst = QueryBuilder()
            .join(callback: (joinBuilder) => joinBuilder
                .disable(on: 'posts')
                .where(on: 'posts', callback: (where) => where.field(field: 'status').isEqualTo(value: 'published')))
            .build();

        expect(_encoder.stringify(obj: disableLast), 'joins[posts]=false');
        expect(_encoder.stringify(obj: disableFirst), 'joins[posts]=false');
    });

    test('join builder disable should keep the fields position', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder) => joinBuilder
                .limit(on: 'posts', value: 1)
                .limit(on: 'comments', value: 2)
                .disable(on: 'posts'))
            .build();

        expect(_encoder.stringify(obj: params), 'joins[posts]=false&joins[comments][limit]=2');
    });

    test('join builder where with no conditions should produce no output', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder) => joinBuilder.where(on: 'posts', callback: (where) {}))
            .build();

        expect(_encoder.stringify(obj: params), '');
    });

    test('join builder should ignore disable with an empty field name', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder) => joinBuilder.disable(on: ''))
            .build();

        expect(_encoder.stringify(obj: params), '');
    });

    test('join builder should overwrite duplicate results', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .where(on: 'posts', callback: (where) => where.field(field: 'author').isEqualTo(value: 'Alice'))
                    .where(on: 'posts', callback: (where) => where.field(field: 'author').isEqualTo(value: 'Bob'));
            })
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'joins[posts][where][author][equals]=Bob');
    });

    test('join builder should omit empty values', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder.sort(on: 'posts', field: '');
            })
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('join builder should support multiple join fields', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .limit(on: 'posts', value: 5)
                    .sort(on: 'posts', field: 'title')
                    .count(on: 'comments')
                    .limit(on: 'comments', value: 10);
            })
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'joins[posts][limit]=5&joins[posts][sort]=title&joins[comments][limit]=10&joins[comments][count]=true';

        expect(actual, expected);
    });

    test('join builder page should serialize after the limit', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder) => joinBuilder
                .page(on: 'posts', value: 2)
                .limit(on: 'posts', value: 1))
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'joins[posts][limit]=1&joins[posts][page]=2');
    });

    test('join builder should ignore invalid operations but keep valid ones', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .sort(on: 'posts', field: '')
                    .limit(on: 'posts', value: 3);
            })
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'joins[posts][limit]=3');
    });

    test('join builder should accumulate across multiple join calls', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder.limit(on: 'posts', value: 2);
            })
            .join(callback: (joinBuilder)
            {
                joinBuilder.sortByDescending(on: 'posts', field: 'title');
            })
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'joins[posts][limit]=2&joins[posts][sort]=-title');
    });

    test('join builder sort by descending with empty field should produce no output', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder.sortByDescending(on: 'posts', field: '');
            })
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('join builder sort by descending with already prefixed field should not double prefix', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder.sortByDescending(on: 'posts', field: '-title');
            })
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'joins[posts][sort]=-title');
    });

    test('join builder sort by descending with empty field should not create a clause', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .limit(on: 'posts', value: 2)
                    .sortByDescending(on: 'posts', field: '');
            })
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'joins[posts][limit]=2');
    });

    test('join builder should accumulate multiple where on different fields', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .where(on: 'posts', callback: (where) => where.field(field: 'status').isEqualTo(value: 'published'))
                    .where(on: 'posts', callback: (where) => where.field(field: 'author').isEqualTo(value: 'Alice'));
            })
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'joins[posts][where][status][equals]=published&joins[posts][where][author][equals]=Alice';

        expect(actual, expected);
    });

    test('join builder should support nested and groups', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder.where(on: 'posts', callback: (where) => where
                    .and(callback: (first) => first.field(field: 'status').isEqualTo(value: 'published'))
                    .and(callback: (second) => second.field(field: 'author').isEqualTo(value: 'Alice')));
            })
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'joins[posts][where][and][0][status][equals]=published&joins[posts][where][and][1][author][equals]=Alice';

        expect(actual, expected);
    });

    test('join builder should support nested or groups', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder.where(on: 'posts', callback: (where) => where
                    .or(callback: (first) => first.field(field: 'author').isEqualTo(value: 'Alice'))
                    .or(callback: (second) => second.field(field: 'author').isEqualTo(value: 'Bob')));
            })
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'joins[posts][where][or][0][author][equals]=Alice&joins[posts][where][or][1][author][equals]=Bob';

        expect(actual, expected);
    });

    test('join builder should support complex nested and or combinations', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder.where(on: 'posts', callback: (where) => where
                    .and(callback: (first) => first.field(field: 'status').isEqualTo(value: 'published'))
                    .and(callback: (second) => second
                        .or(callback: (inner) => inner.field(field: 'author').isEqualTo(value: 'Alice'))
                        .or(callback: (other) => other.field(field: 'author').isEqualTo(value: 'Bob'))));
            })
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'joins[posts][where][and][0][status][equals]=published&joins[posts][where][and][1][or][0][author][equals]=Alice&joins[posts][where][and][1][or][1][author][equals]=Bob';

        expect(actual, expected);
    });

    test('join builder should combine where with other join operations', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .where(on: 'posts', callback: (where) => where.field(field: 'status').isEqualTo(value: 'published'))
                    .limit(on: 'posts', value: 5)
                    .sort(on: 'posts', field: 'createdAt');
            })
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'joins[posts][limit]=5&joins[posts][sort]=createdAt&joins[posts][where][status][equals]=published';

        expect(actual, expected);
    });

    test('join builder should accumulate where and and on the same join field', ()
    {
        final params = QueryBuilder()
            .join(callback: (joinBuilder)
            {
                joinBuilder
                    .where(on: 'posts', callback: (where) => where.field(field: 'status').isEqualTo(value: 'published'))
                    .where(on: 'posts', callback: (where) => where
                        .and(callback: (first) => first.field(field: 'rating').isGreaterThan(value: 3))
                        .and(callback: (second) => second.field(field: 'featured').isEqualTo(value: true)));
            })
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'joins[posts][where][status][equals]=published&joins[posts][where][and][0][rating][greater_than]=3&joins[posts][where][and][1][featured][equals]=true';

        expect(actual, expected);
    });

    for (final on in <String>[''])
    {
        test('join builder where with no join field should produce no output: "$on"', ()
        {
            final params = QueryBuilder()
                .join(callback: (joinBuilder) => joinBuilder.where(on: on, callback: (where) => where.field(field: 'status').isEqualTo(value: 'published')))
                .build();

            expect(_encoder.stringify(obj: params), '');
        });
    }

    for (final on in <String>[''])
    {
        test('join builder where with no join field should not run the callback: "$on"', ()
        {
            var callbackRan = false;

            QueryBuilder()
                .join(callback: (joinBuilder) => joinBuilder.where(on: on, callback: (where) { callbackRan = true; }));

            expect(callbackRan, isFalse);
        });
    }

    test('join builder where builder used after its callback should reach the query', ()
    {
        late WhereBuilder saved;
        final query = QueryBuilder()
            .join(callback: (joinBuilder) => joinBuilder.where(on: 'posts', callback: (where)
            {
                saved = where;
                where.field(field: 'status').isEqualTo(value: 'published');
            }));

        saved.field(field: 'rating').isGreaterThan(value: 3);

        final expected = 'joins[posts][where][status][equals]=published&joins[posts][where][rating][greater_than]=3';

        expect(_encoder.stringify(obj: query.build()), expected);
    });

    test('join builder where callback that throws should keep the conditions added before it', ()
    {
        final query = QueryBuilder();

        expect(() => query.join(callback: (joinBuilder) => joinBuilder.where(on: 'posts', callback: (where) => where
            .field(field: 'status').isEqualTo(value: 'published')
            .field(field: 'rating').isGreaterThan(value: double.nan))), throwsA(isA<JsonUnsupportedObjectError>()));

        expect(_encoder.stringify(obj: query.build()), 'joins[posts][where][status][equals]=published');
    });

    test('join builder used after its callback should reach the query', ()
    {
        late JoinBuilder saved;
        final query = QueryBuilder()
            .join(callback: (joinBuilder) => saved = joinBuilder);

        saved.limit(on: 'posts', value: 1);

        expect(_encoder.stringify(obj: query.build()), 'joins[posts][limit]=1');
    });
}
