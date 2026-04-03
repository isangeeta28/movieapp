import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config.dart';

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient();
  ref.onDispose(client.dispose);
  return client;
});

void _apiDebugPrint(Object? object) {
  if (!kDebugMode) return;
  final text = object.toString();
  const width = 1200;
  for (var i = 0; i < text.length; i += width) {
    final end = (i + width > text.length) ? text.length : i + width;
    debugPrint(text.substring(i, end));
  }
}

class ApiClient {
  ApiClient()
      : dio = Dio(BaseOptions(connectTimeout: const Duration(seconds: 15), receiveTimeout: const Duration(seconds: 15))) {
    dio.interceptors.add(
      LogInterceptor(
        request: true,
        requestHeader: true,
        requestBody: true,
        responseHeader: false,
        responseBody: true,
        error: true,
        logPrint: _apiDebugPrint,
      ),
    );
    dio.interceptors.add(_FailureSimulationInterceptor());
  }

  final Dio dio;
  final _reconnectingController = StreamController<bool>.broadcast();

  Stream<bool> get reconnectingStream => _reconnectingController.stream;

  Future<Response<dynamic>> getWithRetry(
    String url, {
    Map<String, dynamic>? queryParameters,
    Options? options,
    int maxAttempts = 5,
  }) async {
    int attempt = 0;
    while (true) {
      try {
        if (attempt > 0) _reconnectingController.add(true);
        final response = await dio.get(url, queryParameters: queryParameters, options: options);
        _reconnectingController.add(false);
        return response;
      } on DioException catch (e) {
        attempt++;
        final statusCode = e.response?.statusCode;
        final retriable = e.type == DioExceptionType.connectionError || (statusCode != null && statusCode >= 500);
        if (!retriable || attempt >= maxAttempts) {
          _reconnectingController.add(false);
          rethrow;
        }
        final delayMs = 500 * (1 << (attempt - 1));
        await Future<void>.delayed(Duration(milliseconds: delayMs));
      }
    }
  }

  void dispose() {
    _reconnectingController.close();
    dio.close();
  }
}

class _FailureSimulationInterceptor extends Interceptor {
  final _random = Random();

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final isGet = options.method.toUpperCase() == 'GET';
    if (isGet && _random.nextDouble() < 0.30) {
      if (_random.nextBool()) {
        handler.reject(DioException(
          requestOptions: options,
          type: DioExceptionType.connectionError,
          error: const SocketException('Simulated network drop'),
        ));
      } else {
        handler.reject(DioException(
          requestOptions: options,
          response: Response(requestOptions: options, statusCode: 500, data: {'error': 'Simulated 500'}),
          type: DioExceptionType.badResponse,
        ));
      }
      return;
    }
    handler.next(options);
  }
}

Options reqresOptions() {
  final key = reqresApiKey.trim();
  if (key.isEmpty) return Options();
  return Options(headers: {'x-api-key': key});
}
