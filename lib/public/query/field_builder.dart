import 'package:meta/meta.dart';

import 'where_builder.dart';

/// Adds one condition for a field, chosen by its comparison method.
///
/// Created by [WhereBuilder.field]. Each method adds its condition and returns
/// the [WhereBuilder], so further conditions can follow. To add several conditions
/// to one field, call [WhereBuilder.field] again with the same field name.
class FieldBuilder
{
    final WhereBuilder _where;
    final String _field;

    @internal
    FieldBuilder({required WhereBuilder where, required String field}) :
        _where = where,
        _field = field;

    /// Matches when the field value equals the given value.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isEqualTo({required Object? value})
    {
        return _where.set(field: _field, op: 'equals', value: value);
    }

    /// Matches when the field value does not equal the given value.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isNotEqualTo({required Object? value})
    {
        return _where.set(field: _field, op: 'not_equals', value: value);
    }

    /// Matches when the field value is greater than the given value.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isGreaterThan({required Object? value})
    {
        return _where.set(field: _field, op: 'greater_than', value: value);
    }

    /// Matches when the field value is greater than or equal to the given value.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isGreaterThanOrEqualTo({required Object? value})
    {
        return _where.set(field: _field, op: 'greater_than_equal', value: value);
    }

    /// Matches when the field value is less than the given value.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isLessThan({required Object? value})
    {
        return _where.set(field: _field, op: 'less_than', value: value);
    }

    /// Matches when the field value is less than or equal to the given value.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isLessThanOrEqualTo({required Object? value})
    {
        return _where.set(field: _field, op: 'less_than_equal', value: value);
    }

    /// Matches when the field value is one of the given values.
    ///
    /// [values] are the values to compare against. Throws if a value can't be sent as JSON,
    /// such as `NaN` or an object that references itself. Later changes to the list are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isIn({required List<Object?> values})
    {
        return _where.set(field: _field, op: 'in', value: values);
    }

    /// Matches when the field value is none of the given values.
    ///
    /// [values] are the values to compare against. Throws if a value can't be sent as JSON,
    /// such as `NaN` or an object that references itself. Later changes to the list are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isNotIn({required List<Object?> values})
    {
        return _where.set(field: _field, op: 'not_in', value: values);
    }

    /// Matches when the field, an array, contains every one of the given values.
    ///
    /// [values] are the values to compare against. Throws if a value can't be sent as JSON,
    /// such as `NaN` or an object that references itself. Later changes to the list are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder containsAll({required List<Object?> values})
    {
        return _where.set(field: _field, op: 'all', value: values);
    }

    /// Matches when the field value contains the given string.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder contains({required Object? value})
    {
        return _where.set(field: _field, op: 'contains', value: value);
    }

    /// Matches when the field value contains every word of the given string, in any order, case-insensitive.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isLike({required Object? value})
    {
        return _where.set(field: _field, op: 'like', value: value);
    }

    /// Matches when the field value does not match the given pattern.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isNotLike({required Object? value})
    {
        return _where.set(field: _field, op: 'not_like', value: value);
    }

    /// Matches when the field has a value (`true`) or has none (`false`).
    ///
    /// [value] is whether the field must have a value. Defaults to `true`.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder exists({bool value = true})
    {
        return _where.set(field: _field, op: 'exists', value: value);
    }

    /// Geo: matches when the point lies within the given polygon.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isWithin({required Object? value})
    {
        return _where.set(field: _field, op: 'within', value: value);
    }

    /// Geo: matches when the geometry intersects the given geometry.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder intersects({required Object? value})
    {
        return _where.set(field: _field, op: 'intersects', value: value);
    }

    /// Geo: matches when the point is near the given coordinates.
    ///
    /// [value] is the value to compare against: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the [WhereBuilder] this condition was added to.
    WhereBuilder isNear({required Object? value})
    {
        return _where.set(field: _field, op: 'near', value: value);
    }
}
