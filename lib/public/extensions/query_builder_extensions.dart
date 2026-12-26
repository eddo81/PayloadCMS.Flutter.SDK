import '../../src/extensions/json_extensions.dart';
import '../query/query_builder.dart';

/// Adds query parameters for features that must also be turned on in Payload: `draft`,
/// `trash` and `autosave`, plus a way to send any other query parameter by name.
///
/// Available after adding `import 'package:payload_cms_flutter_sdk/extensions.dart';`.
extension QueryBuilderExtensions on QueryBuilder
{
    /// Adds a custom query parameter, for parameters this library has no method for, such as those
    /// added by Payload plugins.
    ///
    /// Adding the same parameter again replaces its value. A parameter that another method
    /// also sets, such as `limit` or `where`, replaces that method's value.
    ///
    /// [key] is the parameter's name.
    /// [value] is the parameter's value: a string, number, boolean, date, list, map or an
    /// object with a `toJson` method.
    /// Throws if the value can't be sent as JSON, such as `NaN` or an object that references itself.
    /// Later changes to the value are ignored.
    ///
    /// Returns the current [QueryBuilder] instance.
    QueryBuilder addCustomParam({required String key, required Object? value})
    {
        customParams[key] = value.toNode();

        return this;
    }

    /// Works with draft versions instead of published ones.
    ///
    /// When reading, each document is returned as its newest version, published or not. It
    /// does not change which documents are returned; filter on `_status` for that.
    ///
    /// When writing, the change is saved as a draft and the published document is left as
    /// it is.
    ///
    /// Drafts must be turned on for the collection or global. Without that, a write is saved
    /// straight to the published document, with no error.
    ///
    /// [value] is `true` to work with drafts. Returns the current [QueryBuilder] instance.
    QueryBuilder draft({required bool value})
    {
        return addCustomParam(key: 'draft', value: value);
    }

    /// Includes documents that have been moved to the trash, alongside the others.
    ///
    /// Also needed to permanently delete a document that is already in the trash.
    ///
    /// Only has an effect on collections with trash turned on in Payload.
    ///
    /// [value] is `true` to include documents in the trash. Returns the current [QueryBuilder] instance.
    QueryBuilder trash({required bool value})
    {
        return addCustomParam(key: 'trash', value: value);
    }

    /// Saves a write as an autosave of the draft.
    ///
    /// Only has an effect on collections with autosave turned on in Payload.
    ///
    /// [value] is `true` to save the write as an autosave. Returns the current [QueryBuilder] instance.
    QueryBuilder autosave({required bool value})
    {
        return addCustomParam(key: 'autosave', value: value);
    }
}
