import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:skulhub/models/user/user_model.dart';

class ApiService {
  static Future<void> syncUserToMySQL(UserModel user) async {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'http://193.194.66.120', // Switch to HTTPS if server supports it
        connectTimeout: Duration(seconds: 30),
        receiveTimeout: Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        followRedirects: true,
        validateStatus: (status) => true,
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          print('Request: ${options.method} ${options.uri}');
          print('Headers: ${options.headers}');
          print('Data: ${options.data}');
          handler.next(options);
        },
        onResponse: (response, handler) {
          print('Response: ${response.statusCode} ${response.data}');
          handler.next(response);
        },
        onError: (DioException e, handler) {
          print('Error: ${e.message}');
          print('Response: ${e.response?.data}');
          print('Status: ${e.response?.statusCode}');
          if (e.type == DioExceptionType.connectionTimeout) {
            print('Connection timeout: Check CORS or server availability.');
          }
          handler.next(e);
        },
      ),
    );

    try {
      print('Sending request to: /api/user/create');
      final payload = {
        "id": "user1234s",
        "image": "https://example.com/image.jpg",
        "joinedAt": 1697059200000,
        "name": "John Doe",
        "gender": "male",
        "lastActivity": 1697059200000,
        "birthdate": 1697059200000,
        "email": "john@example.com",
        "phone": "+1234567890",
        "regId": "reg123",
        "teacherCode": "TC123",
        "role": "student",
        "online": true,
        "occupation": "Student",
        "description": "A student user",
        "address": "123 Main St",
        "status": "active",
        "fatherDetail": {"name": "John Sr", "phone": "+1234567891"},
        "motherDetail": {"name": "Jane Doe", "phone": "+1234567892"},
        "guardianDetail": {"name": "Guardian", "phone": "+1234567893"},
      };
      print('Request Payload: $payload');
      final response = await dio.post('/api/user/create', data: payload);

      print('Response status: ${response.statusCode}');
      print('Response headers: ${response.headers}');
      print('Response data: ${response.data}');

      if (response.statusCode != 201) {
        throw DioException(
          requestOptions: response.requestOptions,
          response: response,
          error: 'Failed to sync user: ${response.data} (Status: ${response.statusCode})',
        );
      }
      print('Sync successful: ${response.data}');
    } catch (e, stackTrace) {
      print('Error syncing user: $e');
      print('Stack trace: $stackTrace');
      if (e is DioException) {
        print('Dio error details: ${e.response?.data}');
        print('Dio error status: ${e.response?.statusCode}');
      }
      rethrow;
    } finally {
      dio.close();
    }
  }
}
