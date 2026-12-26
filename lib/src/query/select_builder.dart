/// Builds the list of fields to return with, or leave out of, each document.
///
/// Used through `QueryBuilder.select` and `QueryBuilder.exclude`.
class SelectBuilder
{
    final List<_SelectClause> _clauses = <_SelectClause>[];

    /// Determines whether any part of a dot-separated field name is empty.
    ///
    /// [segments] are the parts of the field name, split on `.`.
    /// Returns `true` if any part is empty, such as in `'group..number'` or `'.number'`.
    static bool _hasEmptySegment({required List<String> segments})
    {
        for (final segment in segments)
        {
            if (segment.isEmpty)
            {
                return true;
            }
        }

        return false;
    }

    /// Merges one field's entry into the combined `select` object.
    ///
    /// Where both hold nested fields under the same name, the nested fields are merged.
    /// Otherwise the incoming value replaces the existing one, so a later call wins.
    /// [target] is the combined object being built, changed in place, and [source] the entry to merge in.
    static void _mergeSelectClauses({required Map<String, Object?> target, required Map<String, Object?> source})
    {
        for (final entry in source.entries)
        {
            final existingNested = target[entry.key];
            final sourceNested = entry.value;

            if (existingNested is Map<String, Object?> && sourceNested is Map<String, Object?>)
            {
                _mergeSelectClauses(target: existingNested, source: sourceNested);
            }
            else
            {
                target[entry.key] = entry.value;
            }
        }
    }

    /// Returns only the given fields of each document.
    ///
    /// Call it again to add more fields. Use dot notation for nested fields, such as
    /// `'group.number'`.
    ///
    /// Empty field names, and names with an empty part such as `'group..number'`, are ignored.
    ///
    /// [fields] are the fields to include. Returns the current [SelectBuilder] instance.
    SelectBuilder select({required List<String> fields})
    {
        for (final field in fields)
        {
            if (field.isEmpty)
            {
                continue;
            }

            final segments = field.split('.');

            if (_hasEmptySegment(segments: segments))
            {
                continue;
            }

            _clauses.add(_SelectClause(segments: segments, value: true));
        }

        return this;
    }

    /// Leaves the given fields out of each document.
    ///
    /// Call it again to leave out more fields. Use dot notation for nested fields, such as
    /// `'group.number'`.
    ///
    /// Empty field names, and names with an empty part such as `'group..number'`, are ignored.
    ///
    /// [fields] are the fields to leave out. Returns the current [SelectBuilder] instance.
    SelectBuilder exclude({required List<String> fields})
    {
        for (final field in fields)
        {
            if (field.isEmpty)
            {
                continue;
            }

            final segments = field.split('.');

            if (_hasEmptySegment(segments: segments))
            {
                continue;
            }

            _clauses.add(_SelectClause(segments: segments, value: false));
        }

        return this;
    }

    /// Builds the final `select` object from all configured fields.
    ///
    /// Returns the `select` object, or `null` if no fields were configured.
    Map<String, Object?>? build()
    {
        if (_clauses.isEmpty)
        {
            return null;
        }

        final result = <String, Object?>{};

        for (final clause in _clauses)
        {
            _mergeSelectClauses(target: result, source: clause.build());
        }

        return result;
    }
}

/// Represents a single field path in a `select` clause,
/// targeting either inclusion (`true`) or exclusion (`false`).
class _SelectClause
{
    final List<String> _segments;
    final bool _value;

    _SelectClause({required List<String> segments, required bool value}) :
        _segments = segments,
        _value = value;

    /// Builds the nested object structure for this field path.
    ///
    /// For example, segments `['group', 'number']` with the value `true`
    /// produce `{'group': {'number': true}}`.
    Map<String, Object?> build()
    {
        var result = <String, Object?>
        {
            _segments[_segments.length - 1]: _value
        };

        for (var index = _segments.length - 2; index >= 0; index--)
        {
            result = <String, Object?>
            {
                _segments[index]: result
            };
        }

        return result;
    }
}
