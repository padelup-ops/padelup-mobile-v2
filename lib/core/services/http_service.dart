import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import '../constants/app_messages.dart';
import 'storage_service.dart';

class HttpService {
  static Future<Map<String, dynamic>> _parseResponse(http.Response response) async {
    try {
      return json.decode(response.body);
    } catch (e) {
      if (response.body.isEmpty) {
        return {};
      }
      print('================ HTTP RESPONSE PARSE ERROR ================');
      print('Request: ${response.request?.method} ${response.request?.url}');
      print('Status Code: ${response.statusCode}');
      print('Error parsing JSON: $e');
      print('Response Body:');
      print(response.body);
      print('===========================================================');
      return {
        'error': response.statusCode >= 500
            ? AppMessages.serverUnavailable
            : AppMessages.invalidServerResponse,
      };
    }
  }

  static Future<Map<String, dynamic>> _handleUnauthorized(
    http.Response response, {
    required bool hadToken,
  }) async {
    await StorageService.clearUserData();
    final error = await _parseResponse(response);
    final serverMessage = hadToken
        ? AppMessages.sessionExpired
        : (error['detail'] ?? error['error'] ?? error['message'] ?? AppMessages.genericError);
    print('================ 401 UNAUTHORIZED ================');
    print('Request: ${response.request?.method} ${response.request?.url}');
    print('Server Message: $serverMessage');
    print('==================================================');
    return {'error': serverMessage};
  }

  static Uri _buildUri(String endpoint, {Map<String, String>? queryParams}) {
    String base = ApiConfig.baseUrl;
    if (base.endsWith('/') && endpoint.startsWith('/')) {
      base = base.substring(0, base.length - 1);
    } else if (!base.endsWith('/') && !endpoint.startsWith('/')) {
      base = '$base/';
    }
    final uri = Uri.parse('$base$endpoint');
    if (queryParams != null) {
      return uri.replace(queryParameters: queryParams);
    }
    return uri;
  }

  static String _extractErrorMessage(dynamic errorData) {
    if (errorData is String) {
      return errorData;
    }
    if (errorData is Map) {
      if (errorData.containsKey('error') && errorData['error'] != null) {
        return _extractErrorMessage(errorData['error']);
      }
      if (errorData.containsKey('detail') && errorData['detail'] != null) {
        return _extractErrorMessage(errorData['detail']);
      }
      if (errorData.containsKey('message') && errorData['message'] != null) {
        return _extractErrorMessage(errorData['message']);
      }
      if (errorData.containsKey('non_field_errors') && errorData['non_field_errors'] != null) {
        return _extractErrorMessage(errorData['non_field_errors']);
      }
      if (errorData.isNotEmpty) {
        final messages = <String>[];
        errorData.forEach((key, value) {
          final cleanVal = _extractErrorMessage(value);
          if (key != 'error' && key != 'detail' && key != 'message') {
            messages.add('$cleanVal');
          } else {
            messages.add(cleanVal);
          }
        });
        return messages.join('\n');
      }
    }
    if (errorData is List && errorData.isNotEmpty) {
      return errorData.map((item) => _extractErrorMessage(item)).join('\n');
    }
    return errorData?.toString() ?? AppMessages.genericError;
  }

  static Future<Map<String, dynamic>> get(
    String endpoint, {
    Map<String, String>? queryParams,
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null) {
          return {'error': AppMessages.loginRequired};
        }
      }

      final uri = _buildUri(endpoint, queryParams: queryParams);

