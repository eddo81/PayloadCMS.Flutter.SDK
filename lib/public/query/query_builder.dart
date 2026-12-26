import 'package:meta/meta.dart';

import '../../src/extensions/json_extensions.dart';
import '../../src/query/populate_builder.dart';
import '../../src/query/select_builder.dart';
import 'join_builder.dart';
import 'where_builder.dart';

/// Fluent builder for Payload CMS REST API query parameters.
///
/// Use it to filter, sort, paginate, and control which fields and related documents are returned.
class QueryBuilder
{
    int? _limit;
    int? _page;
    bool? _pagination;
    String? _sort;
    int? _depth;
    String? _locale;
    String? _fallbackLocale;
    final PopulateBuilder _populateBuilder = PopulateBuilder();
    final WhereBuilder _whereBuilder = WhereBuilder();
    final SelectBuilder _selectBuilder = SelectBuilder();
    final JoinBuilder _joinBuilder = JoinBuilder();
    @internal
    final Map<String, Object?> customParams = <String, Object?>{};

    /// Limits the number of documents returned.
    ///
    /// [value] is the maximum document count. Returns the current [QueryBuilder] instance.
    QueryBuilder limit({required int value})
    {
        _limit = value;

        return this;
    }

    /// Sets which page of results to return. The first page is 1.
    ///
    /// [value] is the page number. Returns the current [QueryBuilder] instance.
    QueryBuilder page({required int value})
    {
        _page = value;

        return this;
    }

    /// Turns paging on or off. With paging off, every matching document is returned in one response.
    ///
    /// Combine with [limit] to still cap how many documents are returned.
    ///
    /// [value] is `false` to return every match at once; `true` to return pages.
    /// Returns the current [QueryBuilder] instance.
    QueryBuilder pagination({required bool value})
    {
        _pagination = value;

        return this;
    }

    /// Sorts results by the given field, in ascending order.
    ///
    /// Call it again to add further sort fields; earlier calls take priority.
    ///
    /// An empty field name is ignored.
    ///
    /// [field] is the field to sort by. Returns the current [QueryBuilder] instance.
    QueryBuilder sort({required String field})
    {
        if (field.isEmpty)
        {
            return this;
        }

        if (_sort == null)
        {
            _sort = field;
        }
        else
        {
            _sort = '$_sort,$field';
        }

        return this;
    }

    /// Sorts results by the given field, in descending order.
    ///
    /// Combines with [sort]: calls add sort fields in order, earlier calls taking
    /// priority.
    ///
    /// An empty field name is ignored.
    ///
    /// [field] is the field to sort by. Returns the current [QueryBuilder] instance.
    QueryBuilder sortByDescending({required String field})
    {
        if (field.isNotEmpty && !field.startsWith('-'))
        {
            field = '-$field';
        }

        return sort(field: field);
    }

    /// Controls whether related documents are returned in full or as IDs only.
    ///
    /// A value of 0 returns related documents as IDs only; 1 includes the directly related
    /// documents; 2 also includes their related documents, and so on.
    ///
    /// [value] is how many levels deep to return related documents in full.
    /// Returns the current [QueryBuilder] instance.
    QueryBuilder depth({required int value})
    {
        _depth = value;

        return this;
    }

    /// Sets the language that translated fields are returned in.
    ///
    /// An empty value is ignored.
    ///
    /// [value] is a locale code, such as `en` or `sv`. Returns the current [QueryBuilder] instance.
    QueryBuilder locale({required String value})
    {
        if (value.isEmpty)
        {
            return this;
        }

        _locale = value;

        return this;
    }

    /// Sets the language to fall back to when a translated field has no value in the requested
    /// language.
    ///
    /// An empty value is ignored.
    ///
    /// [value] is a locale code, such as `en`. Returns the current [QueryBuilder] instance.
    QueryBuilder fallbackLocale({required String value})
    {
        if (value.isEmpty)
        {
            return this;
        }

        _fallbackLocale = value;

        return this;
    }

