import 'select_builder.dart';

/// Builds the fields to return for related documents, collection by collection.
///
/// Used through `QueryBuilder.populate`.
class PopulateBuilder
{
    final Map<String, SelectBuilder> _masks = <String, SelectBuilder>{};

    /// Chooses which fields are returned for related documents from the given collection.
    ///
    /// Only affects related documents that are returned in full, so it needs
    /// `QueryBuilder.depth` set to 1 or more.
    ///
    /// Call it again for the same collection to add more fields. Use dot notation for nested
    /// fields, such as `'group.number'`.
    ///
    /// An empty collection name is ignored.
    ///
    /// [collection] is the collection the related documents belong to, such as `'users'`, and
    /// [fields] the fields to return for those documents.
    /// Returns the current [PopulateBuilder] instance.
    PopulateBuilder populate({required String collection, required List<String> fields})
    {
        if (collection.isEmpty)
        {
            return this;
        }

        if (!_masks.containsKey(collection))
        {
            _masks[collection] = SelectBuilder();
        }

        _masks[collection]!.select(fields: fields);

        return this;
    }

    /// Builds the final `populate` object from all configured collections.
    ///
    /// Returns the `populate` object, or `null` if no fields were configured.
    Map<String, Object?>? build()
    {
        final result = <String, Object?>{};

        for (final entry in _masks.entries)
        {
            final mask = entry.value.build();

            if (mask != null)
            {
                result[entry.key] = mask;
            }
        }

        if (result.isEmpty)
        {
            return null;
        }

        return result;
    }
}
