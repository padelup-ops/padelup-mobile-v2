import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'storage_service.dart';

class HttpService {
  static Future<Map<String, dynamic>> _parseResponse(http.Response response) async {
    try {
      return json.decode(response.body);
    } catch (e) {
      if (response.body.isEmpty) {
        return {};
      }
      return {'error': 'Invalid response format'};
    }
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
          return {'error': 'Authentication required'};
        }
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint')
          .replace(queryParameters: queryParams);

      final response = await http.get(
        uri,
        headers: ApiConfig.authHeaders(token),
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        // Token expired or invalid
        await StorageService.clearUserData();
        return {'error': 'Session expired. Please login again.'};
      } else {
        final error = await _parseResponse(response);
        return {'error': error['detail'] ?? 'Request failed'};
      }
    } on SocketException {
      return {'error': 'No internet connection'};
    } on TimeoutException {
      return {'error': 'Request timed out'};
    } catch (e) {
      return {'error': 'An unexpected error occurred: $e'};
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
          return {'error': 'Authentication required'};
        }
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final response = await http.post(
        uri,
        headers: ApiConfig.authHeaders(token),
        body: body != null ? json.encode(body) : null,
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200 || response.statusCode == 201) {
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        await StorageService.clearUserData();
        return {'error': 'Session expired. Please login again.'};
      } else {
        final error = await _parseResponse(response);
        return {'error': error['detail'] ?? error.toString()};
      }
    } on SocketException {
      return {'error': 'No internet connection'};
    } on TimeoutException {
      return {'error': 'Request timed out'};
    } catch (e) {
      return {'error': 'An unexpected error occurred: $e'};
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
          return {'error': 'Authentication required'};
        }
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final response = await http.put(
        uri,
        headers: ApiConfig.authHeaders(token),
        body: body != null ? json.encode(body) : null,
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200) {
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        await StorageService.clearUserData();
        return {'error': 'Session expired. Please login again.'};
      } else {
        final error = await _parseResponse(response);
        return {'error': error['detail'] ?? 'Request failed'};
      }
    } on SocketException {
      return {'error': 'No internet connection'};
    } on TimeoutException {
      return {'error': 'Request timed out'};
    } catch (e) {
      return {'error': 'An unexpected error occurred: $e'};
    }
  }

  static Future<Map<String, dynamic>> delete(
    String endpoint, {
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null) {
          return {'error': 'Authentication required'};
        }
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final response = await http.delete(
        uri,
        headers: ApiConfig.authHeaders(token),
      ).timeout(ApiConfig.timeout);

      if (response.statusCode == 200 || response.statusCode == 204) {
        if (response.body.isEmpty) {
          return {'success': true};
        }
        return await _parseResponse(response);
      } else if (response.statusCode == 401) {
        await StorageService.clearUserData();
        return {'error': 'Session expired. Please login again.'};
      } else {
        final error = await _parseResponse(response);
        return {'error': error['detail'] ?? 'Request failed'};
      }
    } on SocketException {
      return {'error': 'No internet connection'};
    } on TimeoutException {
      return {'error': 'Request timed out'};
    } catch (e) {
      return {'error': 'An unexpected error occurred: $e'};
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
          return {'error': 'Authentication required'};
        }
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final request = http.MultipartRequest('POST', uri);

      // Add headers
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
        await StorageService.clearUserData();
        return {'error': 'Session expired. Please login again.'};
      } else {
        final error = await _parseResponse(response);
        return {'error': error['detail'] ?? error.toString()};
      }
    } on SocketException {
      return {'error': 'No internet connection'};
    } on TimeoutException {
      return {'error': 'Request timed out'};
    } catch (e) {
      return {'error': 'An unexpected error occurred: $e'};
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
          return {'error': 'Authentication required'};
        }
      }

      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final request = http.MultipartRequest('PUT', uri);

      // Add headers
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
        await StorageService.clearUserData();
        return {'error': 'Session expired. Please login again.'};
      } else {
        final error = await _parseResponse(response);
        return {'error': error['detail'] ?? error.toString()};
      }
    } on SocketException {
      return {'error': 'No internet connection'};
    } on TimeoutException {
      return {'error': 'Request timed out'};
    } catch (e) {
      return {'error': 'An unexpected error occurred: $e'};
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

      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint')
          .replace(queryParameters: queryParams);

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
        await StorageService.clearUserData();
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
  // ignore: override_on_non_overriding_member  
  static Future<Map<String, dynamic>> patch(
    String endpoint, {
    Map<String, dynamic>? body,
    bool requireAuth = true,
  }) async {
    try {
      String? token;
      if (requireAuth) {
        token = await StorageService.getToken();
        if (token == null) return {'error': 'Authentication required'};
      }
      final uri = Uri.parse('${ApiConfig.baseUrl}$endpoint');
      final response = await http.patch(
        uri,
        headers: ApiConfig.authHeaders(token),
        body: body != null ? json.encode(body) : null,
      ).timeout(ApiConfig.timeout);
      if (response.statusCode == 200) return await _parseResponse(response);
      if (response.statusCode == 401) {
        await StorageService.clearUserData();
        return {'error': 'Session expired'};
      }
      final error = await _parseResponse(response);
      return {'error': error['detail'] ?? 'Request failed'};
    } on SocketException {
      return {'error': 'No internet connection'};
    } on TimeoutException {
      return {'error': 'Request timed out'};
    } catch (e) {
      return {'error': e.toString()};
    }
  }
