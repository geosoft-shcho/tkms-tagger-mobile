import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

import '../../domain/repositories/network_repository.dart';

class NetworkRepositoryImpl implements NetworkRepository {
  static const Duration PING_TIMEOUT = Duration(seconds: 10);

  final Uri _healthUrl;
  final http.Client _client = http.Client();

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
      final response = await _client.get(_healthUrl).timeout(PING_TIMEOUT);
      return response.statusCode == 200 ? stopwatch.elapsed : null;
    } on http.ClientException {
      return null;
    } on TimeoutException {
      return null;
    }
  }

  static bool _isConnected(List<ConnectivityResult> results) =>
      results.any((result) => result != ConnectivityResult.none);
}
