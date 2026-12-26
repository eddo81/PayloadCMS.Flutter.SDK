import 'package:meta/meta.dart';

import '../../src/extensions/json_extensions.dart';
import 'field_builder.dart';

/// Builds filter conditions for a query, including nested `and` and `or` groups.
class WhereBuilder
{
    final List<_WhereClause> _clauses = <_WhereClause>[];
    final List<WhereBuilder> _and = <WhereBuilder>[];
    final List<WhereBuilder> _or = <WhereBuilder>[];

    /// Finds or creates the [_WhereClause] for the given [field].
    _WhereClause _getOrCreateClause({required String field})
    {
        var clause = _clauses.where((clause) => clause.field == field).firstOrNull;

        if (clause == null)
        {
            clause = _WhereClause(field: field);
            _clauses.add(clause);
        }

        return clause;
    }

    /// Starts a condition for a field. The method called on the result chooses the comparison
    /// and adds the condition.
    ///
    /// Several conditions can be added to the same field by calling this again with the same
    /// name. If the same comparison is added more than once, the most recently added value is used.
    ///
    /// [field] is the field to filter. Returns a [FieldBuilder] for choosing the comparison.
    FieldBuilder field({required String field})
    {
        return FieldBuilder(where: this, field: field);
    }

    /// Sets the value of one comparison on a field.
    ///
    /// [field] is the field to filter, [op] the comparison's name on the wire, such as `equals`,
    /// and [value] the value to compare against.
    /// Returns the current [WhereBuilder] instance.
    @internal
    WhereBuilder set({required String field, required String op, required Object? value})
    {
        final clause = _getOrCreateClause(field: field);

        clause.set(op: op, value: value.toNode());

        return this;
    }

    /// Adds a group of conditions that must all match.
    ///
    /// Use this to combine conditions that need to be evaluated together. The group can
    /// contain additional `and` and `or` groups.
    ///
    /// [callback] receives a [WhereBuilder] instance used to define the conditions in the group.
    /// Returns the current [WhereBuilder] instance.
    WhereBuilder and({required void Function(WhereBuilder) callback})
    {
        final builder = WhereBuilder();

        callback(builder);

        _and.add(builder);

        return this;
    }

    /// Adds an alternative condition, where at least one alternative must match.
    ///
    /// Each call adds one alternative. Conditions inside the same callback must all match
    /// for that alternative to match.
    /// An alternative can contain additional `and` and `or` groups.
    ///
    /// [callback] receives a [WhereBuilder] instance used to define the conditions of the alternative.
    /// Returns the current [WhereBuilder] instance.
    WhereBuilder or({required void Function(WhereBuilder) callback})
    {
        final builder = WhereBuilder();

        callback(builder);

        _or.add(builder);

        return this;
    }

    /// Builds the final `where` object from all conditions and groups.
    ///
    /// Returns the where object, or `null` if no conditions or groups were configured.
    @internal
    Map<String, Object?>? build()
    {
        if (_clauses.isEmpty && _and.isEmpty && _or.isEmpty)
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

        if (_and.isNotEmpty)
        {
            final levels = <Object?>[];

            for (final level in _and)
            {
                levels.add(level.build() ?? <String, Object?>{});
            }

            result['and'] = levels;
        }

        if (_or.isNotEmpty)
        {
            final levels = <Object?>[];

            for (final level in _or)
            {
                levels.add(level.build() ?? <String, Object?>{});
            }

            result['or'] = levels;
        }

        return result;
    }
}

/// The operators applied to one field of a `where` level.
class _WhereClause
{
    /// The field the operators apply to.
    final String field;

    final Map<String, Object?> _operators = <String, Object?>{};

    _WhereClause({required this.field});

    /// Sets the value compared against for an operator.
    ///
    /// Setting an operator that is already set replaces its value.
    ///
    /// [op] is the comparison's name on the wire, such as `equals`, and [value] the value to
    /// compare against.
    void set({required String op, required Object? value})
    {
        _operators[op] = value;
    }

    /// Serializes the clause into a `field[operator]=value` structure.
    ///
    /// Returns the field with each of its operators.
    Map<String, Object?> build()
    {
        final inner = <String, Object?>{};

        for (final entry in _operators.entries)
        {
            // The stored value is copied, so a change to the result does not reach the builder.
            inner[entry.key] = entry.value.toNode();
        }

        final result = <String, Object?>
        {
            field: inner
        };

        return result;
    }
}
