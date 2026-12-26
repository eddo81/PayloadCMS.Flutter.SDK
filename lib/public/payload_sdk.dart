import 'dart:convert';

import 'package:http/http.dart' as http;

import '../src/extensions/http_extensions.dart';
import '../src/extensions/json_extensions.dart';
import '../src/extensions/payload_sdk_error_extensions.dart';
import '../src/http/default_http_client.dart';
import '../src/http/request_headers.dart';
import '../src/http/url_builder.dart';
import '../src/upload/form_data_builder.dart';
import 'config/api_key_auth.dart';
import 'config/jwt_auth.dart';
import 'config/payload_sdk_config.dart';
import 'config/request_config.dart';
import 'enums/http_method.dart';
import 'models/auth/login_result_dto.dart';
import 'models/auth/me_result_dto.dart';
import 'models/auth/message_dto.dart';
import 'models/auth/refresh_result_dto.dart';
import 'models/auth/reset_password_result_dto.dart';
import 'models/collection/bulk_operation_dto.dart';
import 'models/collection/document_dto.dart';
import 'models/collection/paginated_docs_dto.dart';
import 'models/collection/total_docs_dto.dart';
import 'payload_sdk_error.dart';
import 'query/query_builder.dart';
import 'upload/file_upload.dart';

/// HTTP client for the Payload CMS REST API.
///
/// Provides typed methods for `collections`, `globals`,
/// `auth`, `versions`, and file uploads.
class PayloadSDK
{
    late final PayloadSDKConfig _config;
    late final UrlBuilder _urlBuilder;
    late final RequestHeaders _requestHeaders;
    late final http.Client _httpClient;

    /// Initializes a new instance of [PayloadSDK].
    ///
    /// [baseUrl] is the base URL of the Payload CMS instance (e.g. `https://cms.example.com`).
    /// [config] is the settings applied to every request this instance makes. Defaults are used when omitted.
    /// [httpClient] is an optional [http.Client] instance to use for all requests.
    /// The caller is responsible for its lifetime and for closing it. If omitted, a shared default client is used instead.
    PayloadSDK({required String baseUrl, PayloadSDKConfig? config, http.Client? httpClient})
    {
        _config = config ?? PayloadSDKConfig();
        _urlBuilder = UrlBuilder(baseUrl: baseUrl, strictEncoding: _config.strictEncoding);
        _requestHeaders = RequestHeaders();
        _httpClient = httpClient ?? DefaultHttpClient.get();
    }

    /// Sets the custom headers to include with every request, replacing any set before.
    ///
    /// An `Authorization` header set here is overridden while a credential is set with [setJwtAuth] or [setApiKeyAuth]. Headers passed to a single request override these for that request only. Header names are matched case-insensitively.
    ///
    /// [headers] are the custom headers to set.
    void setHeaders({required Map<String, String> headers})
    {
        _requestHeaders.setHeaders(headers: headers);
    }

    /// Sets an API key credential for all subsequent requests, replacing any credential set before.
    ///
    /// An `Authorization` header passed to a single request overrides it for that request only.
    ///
    /// [auth] is the [ApiKeyAuth] credential to use.
    void setApiKeyAuth({required ApiKeyAuth auth})
    {
        _requestHeaders.setAuth(auth: auth);
    }

    /// Sets a JWT bearer token credential for all subsequent requests, replacing any credential set before.
    ///
    /// An `Authorization` header passed to a single request overrides it for that request only.
    ///
    /// [auth] is the [JwtAuth] credential to use.
    void setJwtAuth({required JwtAuth auth})
    {
        _requestHeaders.setAuth(auth: auth);
    }

    /// Clears the credential set with [setJwtAuth] or [setApiKeyAuth].
    ///
    /// An `Authorization` header set with [setHeaders] is still sent.
    void clearAuth()
    {
        _requestHeaders.clearAuth();
    }

