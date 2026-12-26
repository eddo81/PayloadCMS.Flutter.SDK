/// SDK-wide settings for `PayloadSDK`.
final class PayloadSDKConfig
{
    /// Percent-encode `[`, `]` and `,` in query strings.
    ///
    /// Defaults to `true`; set to `false` to leave them literal.
    final bool strictEncoding;

    /// Creates a new [PayloadSDKConfig].
    ///
    /// [strictEncoding] percent-encodes `[`, `]` and `,` in query strings.
    PayloadSDKConfig({this.strictEncoding = true});
}