    /// Returns only the given fields of each document.
    ///
    /// Call it again to add more fields. Use dot notation for nested fields, such as
    /// `'group.number'`.
    ///
    /// Empty field names, and names with an empty part such as `'group..number'`, are ignored.
    ///
    /// [fields] are the fields to include. Returns the current [QueryBuilder] instance.
    QueryBuilder select({required List<String> fields})
    {
        _selectBuilder.select(fields: fields);

        return this;
    }

    /// Leaves the given fields out of each document.
    ///
    /// Call it again to leave out more fields. Use dot notation for nested fields, such as
    /// `'group.number'`.
    ///
    /// Empty field names, and names with an empty part such as `'group..number'`, are ignored.
    ///
    /// [fields] are the fields to leave out. Returns the current [QueryBuilder] instance.
    QueryBuilder exclude({required List<String> fields})
    {
        _selectBuilder.exclude(fields: fields);

        return this;
    }

    /// Chooses which fields are returned for related documents from the given collection.
    ///
    /// Only affects related documents that are returned in full, so it needs
    /// [depth] set to 1 or more.
    ///
    /// Call it again for the same collection to add more fields. Use dot notation for nested
    /// fields, such as `'group.number'`.
    ///
    /// An empty collection name is ignored.
    ///
    /// [collection] is the collection the related documents belong to, such as `'users'`, and
    /// [fields] the fields to return for those documents.
    /// Returns the current [QueryBuilder] instance.
    QueryBuilder populate({required String collection, required List<String> fields})
    {
        _populateBuilder.populate(collection: collection, fields: fields);

        return this;
    }

    /// Adds filter conditions to the query.
    ///
    /// Repeated calls add to the same set of conditions.
    ///
    /// [callback] receives a [WhereBuilder] instance used to define the conditions.
    /// Returns the current [QueryBuilder] instance.
    QueryBuilder where({required void Function(WhereBuilder) callback})
    {
        callback(_whereBuilder);

        return this;
    }

    /// Configures the documents returned in join fields: lists of documents that point back to this
    /// one, such as a post's comments.
    ///
    /// Each join field can be limited, paged, sorted, filtered or turned off on its own.
    ///
    /// [callback] receives a [JoinBuilder] instance used to configure the join fields.
    /// Returns the current [QueryBuilder] instance.
    QueryBuilder join({required void Function(JoinBuilder) callback})
    {
        callback(_joinBuilder);

        return this;
    }

    /// Builds the final query parameters object from all configured fields.
    ///
    /// Returns the query parameters, keyed by parameter name.
    @internal
    Map<String, Object?> build()
    {
        final where = _whereBuilder.build();
        final select = _selectBuilder.build();
        final populate = _populateBuilder.build();
        final joins = _joinBuilder.build();
        final result = <String, Object?>{};

        if (_limit != null)
        {
            result['limit'] = _limit;
        }

        if (_page != null)
        {
            result['page'] = _page;
        }

        if (_pagination != null)
        {
            result['pagination'] = _pagination;
        }

        if (_sort != null)
        {
            result['sort'] = _sort;
        }

        if (_depth != null)
        {
            result['depth'] = _depth;
        }

        if (_locale != null)
        {
            result['locale'] = _locale;
        }

        if (_fallbackLocale != null)
        {
            result['fallback-locale'] = _fallbackLocale;
        }

        if (select != null)
        {
            result['select'] = select;
        }

        if (populate != null)
        {
            result['populate'] = populate;
        }

        if (where != null)
        {
            result['where'] = where;
        }

        if (joins != null)
        {
            result['joins'] = joins;
        }

        for (final customParam in customParams.entries)
        {
            // The stored value is copied, so a change to the result does not reach the builder.
            result[customParam.key] = customParam.value.toNode();
        }

        return result;
    }
}
