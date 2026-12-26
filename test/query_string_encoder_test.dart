import 'package:payload_cms_flutter_sdk/src/extensions/json_extensions.dart';
import 'package:payload_cms_flutter_sdk/src/http/query_string_encoder.dart';
import 'package:test/test.dart';

import 'test_helpers.dart';

final _encoder = QueryStringEncoder(addQueryPrefix: false, strictEncoding: false);

final _strictEncoder = QueryStringEncoder(addQueryPrefix: false, strictEncoding: true);

// The SDK hands the encoder a JSON tree made by the platform serializer; the tests build it the
// same way, so each expectation covers the conversion and the encoding together.
Map<String, Object?> _tree({required Map<String, Object?> obj})
{
    return obj.toNode() as Map<String, Object?>;
}

class _GeoPoint
{
    final double latitude;
    final double longitude;

    _GeoPoint({required this.latitude, required this.longitude});

    Map<String, Object?> toJson()
    {
        return <String, Object?>{'latitude': latitude, 'longitude': longitude};
    }
}

void main()
{
    test('should serialize flat object', ()
    {
        final obj = <String, Object?>{'limit': 10, 'page': 2};
        final queryString = TestHelpers.normalize(qs: _encoder.stringify(obj: _tree(obj: obj)));
        final expected = TestHelpers.normalize(qs: 'limit=10&page=2');

        expect(queryString, expected);
    });

    test('should encode nested objects', ()
    {
        final obj = <String, Object?>
        {
            'nested': <String, Object?>{'key': 'value'}
        };
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'nested[key]=value');
    });

    test('should encode arrays with indices', ()
    {
        final obj = <String, Object?>
        {
            'items': <Object?>['a', 'b']
        };
        final queryString = TestHelpers.normalize(qs: _encoder.stringify(obj: _tree(obj: obj)));
        final expected = TestHelpers.normalize(qs: 'items[0]=a&items[1]=b');

        expect(queryString, expected);
    });

    test('should encode special characters in keys and values', ()
    {
        final obj = <String, Object?>{'spaced key': 'hello world'};
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'spaced%20key=hello%20world');
    });

    test('should encode exclamation marks, quotes, parentheses and asterisks', ()
    {
        final obj = <String, Object?>{"it's (a) key!*": "it's (a) test!*"};
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'it%27s%20%28a%29%20key%21%2A=it%27s%20%28a%29%20test%21%2A');
    });

    test('should encode date values as iso strings', ()
    {
        final date = DateTime.utc(2024, 1, 1, 12);
        final obj = <String, Object?>{'createdAt': date};
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        // 2024-01-01T12:00:00.000Z — colons become %3A
        expect(queryString, 'createdAt=2024-01-01T12%3A00%3A00.000Z');
    });

    test('should convert local dates to utc', ()
    {
        final date = DateTime(2024, 1, 1, 12);
        final obj = <String, Object?>{'createdAt': date};
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        // A literal expectation here would depend on the machine's timezone and break on a UTC
        // build agent, so assert the instant instead: whatever was emitted must reparse to the
        // same moment the caller supplied.
        final emitted = Uri.decodeComponent(queryString.replaceAll('createdAt=', ''));
        final reparsed = DateTime.parse(emitted);

        expect(emitted, endsWith('Z'));
        expect(reparsed, date.toUtc());
    });

    test('should truncate rather than round sub millisecond dates', ()
    {
        // 0.999 of a millisecond past the second: truncation gives .000, rounding would give .001.
        final date = DateTime.utc(2024, 1, 1, 12, 0, 0, 0, 999);
        final obj = <String, Object?>{'createdAt': date};
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'createdAt=2024-01-01T12%3A00%3A00.000Z');
    });

    test('should render null as an empty value', ()
    {
        final obj = <String, Object?>
        {
            'keep': 'yes',
            'empty': null
        };
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        // The key survives. Dropping it would remove the filter and widen the result set.
        expect(queryString, 'keep=yes&empty=');
    });

    test('should render nested null as an empty value', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>
            {
                'views': <String, Object?>{'equals': null}
            }
        };
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'where[views][equals]=');
    });

    test('should render null array elements as empty values', ()
    {
        final obj = <String, Object?>
        {
            'ids': <Object?>[null, 1]
        };
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        // The index must stay aligned with the caller's list, so the empty element is emitted
        // rather than collapsed away.
        expect(queryString, 'ids[0]=&ids[1]=1');
    });

    test('should encode an object as its toJson result', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>{'field': _GeoPoint(latitude: 12, longitude: 55.5)}
        };
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'where[field][latitude]=12&where[field][longitude]=55.5');
    });

    test('should encode every numeric type', ()
    {
        final numericValues = <Object, String>
        {
            -5: '-5',
            42: '42',
            1.5: '1.5',
            BigInt.parse('123456789012345678901234567890'): '123456789012345678901234567890',
        };

        for (final entry in numericValues.entries)
        {
            final obj = <String, Object?>{'n': entry.key};
            final queryString = _encoder.stringify(obj: _tree(obj: obj));

            expect(queryString, 'n=${entry.value}');
        }
    });

    test('should encode whole number doubles without a fraction', ()
    {
        final obj = <String, Object?>
        {
            'price': 100.0,
            'list': <Object?>[1.0],
            'text': '1.0'
        };
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        // Only a number loses its fraction. A string is sent as written.
        expect(queryString, 'price=100&list[0]=1&text=1.0');
    });

    test('should encode string keyed dictionaries of any value type', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Map<String, int>>
            {
                'views': <String, int>{'greater_than': 10}
            }
        };
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'where[views][greater_than]=10');
    });

    test('should encode typed arrays', ()
    {
        final obj = <String, Object?>{'ids': <int>[1, 2]};
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'ids[0]=1&ids[1]=2');
    });

    test('should encode any value inside a list', ()
    {
        final obj = <String, Object?>
        {
            'ids': <Object?>[1, DateTime.utc(2024, 1, 1, 12)]
        };

        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'ids[0]=1&ids[1]=2024-01-01T12%3A00%3A00.000Z');
    });

    test('should encode a shared value twice', ()
    {
        final shared = <String, Object?>{'equals': 1};
        final obj = <String, Object?>{'a': shared, 'b': shared};
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, 'a[equals]=1&b[equals]=1');
    });

    test('should percent encode structural brackets in strict mode', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>
            {
                'title': <String, Object?>{'equals': 'foo'}
            }
        };

        // The brackets the encoder generates itself, not ones that arrived in the data.
        expect(_strictEncoder.stringify(obj: _tree(obj: obj)), 'where%5Btitle%5D%5Bequals%5D=foo');
        expect(_encoder.stringify(obj: _tree(obj: obj)), 'where[title][equals]=foo');
    });

    test('should percent encode array index brackets in strict mode', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>
            {
                'or': <Object?>
                [
                    <String, Object?>
                    {
                        'title': <String, Object?>{'equals': 'foo'}
                    }
                ]
            }
        };

        expect(_strictEncoder.stringify(obj: _tree(obj: obj)), 'where%5Bor%5D%5B0%5D%5Btitle%5D%5Bequals%5D=foo');
        expect(_encoder.stringify(obj: _tree(obj: obj)), 'where[or][0][title][equals]=foo');
    });

    test('should percent encode commas in strict mode', ()
    {
        final obj = <String, Object?>{'sort': 'a,-b'};

        // A comma that arrived in the data rather than one the encoder generated.
        expect(_strictEncoder.stringify(obj: _tree(obj: obj)), 'sort=a%2C-b');
        expect(_encoder.stringify(obj: _tree(obj: obj)), 'sort=a,-b');
    });

    test('should write an empty array as its key with empty brackets', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>
            {
                'title': <String, Object?>{'in': <Object?>[]}
            }
        };

        expect(_encoder.stringify(obj: _tree(obj: obj)), 'where[title][in][]');
        expect(_strictEncoder.stringify(obj: _tree(obj: obj)), 'where%5Btitle%5D%5Bin%5D%5B%5D');
    });

    test('should write an empty array beside other operators', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>
            {
                'views': <String, Object?>
                {
                    'in': <Object?>[],
                    'greater_than': 1,
                }
            }
        };

        expect(_encoder.stringify(obj: _tree(obj: obj)), 'where[views][in][]&where[views][greater_than]=1');
    });

    test('should write an empty array inside an array at its index', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>
            {
                'tags': <String, Object?>
                {
                    'in': <Object?>['a', <Object?>[], 'b']
                }
            }
        };

        expect(_encoder.stringify(obj: _tree(obj: obj)), 'where[tags][in][0]=a&where[tags][in][1][]&where[tags][in][2]=b');
    });

    test('should write an array holding only an empty array', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>
            {
                'tags': <String, Object?>
                {
                    'in': <Object?>[<Object?>[]]
                }
            }
        };

        expect(_encoder.stringify(obj: _tree(obj: obj)), 'where[tags][in][0][]');
    });

    test('should still write nothing for an empty object', ()
    {
        final obj = <String, Object?>
        {
            'where': <String, Object?>
            {
                'tags': <String, Object?>
                {
                    'in': <Object?>['a', <String, Object?>{}, 'b']
                }
            }
        };

        // An element that writes nothing keeps its index.
        expect(_encoder.stringify(obj: _tree(obj: obj)), 'where[tags][in][0]=a&where[tags][in][2]=b');
    });

    test('should return empty string for empty object', ()
    {
        final obj = <String, Object?>{};
        final queryString = _encoder.stringify(obj: _tree(obj: obj));

        expect(queryString, '');
    });
}
