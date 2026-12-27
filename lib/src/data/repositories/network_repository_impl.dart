import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';

import '../../domain/repositories/network_repository.dart';

class NetworkRepositoryImpl implements NetworkRepository {
  static const Duration PING_TIMEOUT = Duration(seconds: 10);

  final Uri _healthUrl;
  final HttpClient _client = HttpClient()..connectionTimeout = PING_TIMEOUT;

  NetworkRepositoryImpl(String baseUrl) : _healthUrl = Uri.parse('$baseUrl/health');

  static Future<bool> checkConnected() async => _isConnected(await Connectivity().checkConnectivity());

  @override
  Stream<bool> get connectivity async* {
    yield await checkConnected();
    yield* Connectivity().onConnectivityChanged.map(_isConnected);
  }

  @override
  Future<Duration?> ping() async {
    final stopwatch = Stopwatch()..start();
    try {
      final request = await _client.getUrl(_healthUrl);
      final response = await request.close().timeout(PING_TIMEOUT);
      await response.drain<void>();
      return response.statusCode == HttpStatus.ok ? stopwatch.elapsed : null;
    } on IOException {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  static bool _isConnected(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);
}
