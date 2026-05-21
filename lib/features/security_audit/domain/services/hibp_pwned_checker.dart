import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:sifre_yoneticisi/core/constants/app_constants.dart';

/// HIBP k-Anonymity ile breach kontrolü.
/// Şifre HİÇ gönderilmez — sadece SHA-1'in ilk 5 hex karakteri sorgulanır.
class HibpPwnedChecker {
  final Dio _dio;

  HibpPwnedChecker({Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              baseUrl: AppConstants.hibpBaseUrl,
              connectTimeout: const Duration(seconds: 5),
              receiveTimeout: const Duration(seconds: 5),
            ));

  /// Şifrenin kaç sızıntıda göründüğünü döndürür. 0 = güvenli.
  Future<int> checkPassword(String password) async {
    try {
      final sha1Hash = sha1.convert(utf8.encode(password)).toString().toUpperCase();
      final prefix = sha1Hash.substring(0, 5);
      final suffix = sha1Hash.substring(5);

      final response = await _dio.get('/range/$prefix');
      
      if (response.statusCode == 200) {
        final lines = (response.data as String).split('\n');
        for (final line in lines) {
          final parts = line.trim().split(':');
          if (parts.length == 2 && parts[0] == suffix) {
            return int.tryParse(parts[1]) ?? 0;
          }
        }
      }
      return 0;
    } catch (_) {
      return -1; // Ağ hatası
    }
  }
}
