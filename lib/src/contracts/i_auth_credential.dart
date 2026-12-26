/// Defines a credential that can apply authentication
/// to an outbound HTTP request's headers.
abstract interface class IAuthCredential
{
    /// Applies authentication to the given headers object.
    ///
    /// Implementations should add, update, or remove headers
    /// as required by their authentication method.
    ///
    /// [headers] is the mutable headers map to modify.
    void apply({required Map<String, String> headers});
}
