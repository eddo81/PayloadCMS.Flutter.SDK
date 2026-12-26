/// The HTTP methods a request can use.
enum HttpMethod
{
    /// The `GET` method.
    get(value: 'GET'),
    /// The `POST` method.
    post(value: 'POST'),
    /// The `PUT` method.
    put(value: 'PUT'),
    /// The `PATCH` method.
    patch(value: 'PATCH'),
    /// The `DELETE` method.
    delete(value: 'DELETE');

    /// The method's name as it is sent.
    final String value;

    const HttpMethod({required this.value});
}
