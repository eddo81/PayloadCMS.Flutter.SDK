# Payload CMS Flutter SDK

> **Beta:** This SDK is published for testing, and its API may change between versions. Please report problems and feedback in [GitHub issues](https://github.com/eddo81/PayloadCMS.Flutter.SDK/issues). This library is not affiliated with the official Payload CMS project.

A lightweight, type-safe Flutter SDK for interacting with the [Payload CMS](https://payloadcms.com/) REST API. This library handles HTTP communication, authentication, query construction, and response parsing. Requires Flutter 3.24 or later.

## Features

- Typed methods for collections, globals, auth, and versions
- Fluent query builder with where clauses, joins, sorting, and pagination
- File upload support via multipart form data
- API key and JWT authentication

## Installation

```bash
flutter pub add payload_cms_flutter_sdk
```

The SDK is built on [`package:http`](https://pub.dev/packages/http). Add that package too if you use its types yourself, for example to pass your own client or to catch its exceptions.

## Usage

```dart
import 'package:payload_cms_flutter_sdk/payload_cms_flutter_sdk.dart';

final sdk = PayloadSDK(baseUrl: 'http://localhost:3000');
```

The examples below assume this import and an `sdk` instance. Every parameter is named.

### Constructor

```dart
PayloadSDK({
    required String baseUrl,
    PayloadSDKConfig? config,
    http.Client? httpClient,
})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `baseUrl` | `String` | Payload CMS instance URL. Trailing slashes are stripped automatically. |
| `config` | `PayloadSDKConfig?` | Optional settings that apply to every request an SDK instance makes, omit it to use the defaults. |
| `httpClient` | `http.Client?` | Optional HTTP client to send requests through. Caller owns the lifetime. Omit it to use a shared client that reuses connections, stores no cookies and has no time limit. |

An instance keeps its own headers and credential, so one instance can serve a whole app. Use separate instances for users that are signed in at the same time, or pass [per-request headers](#per-request-headers).

#### Example
```dart
import 'dart:io';
import 'package:http/io_client.dart';

// With SDK configuration: leave `[`, `]` and `,` unencoded in query strings
final sdk = PayloadSDK(
    baseUrl: 'https://cms.example.com',
    config: PayloadSDKConfig(strictEncoding: false),
);

// With your own HTTP client (e.g. for a proxy or client certificate)
final httpClient = HttpClient();
httpClient.findProxy = (url) => 'PROXY proxy:8080';

final proxied = PayloadSDK(
    baseUrl: 'https://cms.example.com',
    httpClient: IOClient(httpClient),
);
```

> **Note:** If you pass your own client, create it once, reuse it, and close it when you no longer need it.

> **Note:** In a web app served from the same origin as Payload, the browser keeps Payload's login cookie and sends it with later requests, even after `clearAuth()`. Call `logout()` to end the session.

## Collections

The SDK provides methods for reading, creating, updating, and deleting documents in a collection, including bulk operations.

### Find documents

Retrieves a paginated list of documents.

```dart
Future<PaginatedDocsDTO> find({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Collection slug. |
| `query` | `QueryBuilder?` | Optional query parameters (where, sort, limit, etc.). |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final PaginatedDocsDTO result = await sdk.find(slug: 'posts');

// result.docs        — List<DocumentDTO>
// result.totalDocs   — 42
// result.totalPages  — 5
// result.page        — 1
// result.limit       — 10
// result.hasNextPage — true
// result.hasPrevPage — false
```

### Find by ID

Retrieves a single document by ID.

```dart
Future<DocumentDTO> findById({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Collection slug. |
| `id` | `String` | Document ID. |
| `query` | `QueryBuilder?` | Optional query parameters. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final DocumentDTO document = await sdk.findById(slug: 'posts', id: '123');

// document.id        — '123'
// document.json      — Map<String, Object?> with the full document
// document.createdAt — DateTime?
// document.updatedAt — DateTime?
```

### Count

Returns the total count of documents matching an optional query, as a [`TotalDocsDTO`](#totaldocsdto).

```dart
Future<TotalDocsDTO> count({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Collection slug. |
| `query` | `QueryBuilder?` | Optional query parameters to filter the count. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final TotalDocsDTO result = await sdk.count(slug: 'posts');

// result.totalDocs — 42
```

### Create

Creates a new document. Supports file uploads on upload-enabled collections.

```dart
Future<DocumentDTO> create({required String slug, required Map<String, Object?> data, QueryBuilder? query, FileUpload? file, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Collection slug. |
| `data` | `Map<String, Object?>` | Document data. |
| `query` | `QueryBuilder?` | Optional write-time query parameters — e.g. `locale()`, `depth()`, `limit()` etc. |
| `file` | `FileUpload?` | Optional file to upload (for upload-enabled collections). |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final data = <String, Object?>{
    'title': 'Hello World',
    'summary': 'My first post.',
};

final DocumentDTO document = await sdk.create(slug: 'posts', data: data);

// document.id   — 'abc123'
// document.json — Map containing id, title, summary, etc.
```

#### File Uploads

Represents a file being uploaded to an upload-enabled collection. It is accepted by `create()`, `updateById()`, and the bulk `update()` through their `file` parameter, and by `request()` through `RequestConfig.file`.

Supplying a file changes how the request is sent: instead of a JSON body, the SDK sends multipart form data, with the file bytes in a `file` part and the document data in a `_payload` part. Setting `mimeType` applies that content type to the file part. If omitted, `application/octet-stream` is sent. A `mimeType` that is not a valid type, such as `png`, is sent as `text/plain`, and Payload works out the type itself.

```dart
FileUpload({required Uint8List content, required String fileName, String? mimeType})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `content` | `Uint8List` | The file content. |
| `fileName` | `String` | The filename (including extension). |
| `mimeType` | `String?` | Optional MIME type (e.g. `image/png`). Defaults to `application/octet-stream`. |

#### Example
```dart
import 'dart:io';

final file = FileUpload(
    content: await File('photo.png').readAsBytes(),
    fileName: 'photo.png',
    mimeType: 'image/png',
);

final data = <String, Object?>{
    'alt': 'My image',
};

final DocumentDTO document = await sdk.create(slug: 'media', data: data, file: file);
```

### Update by ID

Updates a single document by ID. Supports file replacement.

```dart
Future<DocumentDTO> updateById({required String slug, required String id, required Map<String, Object?> data, QueryBuilder? query, FileUpload? file, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Collection slug. |
| `id` | `String` | Document ID. |
| `data` | `Map<String, Object?>` | Fields to update. |
| `query` | `QueryBuilder?` | Optional write-time query parameters — e.g. `draft(value: true)` to save the edit as a draft version. See [Draft, Trash & Autosave](#draft-trash--autosave). |
| `file` | `FileUpload?` | Optional replacement file. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final data = <String, Object?>{
    'title': 'Updated Title',
};

final DocumentDTO document = await sdk.updateById(slug: 'posts', id: '123', data: data);
```

### Update

Bulk-updates all documents matching a query. Supports file uploads. If any documents cannot be updated the operation does not throw: `docs` carries those that were written, `errors` the rest. When none were written, `docs` is empty, so check `errors` rather than relying on an exception.

```dart
Future<BulkOperationDTO> update({required String slug, required Map<String, Object?> data, required QueryBuilder query, FileUpload? file, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Collection slug. |
| `data` | `Map<String, Object?>` | Fields to update on all matching documents. |
| `query` | `QueryBuilder` | Query to select documents to update. |
| `file` | `FileUpload?` | Optional file to upload. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final query = QueryBuilder()
    .where(callback: (where) => where.field(field: 'id').isEqualTo(value: '123'));

final data = <String, Object?>{
    'title': 'New title',
};

final BulkOperationDTO result = await sdk.update(slug: 'posts', data: data, query: query);

if (result.errors.isNotEmpty)
{
    // Some documents were not updated — result.docs holds the ones that were.
}
```

### Delete by ID

Deletes a single document by ID.

```dart
Future<DocumentDTO> deleteById({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Collection slug. |
| `id` | `String` | Document ID. |
| `query` | `QueryBuilder?` | Optional write-time query parameters — e.g. `trash(value: true)` to permanently delete an already soft-deleted document. See [Draft, Trash & Autosave](#draft-trash--autosave). |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final DocumentDTO document = await sdk.deleteById(slug: 'posts', id: '123');
```

### Delete

Bulk-deletes all documents matching a query. As with `update()`, documents that could not be deleted are reported in `errors` rather than thrown, even when none were deleted.

```dart
Future<BulkOperationDTO> delete({required String slug, required QueryBuilder query, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Collection slug. |
| `query` | `QueryBuilder` | Query to select documents to delete. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final query = QueryBuilder()
    .where(callback: (where) => where.field(field: '_status').isEqualTo(value: 'draft'));

final BulkOperationDTO result = await sdk.delete(slug: 'posts', query: query);
```

## Draft, Trash & Autosave

`draft()`, `trash()`, and `autosave()` correspond to optional Payload CMS features. Because these features are configured per collection, the SDK cannot determine whether they are enabled on the collection you're working with.

The three methods are extension methods, with an import of their own:

```dart
import 'package:payload_cms_flutter_sdk/extensions.dart';
```

| Method | Parameters | Description |
|--------|-----------|-------------|
| `draft()` | `bool value` | Selects the draft version on reads and saves changes as a draft on writes. |
| `trash()` | `bool value` | Includes soft-deleted documents in the operation. |
| `autosave()` | `bool value` | Marks a write as an autosave. |

> **Note:** These methods depend on the corresponding feature being enabled in Payload CMS. The SDK does not validate the collection configuration, so using a method where the feature is not enabled may have no effect. In particular, `draft(value: true)` on a collection without drafts enabled does not cause an error and may result in a normal write.

### Draft

`draft()` controls which version of a document is used. It is not a **visibility filter**.

`draft(value: false)` (or omitting `draft()`) uses the latest published version, while `draft(value: true)` uses the most recent version, including unpublished changes.

On writes, `draft(value: true)` saves the change as a draft without changing the published version. The same option can be used with both reads and writes.

#### Example
```dart
// Save an edit as a draft — the published document is unchanged
final query = QueryBuilder().draft(value: true);

final data = <String, Object?>{
    'title': 'Work-in-progress title',
};

await sdk.updateById(slug: 'posts', id: '123', data: data, query: query);
```

```dart
// Read the published version
final DocumentDTO published = await sdk.findById(slug: 'posts', id: '123');
```

```dart
// Read the latest version, including the draft
final query = QueryBuilder().draft(value: true);

final DocumentDTO draft = await sdk.findById(slug: 'posts', id: '123', query: query);
```

```dart
// Publish the draft
final data = <String, Object?>{
    '_status': 'published',
};

await sdk.updateById(slug: 'posts', id: '123', data: data);
```

If you need to filter documents by their publication status, use a `where` condition on `_status` rather than `draft()`.

### Trash

`trash(value: true)` includes soft-deleted documents in an operation. It does **not** perform the soft-delete itself. To soft-delete a document, update its `deletedAt` field.

#### Example
```dart
final data = <String, Object?>{
    'deletedAt': DateTime.now(),
};

await sdk.updateById(slug: 'posts', id: '123', data: data);
```

Once a document has been soft-deleted, `trash(value: true)` is required when retrieving or deleting it.

#### Example
```dart
final query = QueryBuilder().trash(value: true);

await sdk.deleteById(slug: 'posts', id: '123', query: query);
```

When performing bulk operations (`update()`, `delete()`), take care when combining `trash(value: true)` with broad `where` conditions: both trashed and non-trashed documents may be included.

### Autosave

`autosave(value: true)` marks a write as an autosave. It is only meaningful when Payload's autosave functionality is enabled for the collection.

#### Example
```dart
final query = QueryBuilder().autosave(value: true);

final data = <String, Object?>{
    'title': 'Work-in-progress title',
};

await sdk.updateById(slug: 'posts', id: '123', data: data, query: query);
```

## Globals

### Find global

Retrieves a global document.

```dart
Future<DocumentDTO> findGlobal({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

#### Example
```dart
final DocumentDTO document = await sdk.findGlobal(slug: 'site-settings');

final query = QueryBuilder().depth(value: 1).locale(value: 'sv');

final DocumentDTO localized = await sdk.findGlobal(slug: 'site-settings', query: query);
```

### Update global

Updates a global document.

```dart
Future<DocumentDTO> updateGlobal({required String slug, required Map<String, Object?> data, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

#### Example
```dart
final data = <String, Object?>{
    'siteName': 'My Site',
};

final DocumentDTO document = await sdk.updateGlobal(slug: 'site-settings', data: data);
```

## Authentication

Payload CMS supports several authentication mechanisms, and this library provides the corresponding tools for configuring authentication on outgoing requests. Authentication is set with `setApiKeyAuth()` or `setJwtAuth()`, and removed with `clearAuth()`.

For authentication mechanisms not directly covered by the SDK, use `setHeaders()` to supply the required headers. To authenticate a single request differently, pass an `Authorization` header to that request (see [Per-request headers](#per-request-headers)).

### API key

Sets an API key credential for all subsequent requests.

```dart
void setApiKeyAuth({required ApiKeyAuth auth})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `auth` | `ApiKeyAuth` | API key credential, sets the `Authorization` header to `{collectionSlug} API-Key {apiKey}`. |

#### Example
```dart
final sdk = PayloadSDK(baseUrl: 'http://localhost:3000');

// Create an instance of ApiKeyAuth with your API key
final auth = ApiKeyAuth(collectionSlug: 'users', apiKey: 'your-api-key-here');

// Set the API key on the client
sdk.setApiKeyAuth(auth: auth);
```

### JWT

Sets a JWT bearer token credential for all subsequent requests.

```dart
void setJwtAuth({required JwtAuth auth})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `auth` | `JwtAuth` | JWT bearer token credential, sets the `Authorization` header to `Bearer {token}`. |

#### Example
```dart
final sdk = PayloadSDK(baseUrl: 'http://localhost:3000');

final data = <String, Object?>{
    'email': 'user@example.com',
    'password': 'secret',
};

// Login to get a token
final LoginResultDTO loginResult = await sdk.login(slug: 'users', data: data);

// Create an instance of JwtAuth with the token
final auth = JwtAuth(token: loginResult.token);

// Set the token on the client
sdk.setJwtAuth(auth: auth);
```

### Clearing authentication

Clears the current authentication credential. Subsequent requests are sent without authorization headers.

```dart
void clearAuth()
```

### Custom headers

Replaces the custom headers included with every request.

```dart
void setHeaders({required Map<String, String> headers})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `headers` | `Map<String, String>` | Headers to include with every subsequent request. |

An `Authorization` header set here is overridden while a credential is set with `setJwtAuth()` or `setApiKeyAuth()`. Header names are matched case-insensitively. Spaces, tabs and line breaks at either end of a value are removed.

### Per-request headers

Every request method takes an optional `headers` argument (for `request()`, `RequestConfig.headers`). These headers are sent with that request only: the SDK's custom headers and credential are not changed.

On a header name they share, later sources replace earlier ones, matched case-insensitively:

1. `Accept: application/json` (all methods except `request()`)
2. Custom headers set with `setHeaders()`
3. The credential set with `setJwtAuth()` or `setApiKeyAuth()`
4. The request's own `headers`

`Content-Type` is always set by the request body and cannot be overridden.

#### Example
```dart
sdk.setHeaders(headers: <String, String>{'X-Tenant': 'acme'});

// One request for another tenant, as another user; the next request is back to the defaults.
final PaginatedDocsDTO result = await sdk.find(
    slug: 'posts',
    headers: <String, String>{
        'X-Tenant': 'globex',
        'Authorization': 'Bearer $otherUserToken',
    },
);
```

Because nothing is stored, one `PayloadSDK` instance shared by concurrent work can send different headers or credentials per request.

### Login

Authenticates a user and returns a JWT token.

```dart
Future<LoginResultDTO> login({required String slug, required Map<String, Object?> data, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Auth-enabled collection slug. |
| `data` | `Map<String, Object?>` | Credentials (e.g. `{ email, password }`). |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final data = <String, Object?>{
    'email': 'user@example.com',
    'password': 'secret',
};

final LoginResultDTO result = await sdk.login(slug: 'users', data: data);

// result.token   — 'eyJhbGciOi...'
// result.exp     — 1700000000
// result.user    — DocumentDTO
// result.message — 'Authentication Passed'
```

### Me

Retrieves the currently authenticated user.

```dart
Future<MeResultDTO> me({required String slug, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Auth-enabled collection slug. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final MeResultDTO me = await sdk.me(slug: 'users');

// me.user       — DocumentDTO, or null when the request is not authenticated
// me.token      — 'eyJhbGciOi...'
// me.exp        — 1700000000
// me.collection — 'users'
// me.strategy   — 'local-jwt'
// me.message    — 'Account'
```

### Refresh token

Refreshes the current JWT token.

```dart
Future<RefreshResultDTO> refreshToken({required String slug, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Auth-enabled collection slug. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final RefreshResultDTO result = await sdk.refreshToken(slug: 'users');

// result.refreshedToken — 'eyJhbGciOi...'
// result.exp            — 1700003600
// result.user           — DocumentDTO
// result.setCookie      — true
// result.strategy       — 'local-jwt'
```

### Forgot password

Initiates the forgot-password flow.

```dart
Future<MessageDTO> forgotPassword({required String slug, required Map<String, Object?> data, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Auth-enabled collection slug. |
| `data` | `Map<String, Object?>` | Credentials (e.g. `{ email }`). |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final data = <String, Object?>{
    'email': 'user@example.com',
};

final MessageDTO result = await sdk.forgotPassword(slug: 'users', data: data);

// result.message — 'Success'
```

### Reset password

Completes a password reset using a reset token.

```dart
Future<ResetPasswordResultDTO> resetPassword({required String slug, required Map<String, Object?> data, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Auth-enabled collection slug. |
| `data` | `Map<String, Object?>` | Reset data (e.g. `{ token, password }`). |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final data = <String, Object?>{
    'token': 'reset-token',
    'password': 'newPassword123',
};

final ResetPasswordResultDTO result = await sdk.resetPassword(slug: 'users', data: data);

// result.user  — DocumentDTO
// result.token — 'eyJhbGciOi...'
```

### Verify email

Verifies a user's email address.

```dart
Future<MessageDTO> verifyEmail({required String slug, required String token, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Auth-enabled collection slug. |
| `token` | `String` | Email verification token. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final MessageDTO result = await sdk.verifyEmail(slug: 'users', token: 'verification-token');

// result.message — 'Account verified successfully.'
```

### Logout

Logs out the currently authenticated user.

```dart
Future<MessageDTO> logout({required String slug, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Auth-enabled collection slug. |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final MessageDTO result = await sdk.logout(slug: 'users');

// result.message — 'Logout successful.'
```

### Unlock

Unlocks a user account that has been locked due to failed login attempts.

```dart
Future<MessageDTO> unlock({required String slug, required Map<String, Object?> data, Map<String, String>? headers, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `slug` | `String` | Auth-enabled collection slug. |
| `data` | `Map<String, Object?>` | Credentials (e.g. `{ email }`). |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
final data = <String, Object?>{
    'email': 'user@example.com',
};

final MessageDTO result = await sdk.unlock(slug: 'users', data: data);

// result.message — 'Success'
```

## Versions

### Find versions

Retrieves a paginated list of versions for a collection.

```dart
Future<PaginatedDocsDTO> findVersions({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

#### Example
```dart
final PaginatedDocsDTO result = await sdk.findVersions(slug: 'posts');
```

### Find version by ID

Retrieves a single version by ID.

```dart
Future<DocumentDTO> findVersionById({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

#### Example
```dart
import 'package:payload_cms_flutter_sdk/extensions.dart';

final DocumentDTO document = await sdk.findVersionById(slug: 'posts', id: 'version-id');

final query = QueryBuilder().trash(value: true);

final DocumentDTO trashed = await sdk.findVersionById(slug: 'posts', id: 'version-id', query: query);
```

### Restore version

Restores a collection document to a specific version.

```dart
Future<DocumentDTO> restoreVersion({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

#### Example
```dart
final DocumentDTO document = await sdk.restoreVersion(slug: 'posts', id: 'version-id');
```

### Find global versions

Retrieves a paginated list of versions for a global.

```dart
Future<PaginatedDocsDTO> findGlobalVersions({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

#### Example
```dart
final PaginatedDocsDTO result = await sdk.findGlobalVersions(slug: 'site-settings');
```

### Find global version by ID

Retrieves a single global version by ID.

```dart
Future<DocumentDTO> findGlobalVersionById({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

#### Example
```dart
final DocumentDTO document = await sdk.findGlobalVersionById(slug: 'site-settings', id: 'version-id');
```

### Restore global version

Restores a global document to a specific version.

```dart
Future<DocumentDTO> restoreGlobalVersion({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger})
```

#### Example
```dart
final DocumentDTO document = await sdk.restoreGlobalVersion(slug: 'site-settings', id: 'version-id');
```

## Custom Endpoints

The SDK provides dedicated methods for the standard Payload CMS REST API, but custom endpoints can be added. `request()` provides an escape hatch for calling those endpoints without requiring a dedicated SDK method.

The request is configured through `RequestConfig`, which lets you specify the HTTP method, path, optional request body, query parameters and file. A non-2xx response throws `PayloadSDKError`, like every other method. A successful response is returned as a `package:http` `Response`, with its body not parsed.

### Request
Sends a request to a custom endpoint and returns the response.

```dart
Future<http.Response> request({required RequestConfig config, Future<void>? abortTrigger})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `config` | `RequestConfig` | Groups all request options. |
| `abortTrigger` | `Future<void>?` | Optional future that cancels the request when it completes. See [Cancelling a request](#cancelling-a-request). |

#### Example
```dart
import 'dart:convert';

final requestConfig = RequestConfig(
    method: HttpMethod.post,
    path: '/api/custom-endpoint',
    body: <String, Object?>{'key': 'value'},
);

final response = await sdk.request(config: requestConfig);

final body = utf8.decode(response.bodyBytes);
```

The response body is yours to read, as text, bytes or JSON. `response.body` reads text that is not JSON as Latin-1 when the server names no character set, so decode `response.bodyBytes` as above when in doubt.

#### Example: file upload
```dart
import 'dart:io';

final file = FileUpload(
    content: await File('photo.png').readAsBytes(),
    fileName: 'photo.png',
    mimeType: 'image/png',
);

final requestConfig = RequestConfig(
    method: HttpMethod.post,
    path: '/api/custom-upload',
    body: <String, Object?>{'alt': 'A photo'},
    file: file,
);

final response = await sdk.request(config: requestConfig);
```

### RequestConfig
Describes the request to be sent by `request()`.

```dart
RequestConfig({
    required HttpMethod method,
    required String path,
    Map<String, Object?>? body,
    QueryBuilder? query,
    FileUpload? file,
    Map<String, String>? headers,
})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `method` | `HttpMethod` | HTTP method (e.g. `HttpMethod.get`, `HttpMethod.post`). |
| `path` | `String` | URL path appended to base URL (e.g. `/api/custom-endpoint`). |
| `body` | `Map<String, Object?>?` | Optional JSON request body. |
| `query` | `QueryBuilder?` | Optional query parameters. |
| `file` | `FileUpload?` | Optional file. When set, the request is sent as multipart, with `body` as its data. See [File Uploads](#file-uploads). |
| `headers` | `Map<String, String>?` | Optional headers for this request only. See [Per-request headers](#per-request-headers). |


## Querying

The SDK handles querying through the `QueryBuilder` class. The `QueryBuilder` provides a fluent API for constructing the query parameters used by Payload's REST API. Use it to control pagination and sorting, select or exclude fields, populate relationships, filter documents with where conditions, and configure joins.

A query can combine these options freely, and the same `QueryBuilder` is used across the SDK's read and write operations that accept query parameters. The builder takes care of translating the Dart API into Payload's query-string format.

All methods of the `QueryBuilder` return the builder itself, allowing them to be chained together.

```dart
final query = QueryBuilder()
    .where(callback: (where) => where.field(field: '_status').isEqualTo(value: 'published'))
    .sort(field: 'createdAt')
    .limit(value: 10)
    .page(value: 2);

final PaginatedDocsDTO result = await sdk.find(slug: 'posts', query: query);

// Serializes to: ?limit=10&page=2&sort=createdAt&where%5B_status%5D%5Bequals%5D=published
```

### Limit

Limits the number of documents returned per page.

Use `limit()` to control the size of each page of results, or together with `sort()` when you only need a limited set of ordered documents.

```dart
QueryBuilder limit({required int value})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `value` | `int` | Maximum documents per page. |

#### Example
```dart
// The 5 most recent posts
final query = QueryBuilder()
    .sortByDescending(field: 'createdAt')
    .limit(value: 5);

// Serializes to: ?limit=5&sort=-createdAt
```

### Page

Selects which page of results to return, based on the current `limit()`. Pages are 1-based, so `page(value: 1)` is the first page.

```dart
QueryBuilder page({required int value})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `value` | `int` | Page number (1-based). |

#### Example
```dart
// Documents 21–30
final query = QueryBuilder()
    .limit(value: 10)
    .page(value: 3);

final PaginatedDocsDTO result = await sdk.find(slug: 'posts', query: query);

// result.page        — 3
// result.hasNextPage — true / false
// result.totalPages  — total pages available

// Serializes to: ?limit=10&page=3
```

### Pagination

Toggles pagination for the query. When pagination is disabled, matching documents are returned in a single response rather than split into pages.

An explicit `limit()` is still respected, allowing you to disable pagination while limiting the number of documents returned. Disabling pagination also avoids the additional count query normally used to calculate pagination totals.

```dart
QueryBuilder pagination({required bool value})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `value` | `bool` | `false` disables pagination and returns every match. |

#### Example
```dart
// Every published post, in one response
final query = QueryBuilder()
    .where(callback: (where) => where.field(field: '_status').isEqualTo(value: 'published'))
    .pagination(value: false);

// Skip the count query, but still cap the result set
final capped = QueryBuilder()
    .pagination(value: false)
    .limit(value: 100);

// Serializes to: ?limit=100&pagination=false
```

### Sort

Orders results by a field, ascending. Call it more than once to sort by several fields — the calls
accumulate left to right, so the first is the primary sort.

```dart
QueryBuilder sort({required String field})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `field` | `String` | Field name to sort by, ascending. |

#### Example
```dart
// Category first, then title within each category
final query = QueryBuilder()
    .sort(field: 'category')
    .sort(field: 'title');

// Serializes to: ?sort=category%2Ctitle
```

### Sort by descending

Same as `sort()` but in reverse order. The `-` prefix Payload CMS expects is added for you, and passing a field that already has one is safe.

Mixes freely with `sort()` for multi-field ordering.

```dart
QueryBuilder sortByDescending({required String field})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `field` | `String` | Field name to sort by, descending. |

#### Example
```dart
// Featured items first, then newest within each group
final query = QueryBuilder()
    .sortByDescending(field: 'featured')
    .sortByDescending(field: 'createdAt');

// Serializes to: ?sort=-featured%2C-createdAt
```

### Depth

Controls how deeply relationships are resolved.

At depth `0`, relationship fields contain their document IDs. At depth `1`, related documents are populated; increasing the depth allows relationships within those documents to be populated as well.

Because the shape of a relationship field depends on the requested depth, code consuming the result should account for the corresponding value type.

```dart
QueryBuilder depth({required int value})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `value` | `int` | Levels of relationships to resolve. `0` returns bare IDs. |

#### Example
```dart
// author comes back as a full user document rather than an id
final query = QueryBuilder()
    .depth(value: 1);

final DocumentDTO post = await sdk.findById(slug: 'posts', id: '123', query: query);

// Serializes to: ?depth=1
```

### Select

Use `select()` to return only the fields that you specify, instead of the complete document. This is the main tool for trimming the size of the response that gets returned by the query.

Field names can use dot notation to reach nested fields. For example, `'group.number'` is expanded into the nested structure Payload CMS expects.

```dart
QueryBuilder select({required List<String> fields})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `fields` | `List<String>` | Field names to include. Supports dot notation for nested fields. |

#### Example
```dart
// A lightweight listing — just what the UI renders
final query = QueryBuilder()
    .select(fields: <String>['title', 'createdAt']);

// Serializes to: ?select%5Btitle%5D=true&select%5BcreatedAt%5D=true

// Nested fields via dot notation
final nested = QueryBuilder()
    .select(fields: <String>['title', 'group.number']);

// Serializes to: ?select%5Btitle%5D=true&select%5Bgroup%5D%5Bnumber%5D=true
```

### Exclude

The inverse of `select()`, returns all fields *except* those you specify.

Like `select()`, field names can use dot notation to target nested fields. `exclude()` can also be combined with `select()` in the same query.

```dart
QueryBuilder exclude({required List<String> fields})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `fields` | `List<String>` | Field names to exclude. Supports dot notation for nested fields. |

#### Example
```dart
// Everything except the heavy content field
final query = QueryBuilder()
    .exclude(fields: <String>['content']);

// Combined with select
final mixed = QueryBuilder()
    .select(fields: <String>['title', 'group.number'])
    .exclude(fields: <String>['content']);
```

### Populate

Controls which fields are returned when *related* documents are populated.

For example, you can use `depth(value: 1)` to populate an author's document and `populate()` to return only the author's name rather than the complete user document.

The three methods `depth()`, `select()` and `populate()` serve different purposes: `select()` controls the fields returned by the documents being queried, `populate()` controls the fields returned by related documents, and `depth()` controls whether those related documents are populated at all.

`populate()` requires a depth of at least `1`.

The `collection` parameter is the slug of the target collection, not the name of the relationship field.

If the target collection has a `defaultPopulate` configuration, `populate()` replaces that configuration rather than merging with it.

```dart
QueryBuilder populate({required String collection, required List<String> fields})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `collection` | `String` | Slug of the related collection being populated. |
| `fields` | `List<String>` | Field names to return on those related documents. Supports dot notation. |

#### Example
```dart
// Posts with their author resolved, but only the author's name
final query = QueryBuilder()
    .depth(value: 1)
    .populate(collection: 'users', fields: <String>['name']);

final PaginatedDocsDTO result = await sdk.find(slug: 'posts', query: query);

// Serializes to: ?depth=1&populate%5Busers%5D%5Bname%5D=true
```

### Locale

Requests localized fields in the specified locale.

Use `'all'` to return values for all available locales.

```dart
QueryBuilder locale({required String value})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `value` | `String` | Locale code (e.g. `'en'`, `'sv'`), or `'all'` for every locale. |

#### Example
```dart
final query = QueryBuilder()
    .locale(value: 'sv');

// Serializes to: ?locale=sv
```

### Fallback locale

Controls which locale to use when a field has no value in the requested locale.

Pass a locale code to specify the fallback locale, or `'false'` to disable fallback. Disabling fallback allows missing localized values to remain `null` rather than being supplied from another locale.

```dart
QueryBuilder fallbackLocale({required String value})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `value` | `String` | Locale code to fall back to, or `'false'` to disable fallback entirely. |

#### Example
```dart
// Swedish only — untranslated fields come back null instead of silently showing English
final query = QueryBuilder()
    .locale(value: 'sv')
    .fallbackLocale(value: 'false');

// Serializes to: ?locale=sv&fallback-locale=false
```

### Where

Filters which documents get returned by the query. The callback receives a builder for describing
the filter: conditions on fields, plus groups where all or at least one must match.

```dart
QueryBuilder where({required void Function(WhereBuilder) callback})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `void Function(WhereBuilder)` | Receives a builder for describing the filter. |

Calling `where()` again adds to the same filter.

Inside the callback:

| Method | Parameters | Description |
|--------|-----------|-------------|
| `field()` | `String field` | Starts a condition on a field; the comparison method called on the result adds it. |
| `and()` | `void Function(WhereBuilder) callback` | Adds a group of conditions that must all match. |
| `or()` | `void Function(WhereBuilder) callback` | Adds an alternative; at least one alternative must match. |

#### Field

`field()` names the field; a comparison method called on the result adds the condition and
returns the `WhereBuilder`, so the next `field()` can follow. Conditions on different fields must
all match. For several comparisons on one field, call `field()` again with the same name: they are
combined, and if the same comparison is set twice on a field, the last value is used. `field()` on
its own, with no comparison, adds nothing.

| Parameter | Type | Description |
|-----------|------|-------------|
| `field` | `String` | Field name to filter on. Supports dot notation for nested fields. |

The comparison methods:

| Method | Value | Matches when the field value… |
|--------|-------|-------------------------------|
| `isEqualTo()` | `Object?` | equals the value |
| `isNotEqualTo()` | `Object?` | does not equal the value |
| `isGreaterThan()` | `Object?` | is greater than the value |
| `isGreaterThanOrEqualTo()` | `Object?` | is greater than or equal to the value |
| `isLessThan()` | `Object?` | is less than the value |
| `isLessThanOrEqualTo()` | `Object?` | is less than or equal to the value |
| `isIn()` | `List<Object?>` | is one of the values |
| `isNotIn()` | `List<Object?>` | is none of the values |
| `containsAll()` | `List<Object?>` | (an array) contains every one of the values |
| `contains()` | `Object?` | contains the given string |
| `isLike()` | `Object?` | contains every word of the given string, in any order, case-insensitive |
| `isNotLike()` | `Object?` | does not match the given pattern |
| `exists()` | `bool`, default `true` | has a value (`true`) or has none (`false`) |
| `isWithin()` | `Object?` | (a point) lies within the given polygon |
| `intersects()` | `Object?` | (a geometry) intersects the given geometry |
| `isNear()` | `Object?` | (a point) is near the given coordinates |

A value can be a string, number, boolean, date, list, map or an object with a `toJson()` method. It
throws if it can't be sent as JSON, such as `NaN` or an object that references itself, and later
changes to it are ignored. The list methods take any `List`, such as `<int>[1, 2]`; a `String` is
not a list, so `isIn(values: 'abc')` does not compile.

> **Dates:** `DateTime` serializes as a UTC ISO 8601 timestamp with millisecond precision (`2026-03-01T12:30:45.000Z`); a local `DateTime` is converted to UTC. For a plain date, pass a string (`'2026-03-01'`).

```dart
// Published posts with more than 100 views
final query = QueryBuilder()
    .where(callback: (where) => where
        .field(field: '_status').isEqualTo(value: 'published')
        .field(field: 'views').isGreaterThan(value: 100));

// Serializes to: ?where%5B_status%5D%5Bequals%5D=published&where%5Bviews%5D%5Bgreater_than%5D=100
```

```dart
// A range: two comparisons on one field
final query = QueryBuilder()
    .where(callback: (where) => where
        .field(field: 'views').isGreaterThan(value: 100)
        .field(field: 'views').isLessThan(value: 500));

// Serializes to: ?where%5Bviews%5D%5Bgreater_than%5D=100&where%5Bviews%5D%5Bless_than%5D=500
```

#### And

Adds a group of conditions that must all match. Each call adds one group, and groups can contain
further `and()` and `or()` groups. It is also the way to apply the same comparison to one field twice:

```dart
// Published posts whose title contains both "release" and "notes"
final query = QueryBuilder()
    .where(callback: (where) => where
        .field(field: '_status').isEqualTo(value: 'published')
        .and(callback: (group) => group.field(field: 'title').isLike(value: 'release'))
        .and(callback: (group) => group.field(field: 'title').isLike(value: 'notes')));

// Serializes to: ?where%5B_status%5D%5Bequals%5D=published&where%5Band%5D%5B0%5D%5Btitle%5D%5Blike%5D=release&where%5Band%5D%5B1%5D%5Btitle%5D%5Blike%5D=notes
```

#### Or

Adds an alternative; at least one alternative must match. Each call adds one alternative, and every
condition inside the same callback must match for that alternative to match.

```dart
// Published, and in one of two categories
final query = QueryBuilder()
    .where(callback: (where) => where
        .field(field: '_status').isEqualTo(value: 'published')
        .or(callback: (alternative) => alternative.field(field: 'category').isEqualTo(value: 'news'))
        .or(callback: (alternative) => alternative.field(field: 'category').isEqualTo(value: 'blog')));

// Serializes to: ?where%5B_status%5D%5Bequals%5D=published&where%5Bor%5D%5B0%5D%5Bcategory%5D%5Bequals%5D=news&where%5Bor%5D%5B1%5D%5Bcategory%5D%5Bequals%5D=blog
```

```dart
// Either featured with more than 100 views, or in the "news" category
final query = QueryBuilder()
    .where(callback: (where) => where
        .or(callback: (alternative) => alternative
            .field(field: 'featured').isEqualTo(value: true)
            .field(field: 'views').isGreaterThan(value: 100))
        .or(callback: (alternative) => alternative.field(field: 'category').isEqualTo(value: 'news')));

// Serializes to: ?where%5Bor%5D%5B0%5D%5Bfeatured%5D%5Bequals%5D=true&where%5Bor%5D%5B0%5D%5Bviews%5D%5Bgreater_than%5D=100&where%5Bor%5D%5B1%5D%5Bcategory%5D%5Bequals%5D=news
```

### Join

Configures the documents returned through a **join field** — the reverse side of a
relationship, such as a post's comments. The join's value is itself a paginated resultset
(`docs`, `hasNextPage`). Without configuration it returns Payload's defaults.

`join()` lets you page, sort, filter and count that nested set independently of the parent
query, or switch a join field off. Filtering a join narrows the nested documents only — a parent with no matches is still returned with an empty set.

The callback receives a builder whose methods all take an `on` parameter: the name of the
`join field` on the collection you're querying (`'comments'` on a `posts` document).

```dart
QueryBuilder join({required void Function(JoinBuilder) callback})
```

| Parameter | Type | Description |
|-----------|------|-------------|
| `callback` | `void Function(JoinBuilder)` | Receives a builder for configuring join fields. |

Inside the callback:

| Method | Parameters | Description |
|--------|-----------|-------------|
| `limit()` | `String on, int value` | Maximum joined documents to return. |
| `page()` | `String on, int value` | Page of joined documents. |
| `sort()` | `String on, String field` | Sort joined documents ascending. |
| `sortByDescending()` | `String on, String field` | Sort joined documents descending. |
| `count()` | `String on, bool value = true` | Include a total count of joined documents. |
| `where()` | `String on, void Function(WhereBuilder) callback` | Filter joined documents. The callback works like `where()` on the query. |
| `disable()` | `String on` | Omit this join field from the response. |

A call with an empty `on` is ignored, as is a `sort()` or `sortByDescending()` call with an empty `field`.

#### Example
```dart
// Posts, each with their 5 newest comments mentioning "hello"
final query = QueryBuilder()
    .join(callback: (join) => join
        .limit(on: 'comments', value: 5)
        .sortByDescending(on: 'comments', field: 'createdAt')
        .where(on: 'comments', callback: (where) => where.field(field: 'content').contains(value: 'hello')));

final PaginatedDocsDTO result = await sdk.find(slug: 'posts', query: query);
```

A join field can also be switched off. Disabling names the field and a disabled
field is omitted from the document entirely rather than returned empty:

```dart
final query = QueryBuilder()
    .join(callback: (join) => join.disable(on: 'comments'));

// Serializes to: ?joins%5Bcomments%5D=false
```

## DTOs

The included DTOs provide a common transport-level representation of Payload CMS REST API responses. They are not intended to be your final domain models. `DocumentDTO` captures the universal fields (`id`, `createdAt`, `updatedAt`). Its `json` property, a `Map<String, Object?>`, holds the whole document, so the fields of your own collections are available there.

The DTOs can be mapped to richer, strongly typed models in your own application. Define your model with a `fromJson` constructor, written by hand or generated with a package such as `json_serializable`:

```dart
class BlogPost
{
    final String? id;
    final String? title;
    final String? summary;
    final DateTime? publicationDate;

    BlogPost({this.id, this.title, this.summary, this.publicationDate});

    factory BlogPost.fromJson(Map<String, Object?> json)
    {
        final publishedAt = json['publishedAt'] as String?;

        return BlogPost(
            id: json['id']?.toString(),
            title: json['title'] as String?,
            summary: json['summary'] as String?,
            publicationDate: publishedAt == null ? null : DateTime.parse(publishedAt),
        );
    }
}
```

Mapping a DTO is then a single call:

```dart
final DocumentDTO dto = await sdk.findById(slug: 'posts', id: '123');
final post = BlogPost.fromJson(dto.json);

// Works the same for paginated results:
final PaginatedDocsDTO result = await sdk.find(slug: 'posts');
final posts = result.docs.map((doc) => BlogPost.fromJson(doc.json)).toList();
```

### DocumentDTO

Returned by single-document operations (`create()`, `findById()`, `updateById()`, `deleteById()`, globals, versions).

| Property | Type | Description |
|----------|------|-------------|
| `id` | `String` | Document ID. |
| `json` | `Map<String, Object?>` | The full raw JSON payload. |
| `createdAt` | `DateTime?` | Creation timestamp. |
| `updatedAt` | `DateTime?` | Last update timestamp. |

### PaginatedDocsDTO

Returned by paginated read operations (`find()`, `findVersions()`, `findGlobalVersions()`).

| Property | Type | Description |
|----------|------|-------------|
| `docs` | `List<DocumentDTO>` | List of documents. |
| `totalDocs` | `int` | Total matching documents. |
| `totalPages` | `int` | Total pages. |
| `page` | `int?` | Current page. |
| `limit` | `int` | Documents per page. |
| `hasNextPage` | `bool` | Whether a next page exists. |
| `hasPrevPage` | `bool` | Whether a previous page exists. |
| `nextPage` | `int?` | Next page number. |
| `prevPage` | `int?` | Previous page number. |
| `pagingCounter` | `int` | 1-based position, in the whole result, of the first document on this page. |

### TotalDocsDTO

Returned by `count()`.

| Property | Type | Description |
|----------|------|-------------|
| `totalDocs` | `int` | Total matching documents. |

### BulkOperationDTO

Returned by bulk write operations (`update()`, `delete()`). Maps to Payload's `BulkOperationResult` response shape.

| Property | Type | Description |
|----------|------|-------------|
| `docs` | `List<DocumentDTO>` | Documents successfully affected by the operation. |
| `errors` | `List<BulkOperationErrorDTO>` | Per-document errors, if any. Each has `id` and `message`. |

### Auth DTOs

| DTO | Returned by | Properties |
|-----|-------------|------------|
| `LoginResultDTO` | `login()` | `token`, `exp`, `user` (DocumentDTO), `message` |
| `MeResultDTO` | `me()` | `user`, `token`, `exp`, `collection`, `strategy`, `message` |
| `RefreshResultDTO` | `refreshToken()` | `refreshedToken`, `exp`, `user`, `setCookie`, `strategy` |
| `ResetPasswordResultDTO` | `resetPassword()` | `user`, `token` |
| `MessageDTO` | `forgotPassword()`, `verifyEmail()`, `logout()`, `unlock()` | `message` |

### RequestErrorDTO

Represents one entry in the `errors[]` array from a failed Payload CMS REST API response, or the response's top-level `message` when it has no `errors` array. Payload's error shape is intentionally dynamic — the fields below are modeled when present. The `json` property gives access to the full raw entry, including the `data` block present on `ValidationError` and `APIError` responses.

| Property | Type | Description |
|----------|------|-------------|
| `name` | `String?` | The error class name (e.g. `'ValidationError'`, `'QueryError'`). Sourced from `errors[n].name`. |
| `message` | `String?` | The human-readable error message. Sourced from `errors[n].message`, or the top-level `message`. |
| `field` | `String?` | The field path associated with the error. Set on Mongoose validation items only. |
| `json` | `Map<String, Object?>` | The full raw JSON for this entry; `{ "message": … }` for an entry made from a top-level `message`. |

See [Error Handling](#error-handling) for usage examples.

## Error Handling

`PayloadSDKError` is thrown when a Payload CMS REST API request fails with a non-2xx status code. The one exception is a bulk `update()` or `delete()` whose response reports per-document errors: it returns its result, even when no document was written — see [Update](#update).

Other failures surface as exceptions of their own: `http.RequestAbortedException` when the request is cancelled, `http.ClientException` when the server cannot be reached, and `FormatException` when a successful response body is not a JSON object. `RequestAbortedException` is itself a `ClientException`, so catch it first. An invalid query value throws as soon as it is passed to a comparison method or `addCustomParam()` (see [Field](#field)). A slug, id or token that is empty, `.` or `..` throws `ArgumentError`, as does a path with a `.` or `..` segment passed to `request()`, and no request is sent.

| Property | Type | Description |
|----------|------|-------------|
| `statusCode` | `int` | HTTP status code. |
| `response` | `http.Response?` | The originating HTTP response. |
| `message` | `String` | The message of the first entry in `result`. When `result` is empty or its first entry has no message: `[PayloadSDKError] Request failed with status: N`. |
| `body` | `String?` | The raw unparsed response body, if available. |
| `serverStack` | `String?` | Server-side stack trace. Payload CMS includes this only when its `debug` config option is on. |
| `result` | `List<RequestErrorDTO>` | Parsed entries from `errors[]` in the response body. When the body has no `errors` array but a top-level `message` (for example an unknown collection or route), one entry holding that message. Empty when the body has neither, such as a non-JSON body. |

Each entry in `result` is a [`RequestErrorDTO`](#requesterrordto).

### Basic usage

```dart
import 'package:http/http.dart' as http;

try
{
    final DocumentDTO document = await sdk.findById(slug: 'posts', id: 'nonexistent');
}
on PayloadSDKError catch (error)
{
    print('Status: ${error.statusCode}');

    for (final entry in error.result)
    {
        print('${entry.name ?? 'error'}: ${entry.message}');
    }
}
on http.RequestAbortedException
{
    // Cancelled
}
on http.ClientException
{
    // Network failure
}
on FormatException
{
    // The response body is not a JSON object
}
```

### Cancelling a request

Every request method takes an optional `abortTrigger`. When that future completes, the request is stopped and throws `http.RequestAbortedException`. A write that has already reached Payload may still be carried out.

```dart
import 'dart:async';

final cancel = Completer<void>();
final pending = sdk.find(slug: 'posts', abortTrigger: cancel.future);

// Later, for example when the user leaves the page; `pending` then throws:
cancel.complete();

// Give up after 10 seconds
final PaginatedDocsDTO result = await sdk.find(
    slug: 'posts',
    abortTrigger: Future<void>.delayed(const Duration(seconds: 10)),
);
```

`Future.timeout()` only stops waiting: the request itself goes on.

### Accessing richer error data via json

Payload's `ValidationError` responses include a `data` block with field-level detail. The library does not model this automatically — define your own types and map from the `json` escape hatch:

```dart
class ValidationFieldError
{
    final String? message;
    final String? path;

    ValidationFieldError({this.message, this.path});
}

class ValidationError
{
    final String? collection;
    final String? global;
    final String? id;
    final String? message;
    final List<ValidationFieldError> fieldErrors;

    ValidationError({this.collection, this.global, this.id, this.message, required this.fieldErrors});

    static ValidationError? fromJson(Map<String, Object?> json)
    {
        final data = json['data'];

        if (json['name'] != 'ValidationError' || data is! Map<String, Object?>)
        {
            return null;
        }

        final fieldErrors = <ValidationFieldError>[];
        final errors = data['errors'];

        if (errors is List<Object?>)
        {
            for (final item in errors)
            {
                if (item is! Map<String, Object?>)
                {
                    continue;
                }

                fieldErrors.add(ValidationFieldError(
                    message: item['message'] as String?,
                    path: item['path'] as String?,
                ));
            }
        }

        return ValidationError(
            collection: data['collection'] as String?,
            global: data['global'] as String?,
            id: data['id']?.toString(),
            message: json['message'] as String?,
            fieldErrors: fieldErrors,
        );
    }
}
```

Then use it when catching a `PayloadSDKError`:

```dart
on PayloadSDKError catch (error)
{
    for (final entry in error.result)
    {
        final validationError = ValidationError.fromJson(entry.json);

        if (validationError == null)
        {
            print('${entry.name ?? 'error'}: ${entry.message}');
            continue;
        }

        print("Validation failed on '${validationError.collection ?? validationError.global}':");

        for (final fieldError in validationError.fieldErrors)
        {
            print('  ${fieldError.path}: ${fieldError.message}');
        }
    }
}
```

## Customizing the SDK

Payload CMS can be extended with plugins and custom server-side functionality without requiring changes to this SDK. Because the SDK works against Payload CMS's REST API rather than a fixed schema, most extensions can be used through the existing API.

- **New collections or fields** — use the existing `find()`, `create()`, `update()`, etc. methods. Collection slugs are passed as strings, and `DocumentDTO.json` exposes fields returned by the API.
- **Custom REST endpoints** — use [`request()`](#custom-endpoints) for endpoints not covered by the built-in methods.
- **Custom query parameters** — use `addCustomParam()` for query parameters not represented by `QueryBuilder`.

### Add custom param

`addCustomParam()` registers an arbitrary query-string parameter. This is useful for plugin-specific parameters or custom server configuration.

| Method | Parameters | Description |
|--------|-----------|-------------|
| `addCustomParam()` | `String key, Object? value` | Registers an arbitrary query-string parameter. Accepts a string, number, boolean, date, list, map or object, like the comparison methods such as `isEqualTo()`. |

```dart
import 'package:payload_cms_flutter_sdk/extensions.dart';

final query = QueryBuilder()
    .addCustomParam(key: 'myPluginParam', value: 'value');
```