    /// Sends a request to any path on the Payload CMS instance and returns the response.
    ///
    /// For custom endpoints. Sends the custom headers and the credential, like every other method.
    /// A non-2xx response throws [PayloadSDKError]. The body of a successful response is not parsed:
    /// that is left to the caller.
    ///
    /// [config] is the request options: method, path, and optional body, query, file and headers.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the successful HTTP response.
    ///
    /// Throws an [ArgumentError] if the path has a `.` or `..` segment.
    Future<http.Response> request({required RequestConfig config, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setPath(path: config.path).setQueryParameters(query: config.query).build();
        final headers = _requestHeaders.merge(overrides: RequestHeaders(headers: config.headers));
        final data = config.body ?? <String, Object?>{};
        final file = config.file;
        http.BaseRequest request;

        if (file != null)
        {
            request = FormDataBuilder.build(method: config.method, url: url, file: file, data: data, abortTrigger: abortTrigger);
        }
        else
        {
            final jsonRequest = http.AbortableRequest(config.method.value, Uri.parse(url), abortTrigger: abortTrigger);

            if (config.body != null)
            {
                // Set before the body, which would otherwise be marked as plain text.
                jsonRequest.headers['Content-Type'] = 'application/json';
                jsonRequest.body = data.toJsonString();
            }

            request = jsonRequest;
        }

        request.addHeaders(headers: headers);

        final response = await http.Response.fromStream(await _httpClient.send(request));

        if (response.statusCode < 200 || response.statusCode > 299)
        {
            final text = utf8.decode(response.bodyBytes, allowMalformed: true);

            throw PayloadSDKError(
                statusCode: response.statusCode,
                response: response,
                body: text.isNotEmpty ? text : null
            );
        }

        return response;
    }

    /// Executes an HTTP request and returns parsed JSON.
    ///
    /// Merges default headers, applies auth, and parses the response body.
    /// A non-2xx response throws [PayloadSDKError]. A response body that is not a JSON object throws [FormatException].
    ///
    /// [url] is the fully resolved request URL.
    /// [method] is an optional HTTP method; defaults to GET.
    /// [data] is optional data to send.
    /// [file] is an optional file to upload with the data.
    /// [headers] are optional headers for this request only.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the parsed JSON object.
    ///
    /// Throws a [PayloadSDKError] on non-2xx responses, and a [FormatException] on a response body that is not a JSON object.
    Future<Map<String, Object?>> _request({required String url, HttpMethod? method, Map<String, Object?>? data, FileUpload? file, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final resolvedMethod = method ?? HttpMethod.get;
        final resolvedHeaders = _requestHeaders.merge(overrides: RequestHeaders(headers: headers));
        final body = data ?? <String, Object?>{};
        http.BaseRequest request;

        if (file != null)
        {
            request = FormDataBuilder.build(method: resolvedMethod, url: url, file: file, data: body, abortTrigger: abortTrigger);
        }
        else
        {
            final jsonRequest = http.AbortableRequest(resolvedMethod.value, Uri.parse(url), abortTrigger: abortTrigger);

            if (data != null)
            {
                // Set before the body, which would otherwise be marked as plain text.
                jsonRequest.headers['Content-Type'] = 'application/json';
                jsonRequest.body = body.toJsonString();
            }

            request = jsonRequest;
        }

        resolvedHeaders.putIfAbsent('Accept', () => 'application/json');

        request.addHeaders(headers: resolvedHeaders);

        final response = await http.Response.fromStream(await _httpClient.send(request));

        final text = utf8.decode(response.bodyBytes, allowMalformed: true);

        if (response.statusCode < 200 || response.statusCode > 299)
        {
            throw PayloadSDKError(
                statusCode: response.statusCode,
                response: response,
                body: text.isNotEmpty ? text : null
            );
        }

        final json = text.parseJson();

        if (json == null)
        {
            throw const FormatException('Expected a JSON object in the response body.');
        }

        return json;
    }

    /// Retrieves a paginated list of documents from a `collection`.
    ///
    /// [slug] is the `collection` slug.
    /// [query] is an optional [QueryBuilder] for filtering, sorting, pagination.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns a paginated response containing matching documents.
    Future<PaginatedDocsDTO> find({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).setQueryParameters(query: query).build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = PaginatedDocsDTO.fromJson(json: json);

        return dto;
    }

    /// Retrieves a single document by its ID.
    ///
    /// A document that does not exist throws [PayloadSDKError] with status 404.
    ///
    /// [slug] is the `collection` slug.
    /// [id] is the document ID.
    /// [query] is an optional [QueryBuilder] for depth, locale, etc.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the requested document.
    Future<DocumentDTO> findById({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: id).setQueryParameters(query: query).build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = DocumentDTO.fromJson(json: json);

        return dto;
    }

    /// Creates a new document in a `collection`.
    ///
    /// [slug] is the `collection` slug.
    /// [data] is the document data to create.
    /// [query] is an optional [QueryBuilder] — e.g. `draft(value: true)` to save as a draft, or `locale`.
    /// [file] is an optional file for `upload`-enabled collections.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the created document.
    Future<DocumentDTO> create({required String slug, required Map<String, Object?> data, QueryBuilder? query, FileUpload? file, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).setQueryParameters(query: query).build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, data: data, file: file, headers: headers, abortTrigger: abortTrigger);
        var doc = <String, Object?>{};

        final docObject = json['doc'];

        if (docObject is Map<String, Object?>)
        {
            doc = docObject;
        }

        final dto = DocumentDTO.fromJson(json: doc);

        return dto;
    }

    /// Deletes multiple documents matching a query.
    ///
    /// The query must contain `where` conditions; without them Payload rejects the request.
    ///
    /// Deletes permanently, even in collections with a trash.
    ///
    /// [slug] is the `collection` slug.
    /// [query] is the [QueryBuilder] with `where` conditions selecting the documents.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the bulk result containing deleted documents. When some documents could not be deleted, the result is still returned and [BulkOperationDTO.errors] reports them.
    Future<BulkOperationDTO> delete({required String slug, required QueryBuilder query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).setQueryParameters(query: query).build();
        final method = HttpMethod.delete;

        Map<String, Object?>? json;

        try
        {
            json = await _request(url: url, method: method, headers: headers, abortTrigger: abortTrigger);
        }
        on PayloadSDKError catch (error)
        {
            json = error.asBulkOperationResult();

            if (json == null)
            {
                rethrow;
            }
        }

        final dto = BulkOperationDTO.fromJson(json: json);

        return dto;
    }

    /// Deletes a single document by its ID.
    ///
    /// Deletes permanently, even in collections with a trash.
    ///
    /// [slug] is the `collection` slug.
    /// [id] is the document ID.
    /// [query] is an optional [QueryBuilder] — e.g. `trash(value: true)` to permanently delete an already soft-deleted document (without it, the server can't find a trashed document by ID at all).
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the deleted document.
    Future<DocumentDTO> deleteById({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: id).setQueryParameters(query: query).build();
        final method = HttpMethod.delete;

        final json = await _request(url: url, method: method, headers: headers, abortTrigger: abortTrigger);
        var doc = <String, Object?>{};

        final docObject = json['doc'];

        if (docObject is Map<String, Object?>)
        {
            doc = docObject;
        }

        final dto = DocumentDTO.fromJson(json: doc);

        return dto;
    }

    /// Updates multiple documents matching a query.
    ///
    /// The query must contain `where` conditions; without them Payload rejects the request.
    ///
    /// [slug] is the `collection` slug.
    /// [data] are the fields to update on matching documents.
    /// [query] is the [QueryBuilder] with `where` conditions selecting the documents.
    /// [file] is an optional file for `upload`-enabled collections.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the bulk result containing updated documents. When some documents could not be updated, the result is still returned and [BulkOperationDTO.errors] reports them.
    Future<BulkOperationDTO> update({required String slug, required Map<String, Object?> data, required QueryBuilder query, FileUpload? file, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).setQueryParameters(query: query).build();
        final method = HttpMethod.patch;

        Map<String, Object?>? json;

        try
        {
            json = await _request(url: url, method: method, data: data, file: file, headers: headers, abortTrigger: abortTrigger);
        }
        on PayloadSDKError catch (error)
        {
            json = error.asBulkOperationResult();

            if (json == null)
            {
                rethrow;
            }
        }

        final dto = BulkOperationDTO.fromJson(json: json);

        return dto;
    }

    /// Updates a single document by its ID.
    ///
    /// [slug] is the `collection` slug.
    /// [id] is the document ID.
    /// [data] are the fields to update.
    /// [query] is an optional [QueryBuilder] — e.g. `draft(value: true)` to save the edit as a draft version, or `locale`.
    /// [file] is an optional file for `upload`-enabled collections.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the updated document.
    Future<DocumentDTO> updateById({required String slug, required String id, required Map<String, Object?> data, QueryBuilder? query, FileUpload? file, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: id).setQueryParameters(query: query).build();
        final method = HttpMethod.patch;

        final json = await _request(url: url, method: method, data: data, file: file, headers: headers, abortTrigger: abortTrigger);
        var doc = <String, Object?>{};

        final docObject = json['doc'];

        if (docObject is Map<String, Object?>)
        {
            doc = docObject;
        }

        final dto = DocumentDTO.fromJson(json: doc);

        return dto;
    }

    /// Retrieves the total document count for a `collection`.
    ///
    /// [slug] is the `collection` slug.
    /// [query] is an optional [QueryBuilder] for filtering.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns a [TotalDocsDTO] holding the total document count.
    Future<TotalDocsDTO> count({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'count').setQueryParameters(query: query).build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = TotalDocsDTO.fromJson(json: json);

        return dto;
    }

    /// Retrieves a `global` document.
    ///
    /// A `global` that has never been saved, or that read access filters out, is still returned, but without an `id`.
    ///
    /// [slug] is the `global` slug.
    /// [query] is an optional [QueryBuilder] — e.g. `depth`, `locale`, `draft(value: true)`, `select`, `populate`.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the `global` document.
    Future<DocumentDTO> findGlobal({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setGlobal(slug: slug).setQueryParameters(query: query).build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = DocumentDTO.fromJson(json: json);

        return dto;
    }

    /// Updates a `global` document.
    ///
    /// [slug] is the `global` slug.
    /// [data] are the fields to update.
    /// [query] is an optional [QueryBuilder] — e.g. `draft(value: true)` to save the edit as a draft version, or `locale`.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the updated `global` document.
    Future<DocumentDTO> updateGlobal({required String slug, required Map<String, Object?> data, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setGlobal(slug: slug).setQueryParameters(query: query).build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, data: data, headers: headers, abortTrigger: abortTrigger);
        var result = <String, Object?>{};

        final resultObject = json['result'];

        if (resultObject is Map<String, Object?>)
        {
            result = resultObject;
        }

        final dto = DocumentDTO.fromJson(json: result);

        return dto;
    }

    /// Retrieves a paginated list of `versions` for a `collection`.
    ///
    /// [slug] is the `collection` slug.
    /// [query] is an optional [QueryBuilder] for filtering, sorting, pagination.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns a paginated response containing `version` documents.
    Future<PaginatedDocsDTO> findVersions({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'versions').setQueryParameters(query: query).build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = PaginatedDocsDTO.fromJson(json: json);

        return dto;
    }

    /// Retrieves a single `version` document by its ID.
    ///
    /// A `version` that does not exist throws [PayloadSDKError] with status 404.
    ///
    /// [slug] is the `collection` slug.
    /// [id] is the `version` ID.
    /// [query] is an optional [QueryBuilder] — e.g. `depth`, `locale`, `draft(value: true)`, `select`, `populate`, `trash(value: true)`.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the `version` document.
    Future<DocumentDTO> findVersionById({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'versions').addSegment(value: id).setQueryParameters(query: query).build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = DocumentDTO.fromJson(json: json);

        return dto;
    }

    /// Restores a `collection` document to a specific `version`.
    ///
    /// [slug] is the `collection` slug.
    /// [id] is the `version` ID to restore.
    /// [query] is an optional [QueryBuilder] — e.g. `depth`, `locale`, `draft(value: true)`, `populate`.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the restored document.
    Future<DocumentDTO> restoreVersion({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'versions').addSegment(value: id).setQueryParameters(query: query).build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, headers: headers, abortTrigger: abortTrigger);
        final dto = DocumentDTO.fromJson(json: json);

        return dto;
    }

    /// Retrieves a paginated list of `versions` for a `global`.
    ///
    /// [slug] is the `global` slug.
    /// [query] is an optional [QueryBuilder] for filtering, sorting, pagination.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns a paginated response containing `version` documents.
    Future<PaginatedDocsDTO> findGlobalVersions({required String slug, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setGlobal(slug: slug).addSegment(value: 'versions').setQueryParameters(query: query).build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = PaginatedDocsDTO.fromJson(json: json);

        return dto;
    }

    /// Retrieves a single `global` `version` document by its ID.
    ///
    /// A `version` that does not exist throws [PayloadSDKError] with status 404.
    ///
    /// [slug] is the `global` slug.
    /// [id] is the `version` ID.
    /// [query] is an optional [QueryBuilder] — e.g. `depth`, `locale`, `draft(value: true)`, `select`, `populate`.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the `version` document.
    Future<DocumentDTO> findGlobalVersionById({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setGlobal(slug: slug).addSegment(value: 'versions').addSegment(value: id).setQueryParameters(query: query).build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = DocumentDTO.fromJson(json: json);

        return dto;
    }

    /// Restores a `global` document to a specific `version`.
    ///
    /// [slug] is the `global` slug.
    /// [id] is the `version` ID to restore.
    /// [query] is an optional [QueryBuilder] — e.g. `depth`, `locale`, `draft(value: true)`, `populate`.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the restored document.
    Future<DocumentDTO> restoreGlobalVersion({required String slug, required String id, QueryBuilder? query, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setGlobal(slug: slug).addSegment(value: 'versions').addSegment(value: id).setQueryParameters(query: query).build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, headers: headers, abortTrigger: abortTrigger);
        var doc = <String, Object?>{};

        final docObject = json['doc'];

        if (docObject is Map<String, Object?>)
        {
            doc = docObject;
        }

        final dto = DocumentDTO.fromJson(json: doc);

        return dto;
    }

    /// Sends the credentials to Payload and returns the JWT it issues.
    ///
    /// To authenticate this SDK instance pass the returned token to [setJwtAuth] before making further requests.
    ///
    /// [slug] is the `auth`-enabled `collection` slug.
    /// [data] are the login credentials (e.g. `{ email, password }`).
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the login result containing token, expiration, and user.
    Future<LoginResultDTO> login({required String slug, required Map<String, Object?> data, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'login').build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, data: data, headers: headers, abortTrigger: abortTrigger);
        final dto = LoginResultDTO.fromJson(json: json);

        return dto;
    }

    /// Retrieves the currently authenticated user.
    ///
    /// [slug] is the `auth`-enabled `collection` slug.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the current user with token and session metadata; `user` is `null` when not authenticated.
    Future<MeResultDTO> me({required String slug, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'me').build();
        final json = await _request(url: url, headers: headers, abortTrigger: abortTrigger);
        final dto = MeResultDTO.fromJson(json: json);

        return dto;
    }

    /// Exchanges the previously set token for a new one.
    ///
    /// Pass the new token to [setJwtAuth] to use it for further requests. The previous token stays valid until it expires.
    ///
    /// [slug] is the `auth`-enabled `collection` slug.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the new token, expiration, and user.
    Future<RefreshResultDTO> refreshToken({required String slug, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'refresh-token').build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, headers: headers, abortTrigger: abortTrigger);
        final dto = RefreshResultDTO.fromJson(json: json);

        return dto;
    }

    /// Initiates the forgot-password flow.
    ///
    /// [slug] is the `auth`-enabled `collection` slug.
    /// [data] is the request data (e.g. `{ email }`).
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns a message confirming the request was processed.
    Future<MessageDTO> forgotPassword({required String slug, required Map<String, Object?> data, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'forgot-password').build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, data: data, headers: headers, abortTrigger: abortTrigger);
        final dto = MessageDTO.fromJson(json: json);

        return dto;
    }

