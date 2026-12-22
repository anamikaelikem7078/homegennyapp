import 'dart:convert';

import 'package:dio/dio.dart';

import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../utils/json_normalizer.dart';

/// Shared HTTP helpers for all remote datasources.
abstract class BaseRemoteDataSource {
  BaseRemoteDataSource(this._dio);

  final DioClient _dio;

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _dio.get<dynamic>(
      path,
      queryParameters: queryParameters,
    );
    return _extractData(response);
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _dio.post<dynamic>(
      path,
      data: data,
      queryParameters: queryParameters,
    );
    return _extractData(response);
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    final response = await _dio.put<dynamic>(
      path,
      data: data,
    );
    return _extractData(response);
  }

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Map<String, dynamic>? data,
  }) async {
    final response = await _dio.patch<dynamic>(
      path,
      data: data,
    );
    return _extractData(response);
  }

  Future<Map<String, dynamic>> deleteJson(String path, {Map<String, dynamic>? data}) async {
    final response = await _dio.delete<dynamic>(path, data: data);
    return _extractData(response);
  }

  /// Fetches a non-JSON text body (e.g. a server-rendered HTML document).
  Future<String> getText(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _dio.get<String>(
      path,
      queryParameters: queryParameters,
      options: Options(responseType: ResponseType.plain),
    );
    final status = response.statusCode ?? 0;
    final body = response.data;
    if (status < 200 || status >= 300 || body == null) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
        message: 'Request failed with status $status',
      );
    }
    return body;
  }

  /// Fetches a binary body (e.g. a rendered PDF) as raw bytes.
  Future<List<int>> getBytes(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final Response<List<int>> response;
    try {
      response = await _dio.get<List<int>>(
        path,
        queryParameters: queryParameters,
        options: Options(responseType: ResponseType.bytes),
      );
    } on DioException catch (e) {
      // A refusal of a bytes request carries its JSON error as raw bytes:
      // decode it so the server's message reaches the user.
      final res = e.response;
      if (res != null && res.data is List<int>) {
        throw DioException(
          requestOptions: e.requestOptions,
          response: Response<dynamic>(
            requestOptions: res.requestOptions,
            statusCode: res.statusCode,
            statusMessage: res.statusMessage,
            headers: res.headers,
            data: _decodeErrorBytes(res.data as List<int>),
          ),
          type: DioExceptionType.badResponse,
          message: e.message,
        );
      }
      rethrow;
    }
    final status = response.statusCode ?? 0;
    final body = response.data;
    if (status < 200 || status >= 300 || body == null) {
      // A bytes request gets its JSON error envelope as raw bytes too —
      // decode it so the server's message (e.g. "No payslip for 11/2026")
      // reaches the user instead of a generic failure.
      throw DioException(
        requestOptions: response.requestOptions,
        response: Response<dynamic>(
          requestOptions: response.requestOptions,
          statusCode: response.statusCode,
          statusMessage: response.statusMessage,
          headers: response.headers,
          data: _decodeErrorBytes(body),
        ),
        type: DioExceptionType.badResponse,
        message: 'Request failed with status $status',
      );
    }
    return body;
  }

  static dynamic _decodeErrorBytes(List<int>? bytes) {
    if (bytes == null || bytes.isEmpty) return null;
    final text = utf8.decode(bytes, allowMalformed: true);
    try {
      return jsonDecode(text);
    } on FormatException {
      return text;
    }
  }

  Future<Map<String, dynamic>> uploadMultipart(
    String path, {
    required FormData formData,
    void Function(int sent, int total)? onProgress,
  }) async {
    final response = await _dio.uploadMultipart<dynamic>(
      path,
      formData: formData,
      onSendProgress: onProgress,
    );
    return _extractData(response);
  }

  // Requesting `Map<String, dynamic>` as Dio's response generic makes Dio
  // cast the decoded JSON body to that exact type internally â€” but on
  // Flutter Web, the JSON decoder (via the XHR path) produces untyped
  // maps at every level of the tree, including nested objects, and that
  // internal cast throws a TypeError instead of the intended DioException.
  // Requesting `dynamic` and recursively normalizing via `asStringKeyedMap`
  // (see `json_normalizer.dart`) fixes this for nested fields too, not
  // just the top-level body.
  Map<String, dynamic> _extractData(Response<dynamic> response) {
    final status = response.statusCode ?? 0;
    final rawBody = response.data;
    if (status < 200 || status >= 300 || rawBody == null) {
      throw DioException(
        requestOptions: response.requestOptions,
        response: response,
        type: DioExceptionType.badResponse,
        message: 'Request failed with status $status',
      );
    }
    final body = asStringKeyedMap(rawBody);
    if (body.containsKey('data') && body['data'] is Map) {
      return asStringKeyedMap(body['data']);
    }
    if (body.containsKey('data') && body['data'] is List) {
      return {'items': body['data']};
    }
    return body;
  }
}
