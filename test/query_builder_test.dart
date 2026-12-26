import 'dart:convert';

import 'package:payload_cms_flutter_sdk/public/extensions/query_builder_extensions.dart';
import 'package:payload_cms_flutter_sdk/public/query/query_builder.dart';
import 'package:payload_cms_flutter_sdk/public/query/where_builder.dart';
import 'package:payload_cms_flutter_sdk/src/http/query_string_encoder.dart';
import 'package:test/test.dart';

import 'test_helpers.dart';

final _encoder = QueryStringEncoder(addQueryPrefix: false, strictEncoding: false);

void main()
{
    test('sort and sort by descending should serialize as comma separated list', ()
    {
        final params = QueryBuilder()
            .sort(field: 'date')
            .sortByDescending(field: 'title')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'sort=date,-title');
    });

    test('sort with empty field should produce no output', ()
    {
        final params = QueryBuilder()
            .sort(field: '')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('sort with empty field should not add separator between valid fields', ()
    {
        final params = QueryBuilder()
            .sort(field: 'date')
            .sort(field: '')
            .sort(field: 'title')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'sort=date,title');
    });

    test('sort by descending with empty field should produce no output', ()
    {
        final params = QueryBuilder()
            .sortByDescending(field: '')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('sort by descending with already prefixed field should not double prefix', ()
    {
        final params = QueryBuilder()
            .sortByDescending(field: '-title')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'sort=-title');
    });

    test('sort by descending with empty field should not add separator between valid fields', ()
    {
        final params = QueryBuilder()
            .sort(field: 'date')
            .sortByDescending(field: '')
            .sortByDescending(field: 'title')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'sort=date,-title');
    });

    test('locale and fallback locale should serialize', ()
    {
        final params = QueryBuilder()
            .locale(value: 'sv')
            .fallbackLocale(value: 'en')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'locale=sv&fallback-locale=en');
    });

    test('locale with empty value should produce no output', ()
    {
        final params = QueryBuilder()
            .locale(value: '')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('fallback locale with empty value should produce no output', ()
    {
        final params = QueryBuilder()
            .fallbackLocale(value: '')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('empty locale should not suppress other parameters', ()
    {
        final params = QueryBuilder()
            .locale(value: '')
            .limit(value: 5)
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'limit=5');
    });

    test('sort with whitespace field should be sent as given', ()
    {
        final params = QueryBuilder()
            .sort(field: ' ')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'sort=%20');
    });

    test('populate should serialize as collection keyed select shape', ()
    {
        final params = QueryBuilder()
            .populate(collection: 'users', fields: <String>['name'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'populate[users][name]=true');
    });

    test('populate should support multiple collections', ()
    {
        final params = QueryBuilder()
            .populate(collection: 'users', fields: <String>['name'])
            .populate(collection: 'boards', fields: <String>['title'])
            .build();

        final actual = TestHelpers.normalize(qs: _encoder.stringify(obj: params));
        final expected = TestHelpers.normalize(qs: 'populate[users][name]=true&populate[boards][title]=true');

        expect(actual, expected);
    });

    test('populate repeated calls for same collection should merge additively', ()
    {
        final params = QueryBuilder()
            .populate(collection: 'users', fields: <String>['name'])
            .populate(collection: 'users', fields: <String>['avatar'])
            .build();

        final actual = TestHelpers.normalize(qs: _encoder.stringify(obj: params));
        final expected = TestHelpers.normalize(qs: 'populate[users][name]=true&populate[users][avatar]=true');

        expect(actual, expected);
    });

    test('populate should expand dot notation into nested shape', ()
    {
        final params = QueryBuilder()
            .populate(collection: 'users', fields: <String>['group.number'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'populate[users][group][number]=true');
    });

    test('populate with empty collection slug should be skipped', ()
    {
        final params = QueryBuilder()
            .populate(collection: '', fields: <String>['name'])
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('draft should serialize as lowercase boolean', ()
    {
        final params = QueryBuilder()
            .draft(value: true)
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'draft=true');
    });

    test('trash should serialize as lowercase boolean', ()
    {
        final params = QueryBuilder()
            .trash(value: true)
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'trash=true');
    });

    test('autosave should serialize as lowercase boolean', ()
    {
        final params = QueryBuilder()
            .autosave(value: true)
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'autosave=true');
    });

    test('add custom param should serialize arbitrary key value', ()
    {
        final params = QueryBuilder()
            .addCustomParam(key: 'myParam', value: 'myValue')
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'myParam=myValue');
    });

    test('add custom param should override built in on collision', ()
    {
        final params = QueryBuilder()
            .limit(value: 5)
            .addCustomParam(key: 'limit', value: 10)
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'limit=10');
    });

    test('pagination should serialize as lowercase boolean', ()
    {
        final params = QueryBuilder()
            .pagination(value: false)
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'pagination=false');
    });

    test('where with nested or group should flatten correctly', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .or(callback: (first) => first.field(field: 'title').isEqualTo(value: 'foo'))
                .or(callback: (second) => second.field(field: 'title').isEqualTo(value: 'bar')))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'where[or][0][title][equals]=foo&where[or][1][title][equals]=bar';

        expect(actual, expected);
    });

    test('mixed logical nesting and containing or should flatten correctly', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .and(callback: (first) => first.field(field: 'status').isEqualTo(value: 'published'))
                .and(callback: (second) => second
                    .or(callback: (inner) => inner.field(field: 'title').isEqualTo(value: 'foo'))
                    .or(callback: (other) => other.field(field: 'title').isEqualTo(value: 'bar'))))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = <String>
        [
            'where[and][0][status][equals]=published',
            'where[and][1][or][0][title][equals]=foo',
            'where[and][1][or][1][title][equals]=bar'
        ].join('&');

        expect(actual, expected);
    });

    test('multiple where calls should merge fields correctly', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'foo'))
            .where(callback: (where) => where.field(field: 'status').isEqualTo(value: 'published'))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'where[title][equals]=foo&where[status][equals]=published';

        expect(TestHelpers.normalize(qs: actual), TestHelpers.normalize(qs: expected));
    });

    test('or groups should produce correct nested tree', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .or(callback: (first) => first.field(field: 'title').isEqualTo(value: 'foo'))
                .or(callback: (second) => second.field(field: 'status').isEqualTo(value: 'published')))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'where[or][0][title][equals]=foo&where[or][1][status][equals]=published';

        expect(actual, expected);
    });

    test('query builder should overwrite where result instead of merging', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .field(field: 'title').isEqualTo(value: 'foo')
                .field(field: 'title').isEqualTo(value: 'bar'))
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'where[title][equals]=bar');
    });

    test('where several operators on one field should share the field', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .field(field: 'views').isGreaterThan(value: 10)
                .field(field: 'views').isLessThan(value: 600))
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'where[views][greater_than]=10&where[views][less_than]=600');
    });

    test('where or element should hold several conditions', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .or(callback: (first) => first
                    .field(field: 'author').isEqualTo(value: 'alice')
                    .field(field: 'featured').isEqualTo(value: true))
                .or(callback: (second) => second.field(field: 'rating').isGreaterThan(value: 4)))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = <String>
        [
            'where[or][0][author][equals]=alice',
            'where[or][0][featured][equals]=true',
            'where[or][1][rating][greater_than]=4'
        ].join('&');

        expect(actual, expected);
    });

    test('where repeated or calls should add elements', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .or(callback: (first) => first.field(field: 'title').isEqualTo(value: 'foo'))
                .or(callback: (second) => second.field(field: 'title').isEqualTo(value: 'bar')))
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'where[or][0][title][equals]=foo&where[or][1][title][equals]=bar');
    });

    test('where should write fields before and and or groups', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .or(callback: (first) => first.field(field: 'title').isEqualTo(value: 'foo'))
                .and(callback: (second) => second.field(field: 'views').isGreaterThan(value: 10))
                .field(field: 'status').isEqualTo(value: 'published'))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = <String>
        [
            'where[status][equals]=published',
            'where[and][0][views][greater_than]=10',
            'where[or][0][title][equals]=foo'
        ].join('&');

        expect(actual, expected);
    });

    test('empty in list should be sent', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where.field(field: 'title').isIn(values: <Object?>[]))
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'where[title][in][]');
    });

    test('empty in list inside or should keep its element', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .or(callback: (first) => first.field(field: 'title').isIn(values: <Object?>[]))
                .or(callback: (second) => second.field(field: 'views').isEqualTo(value: 1)))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'where[or][0][title][in][]&where[or][1][views][equals]=1';

        expect(actual, expected);
    });

    test('where with no conditions should produce no output', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) {})
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, '');
    });

    test('top level parameters should follow a fixed order whatever the call order', ()
    {
        final params = QueryBuilder()
            .addCustomParam(key: 'draft', value: true)
            .join(callback: (join) => join.limit(on: 'comments', value: 5))
            .where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'foo'))
            .populate(collection: 'users', fields: <String>['name'])
            .select(fields: <String>['title'])
            .fallbackLocale(value: 'en')
            .locale(value: 'sv')
            .depth(value: 1)
            .sort(field: 'title')
            .pagination(value: false)
            .page(value: 2)
            .limit(value: 10)
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = <String>
        [
            'limit=10',
            'page=2',
            'pagination=false',
            'sort=title',
            'depth=1',
            'locale=sv',
            'fallback-locale=en',
            'select[title]=true',
            'populate[users][name]=true',
            'where[title][equals]=foo',
            'joins[comments][limit]=5',
            'draft=true'
        ].join('&');

        expect(actual, expected);
    });

    test('add custom param colliding with a built in should keep the built ins position', ()
    {
        final params = QueryBuilder()
            .limit(value: 5)
            .page(value: 2)
            .addCustomParam(key: 'limit', value: 10)
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'limit=10&page=2');
    });

    test('populate collections should keep the order of their first call', ()
    {
        final params = QueryBuilder()
            .populate(collection: 'users', fields: <String>['name'])
            .populate(collection: 'media', fields: <String>['alt'])
            .populate(collection: 'users', fields: <String>['email'])
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'populate[users][name]=true&populate[users][email]=true&populate[media][alt]=true';

        expect(actual, expected);
    });

    test('where fields from separate where calls should keep call order', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where.field(field: 'title').isEqualTo(value: 'foo'))
            .where(callback: (where) => where.field(field: 'status').isEqualTo(value: 'published'))
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'where[title][equals]=foo&where[status][equals]=published');
    });

    test('where rewritten operator should keep the field and operator position', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .field(field: 'views').isGreaterThan(value: 1)
                .field(field: 'title').isEqualTo(value: 'foo')
                .field(field: 'views').isLessThan(value: 9)
                .field(field: 'views').isGreaterThan(value: 5))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = 'where[views][greater_than]=5&where[views][less_than]=9&where[title][equals]=foo';

        expect(actual, expected);
    });

    test('where empty or group should keep its index', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .or(callback: (first) {})
                .or(callback: (second) => second.field(field: 'title').isEqualTo(value: 'bar')))
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'where[or][1][title][equals]=bar');
    });

    test('where empty and group should keep its index', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .and(callback: (first) {})
                .and(callback: (second) => second.field(field: 'title').isEqualTo(value: 'bar')))
            .build();

        final actual = _encoder.stringify(obj: params);

        expect(actual, 'where[and][1][title][equals]=bar');
    });

    test('where builder used after its callback should reach the query', ()
    {
        late WhereBuilder saved;
        final query = QueryBuilder()
            .where(callback: (where) => saved = where.field(field: 'status').isEqualTo(value: 'published'));

        saved.field(field: 'rating').isGreaterThan(value: 3);

        expect(_encoder.stringify(obj: query.build()), 'where[status][equals]=published&where[rating][greater_than]=3');
    });

    test('where and group builder used after its callback should reach the query', ()
    {
        late WhereBuilder saved;
        final query = QueryBuilder()
            .where(callback: (where) => where.and(callback: (group) => saved = group.field(field: 'status').isEqualTo(value: 'published')));

        saved.field(field: 'rating').isGreaterThan(value: 3);

        expect(_encoder.stringify(obj: query.build()), 'where[and][0][status][equals]=published&where[and][0][rating][greater_than]=3');
    });

    test('where or group builder used after its callback should reach the query', ()
    {
        late WhereBuilder saved;
        final query = QueryBuilder()
            .where(callback: (where) => where.or(callback: (group) => saved = group.field(field: 'status').isEqualTo(value: 'published')));

        saved.field(field: 'rating').isGreaterThan(value: 3);

        expect(_encoder.stringify(obj: query.build()), 'where[or][0][status][equals]=published&where[or][0][rating][greater_than]=3');
    });

    test('where callback that throws should keep the conditions added before it', ()
    {
        final query = QueryBuilder();

        expect(() => query.where(callback: (where) => where
            .field(field: 'status').isEqualTo(value: 'published')
            .field(field: 'rating').isGreaterThan(value: double.nan)), throwsA(isA<JsonUnsupportedObjectError>()));

        expect(_encoder.stringify(obj: query.build()), 'where[status][equals]=published');
    });

    test('field methods should each send their operator', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where
                .field(field: 'a').isEqualTo(value: 1)
                .field(field: 'b').isNotEqualTo(value: 1)
                .field(field: 'c').isGreaterThan(value: 1)
                .field(field: 'd').isGreaterThanOrEqualTo(value: 1)
                .field(field: 'e').isLessThan(value: 1)
                .field(field: 'f').isLessThanOrEqualTo(value: 1)
                .field(field: 'g').isIn(values: <Object?>[1])
                .field(field: 'h').isNotIn(values: <Object?>[1])
                .field(field: 'i').containsAll(values: <Object?>[1])
                .field(field: 'j').contains(value: 'x')
                .field(field: 'k').isLike(value: 'x')
                .field(field: 'l').isNotLike(value: 'x')
                .field(field: 'm').exists(value: false)
                .field(field: 'n').isWithin(value: 'x')
                .field(field: 'o').intersects(value: 'x')
                .field(field: 'p').isNear(value: 'x'))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = <String>
        [
            'where[a][equals]=1',
            'where[b][not_equals]=1',
            'where[c][greater_than]=1',
            'where[d][greater_than_equal]=1',
            'where[e][less_than]=1',
            'where[f][less_than_equal]=1',
            'where[g][in][0]=1',
            'where[h][not_in][0]=1',
            'where[i][all][0]=1',
            'where[j][contains]=x',
            'where[k][like]=x',
            'where[l][not_like]=x',
            'where[m][exists]=false',
            'where[n][within]=x',
            'where[o][intersects]=x',
            'where[p][near]=x'
        ].join('&');

        expect(actual, expected);
    });

    test('field list methods should accept any element type', ()
    {
        final views = <int>[10, 20];
        final tags = <String>['a', 'b'];

        final params = QueryBuilder()
            .where(callback: (where) => where
                .field(field: 'views').isIn(values: views)
                .field(field: 'tags').isNotIn(values: tags)
                .field(field: 'labels').containsAll(values: <Object?>['x', 'y']))
            .build();

        final actual = _encoder.stringify(obj: params);
        final expected = <String>
        [
            'where[views][in][0]=10',
            'where[views][in][1]=20',
            'where[tags][not_in][0]=a',
            'where[tags][not_in][1]=b',
            'where[labels][all][0]=x',
            'where[labels][all][1]=y'
        ].join('&');

        expect(actual, expected);
    });

    test('field exists with no value should send true', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where.field(field: 'author').exists())
            .build();

        expect(_encoder.stringify(obj: params), 'where[author][exists]=true');
    });

    test('field with no comparison should add nothing', ()
    {
        final params = QueryBuilder()
            .where(callback: (where) => where.field(field: 'title'))
            .build();

        expect(_encoder.stringify(obj: params), '');
    });
}