    /// Completes a password reset using a reset token.
    ///
    /// [slug] is the `auth`-enabled `collection` slug.
    /// [data] is the reset data (e.g. `{ token, password }`).
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns the user document and optional new token.
    Future<ResetPasswordResultDTO> resetPassword({required String slug, required Map<String, Object?> data, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'reset-password').build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, data: data, headers: headers, abortTrigger: abortTrigger);
        final dto = ResetPasswordResultDTO.fromJson(json: json);

        return dto;
    }

    /// Verifies a user's email address using a verification token.
    ///
    /// [slug] is the `auth`-enabled `collection` slug.
    /// [token] is the email verification token.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns a message confirming the verification result.
    Future<MessageDTO> verifyEmail({required String slug, required String token, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'verify').addSegment(value: token).build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, headers: headers, abortTrigger: abortTrigger);
        final dto = MessageDTO.fromJson(json: json);

        return dto;
    }

    /// Ends the session of the previously set token.
    ///
    /// To clear this SDK instance's credential call [clearAuth] afterwards.
    ///
    /// [slug] is the `auth`-enabled `collection` slug.
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns a message confirming the logout.
    Future<MessageDTO> logout({required String slug, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'logout').build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, headers: headers, abortTrigger: abortTrigger);
        final dto = MessageDTO.fromJson(json: json);

        return dto;
    }

    /// Unlocks a user account locked by failed login attempts.
    ///
    /// [slug] is the `auth`-enabled `collection` slug.
    /// [data] is the request data (e.g. `{ email }`).
    /// [headers] are optional headers for this request only. They override the custom headers and the credential on any name they share, matched case-insensitively.
    /// [abortTrigger] is an optional future that cancels the request when it completes.
    ///
    /// Returns a message confirming the unlock.
    Future<MessageDTO> unlock({required String slug, required Map<String, Object?> data, Map<String, String>? headers, Future<void>? abortTrigger}) async
    {
        final url = _urlBuilder.setCollection(slug: slug).addSegment(value: 'unlock').build();
        final method = HttpMethod.post;

        final json = await _request(url: url, method: method, data: data, headers: headers, abortTrigger: abortTrigger);
        final dto = MessageDTO.fromJson(json: json);

        return dto;
    }
}
