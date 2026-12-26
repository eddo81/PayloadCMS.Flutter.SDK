import 'package:meta/meta.dart';

import 'where_builder.dart';

/// Builds options for a query's join fields, such as limits, sorting and filter conditions.
///
/// Used through `QueryBuilder.join`.
class JoinBuilder
{
    final List<_JoinClause> _clauses = <_JoinClause>[];

    /// Finds or creates the [_JoinClause] for the given join field.
    ///
    /// [on] is the `Join Field` name.
    /// Returns `null` if the join field name is empty, so the operation is skipped.
    _JoinClause? _getOrCreateClause({required String on})
    {
        if (on.isEmpty)
        {
            return null;
        }

        var clause = _clauses.where((clause) => clause.on == on).firstOrNull;

        if (clause == null)
        {
            clause = _JoinClause(on: on);
            _clauses.add(clause);
        }

        return clause;
    }

    /// Limits the number of joined documents returned.
    ///
    /// [on] is the `Join Field` name, and [value] the maximum document count (default 10).
    /// Returns the current [JoinBuilder] instance.
    JoinBuilder limit({required String on, required int value})
    {
        final clause = _getOrCreateClause(on: on);

        if (clause != null)
        {
            clause.limit = value;
        }

        return this;
    }

    /// Sets the page of joined documents to retrieve (1-based).
    ///
    /// [on] is the `Join Field` name, and [value] the page number.
    /// Returns the current [JoinBuilder] instance.
    JoinBuilder page({required String on, required int value})
    {
        final clause = _getOrCreateClause(on: on);

        if (clause != null)
        {
            clause.page = value;
        }

        return this;
    }

    /// Sorts joined documents ascending by the given field.
    ///
    /// An empty field name is ignored.
    ///
    /// [on] is the `Join Field` name, and [field] the field name to sort by.
    /// Returns the current [JoinBuilder] instance.
    JoinBuilder sort({required String on, required String field})
    {
        if (field.isEmpty)
        {
            return this;
        }

        final clause = _getOrCreateClause(on: on);

        if (clause != null)
        {
            clause.sort = field;
        }

        return this;
    }

    /// Sorts joined documents descending by the given field.
    ///
    /// Automatically prefixes the field with `-` if needed.
    ///
    /// An empty field name is ignored.
    ///
    /// [on] is the `Join Field` name, and [field] the field name to sort by.
    /// Returns the current [JoinBuilder] instance.
    JoinBuilder sortByDescending({required String on, required String field})
    {
        if (field.isNotEmpty && !field.startsWith('-'))
        {
            field = '-$field';
        }

        return sort(on: on, field: field);
    }

    /// Toggles the count of joined documents in the response.
    ///
    /// [on] is the `Join Field` name, and [value] whether to include the count. Defaults to `true`.
    /// Returns the current [JoinBuilder] instance.
    JoinBuilder count({required String on, bool value = true})
    {
        final clause = _getOrCreateClause(on: on);

        if (clause != null)
        {
            clause.count = value;
        }

        return this;
    }

    /// Adds filter conditions for the documents of a join field.
    ///
    /// Repeated calls for the same join field add to the same set of conditions.
    ///
    /// [on] is the `Join Field` name.
    /// [callback] receives a [WhereBuilder] instance used to define the conditions.
    /// Returns the current [JoinBuilder] instance.
    JoinBuilder where({required String on, required void Function(WhereBuilder) callback})
    {
        final clause = _getOrCreateClause(on: on);

        if (clause != null)
        {
            callback(clause.where);
        }

        return this;
    }

    /// Switches off a single `Join Field`, so the server omits it from each document.
    ///
    /// Overrides any other options set on the same field, whichever order they are
    /// called in.
    ///
    /// [on] is the `Join Field` name. Returns the current [JoinBuilder] instance.
    JoinBuilder disable({required String on})
    {
        final clause = _getOrCreateClause(on: on);

        if (clause != null)
        {
            clause.disabled = true;
        }

        return this;
    }

    /// Builds the final `joins` object from all configured join fields.
    ///
    /// Returns the `joins` object, or `null` if no join fields were configured.
    @internal
    Map<String, Object?>? build()
    {
        if (_clauses.isEmpty)
        {
            return null;
        }

        final result = <String, Object?>{};

        for (final clause in _clauses)
        {
            for (final entry in clause.build().entries)
            {
                result[entry.key] = entry.value;
            }
        }

        return result;
    }
}

/// Accumulates join-scoped operations for a single `Join Field`.
///
/// Used internally by [JoinBuilder] to collect
/// `limit`, `page`, `sort`, `count` and `where` per join target, or to
/// switch that target off entirely.
class _JoinClause
{
    /// The `Join Field` name this clause targets.
    final String on;
    int? limit;
    int? page;
    String? sort;
    bool? count;

    /// The filter conditions for this join field's documents.
    final WhereBuilder where = WhereBuilder();

    /// Whether this join field is switched off for the query.
    bool disabled = false;

    _JoinClause({required this.on});

    /// Collects the options configured for this join field.
    ///
    /// Returns the options object that sits under the join field's name.
    Map<String, Object?> _join()
    {
        final join = <String, Object?>{};

        if (limit != null)
        {
            join['limit'] = limit;
        }

        if (page != null)
        {
            join['page'] = page;
        }

        if (sort != null)
        {
            join['sort'] = sort;
        }

        if (count != null)
        {
            join['count'] = count;
        }

        final where = this.where.build();

        if (where != null)
        {
            join['where'] = where;
        }

        return join;
    }

    /// Serializes the clause into a Payload-compatible join structure.
    ///
    /// Returns a nested object keyed by the join field name.
    Map<String, Object?> build()
    {
        Object join = false;

        if (!disabled)
        {
            join = _join();
        }

        final result = <String, Object?>
        {
            on: join
        };

        return result;
    }
}