      final response = await http.get(
        uri,
        headers: ApiConfig.authHeaders(token),
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        return await _handleUnauthorized(response, hadToken: token != null);
      } else {
        final error = await _parseResponse(response);
        return {'error': _extractErrorMessage(error)};
      }
    } on SocketException {
      return {'error': AppMessages.noInternet};
    } on TimeoutException {
      return {'error': AppMessages.timeout};
    } catch (e) {
      return {'error': AppMessages.fromException(e)};
    }
  }

  static Future<Map<String, dynamic>> post(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null && !endpoint.contains('/auth/')) {
          return {'error': AppMessages.loginRequired};
        }
      }

      final uri = _buildUri(endpoint);
      final response = await http.post(
        uri,
        headers: ApiConfig.authHeaders(token),
        body: body != null ? json.encode(body) : null,
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        return await _handleUnauthorized(response, hadToken: token != null);
      } else {
        final error = await _parseResponse(response);
        return {'error': _extractErrorMessage(error)};
      }
    } on SocketException {
      return {'error': AppMessages.noInternet};
    } on TimeoutException {
      return {'error': AppMessages.timeout};
    } catch (e) {
      return {'error': AppMessages.fromException(e)};
    }
  }

  static Future<Map<String, dynamic>> put(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null) {
          return {'error': AppMessages.loginRequired};
        }
      }

      final uri = _buildUri(endpoint);
      final response = await http.put(
        uri,
        headers: ApiConfig.authHeaders(token),
        body: body != null ? json.encode(body) : null,
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        return await _handleUnauthorized(response, hadToken: token != null);
      } else {
        final error = await _parseResponse(response);
        return {'error': _extractErrorMessage(error)};
      }
    } on SocketException {
      return {'error': AppMessages.noInternet};
    } on TimeoutException {
      return {'error': AppMessages.timeout};
    } catch (e) {
      return {'error': AppMessages.fromException(e)};
    }
  }

  static Future<Map<String, dynamic>> delete(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null) {
          return {'error': AppMessages.loginRequired};
        }
      }

      final uri = _buildUri(endpoint);
      final response = await http.delete(
        uri,
        headers: ApiConfig.authHeaders(token),
        body: body != null ? json.encode(body) : null,
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200 || response.statusCode == 204) {
        if (response.body.isEmpty) {
          return {'success': true};
        }
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        return await _handleUnauthorized(response, hadToken: token != null);
      } else {
        final error = await _parseResponse(response);
        return {'error': _extractErrorMessage(error)};
      }
    } on SocketException {
      return {'error': AppMessages.noInternet};
    } on TimeoutException {
      return {'error': AppMessages.timeout};
    } catch (e) {
      return {'error': AppMessages.fromException(e)};
    }
  }

  // Post with multipart/form-data for file uploads
  static Future<Map<String, dynamic>> postMultipart(
    String endpoint, {
    Map<String, dynamic>? body,
    String? filePath,
    String? fileFieldName = 'file',
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null && !endpoint.contains('/auth/')) {
          return {'error': AppMessages.loginRequired};
        }
      }

      final uri = _buildUri(endpoint);
      final request = http.MultipartRequest('POST', uri);

      // Add headers
      request.headers.addAll(ApiConfig.clientHeaders);
      if (token != null) {
        request.headers['Authorization'] = 'Token $token';
      }

      // Add body fields
      if (body != null) {
        body.forEach((key, value) {
          request.fields[key] = value.toString();
        });
      }

      // Add file if provided
      if (filePath != null && filePath.isNotEmpty) {
        final file = File(filePath);
        if (await file.exists()) {
          request.files.add(
            await http.MultipartFile.fromPath(
              fileFieldName!,
              filePath,
            ),
          );
        }
      }

      final streamedResponse = await request.send().timeout(ApiConfig.timeout);
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        return await _handleUnauthorized(response, hadToken: token != null);
      } else {
        final error = await _parseResponse(response);
        return {'error': _extractErrorMessage(error)};
      }
    } on SocketException {
      return {'error': AppMessages.noInternet};
    } on TimeoutException {
      return {'error': AppMessages.timeout};
    } catch (e) {
      return {'error': AppMessages.fromException(e)};
    }
  }

  // PUT with multipart/form-data for file uploads
  static Future<Map<String, dynamic>> putMultipart(
    String endpoint, {
    Map<String, dynamic>? body,
    String? filePath,
    String? fileFieldName = 'file',
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null) {
          return {'error': AppMessages.loginRequired};
        }
      }

      final uri = _buildUri(endpoint);
      final request = http.MultipartRequest('PUT', uri);

      // Add headers
      request.headers.addAll(ApiConfig.clientHeaders);
      if (token != null) {
        request.headers['Authorization'] = 'Token $token';
      }

      // Add body fields
      if (body != null) {
        body.forEach((key, value) {
          request.fields[key] = value.toString();
        });
      }

      // Add file if provided
      if (filePath != null && filePath.isNotEmpty) {
        final file = File(filePath);
        if (await file.exists()) {
          request.files.add(
            await http.MultipartFile.fromPath(
              fileFieldName!,
              filePath,
            ),
          );
        }
      }

      final streamedResponse = await request.send().timeout(ApiConfig.timeout);
      final response = await http.Response.fromStream(streamedResponse);

      if (response.statusCode == 200) {
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        return await _handleUnauthorized(response, hadToken: token != null);
      } else {
        final error = await _parseResponse(response);
        return {'error': _extractErrorMessage(error)};
      }
    } on SocketException {
      return {'error': AppMessages.noInternet};
    } on TimeoutException {
      return {'error': AppMessages.timeout};
    } catch (e) {
      return {'error': AppMessages.fromException(e)};
    }
  }

  // Get list data (handles both list responses and paginated responses)
  static Future<List<dynamic>> getList(
    String endpoint, {
    Map<String, String>? queryParams,
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null) {
          return [];
        }
      }

      final uri = _buildUri(endpoint, queryParams: queryParams);

      final response = await http.get(
        uri,
        headers: ApiConfig.authHeaders(token),
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        // Check if it's a paginated response
        if (data is Map && data.containsKey('results')) {
          return data['results'] as List;
        }
        // Direct list response
        if (data is List) {
          return data;
        }
        return [];
      } else if (response.statusCode == 401) {
        await _handleUnauthorized(response, hadToken: token != null);
        return [];
      } else {
        return [];
      }
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }
}