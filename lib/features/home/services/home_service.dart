import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../../marketplace/models/product_model.dart';
import '../../marketplace/services/marketplace_service.dart';

class WeatherInfo {
  final String temperatureText;
  final String conditionText;
  final String locationName;
  final int? weatherCode;
  final bool isAvailable;

  const WeatherInfo({
    required this.temperatureText,
    required this.conditionText,
    required this.locationName,
    this.weatherCode,
    this.isAvailable = true,
  });

  const WeatherInfo.unavailable()
    : temperatureText = '--',
      conditionText = 'Cuaca tidak tersedia',
      locationName = '',
      weatherCode = null,
      isAvailable = false;
}

class DailyCareTipModel {
  final String id;
  final String title;
  final String content;
  final String category;

  const DailyCareTipModel({
    required this.id,
    required this.title,
    required this.content,
    required this.category,
  });

  factory DailyCareTipModel.fromJson(Map<String, dynamic> json) {
    return DailyCareTipModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Tips Perawatan Hari Ini',
      content: json['content'] as String? ?? '',
      category: json['category'] as String? ?? 'umum',
    );
  }
}

class HomeService {
  final supa.SupabaseClient? _client;

  HomeService({supa.SupabaseClient? client})
    : _client = client ?? _resolveClient();

  static supa.SupabaseClient? _resolveClient() {
    try {
      return supa.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Mengambil produk rekomendasi langsung dari tabel `products` Supabase
  /// (tanpa fallback ke data demo palsu).
  Future<List<ProductModel>> fetchRecommendedProducts({int limit = 6}) async {
    final client = _client;
    if (client == null) {
      throw Exception('Supabase belum terhubung.');
    }

    final response = await client
        .from('products')
        .select('*, categories(name)')
        .eq('is_published', true)
        .gt('stock', 0)
        .order('rating', ascending: false)
        .order('review_count', ascending: false)
        .limit(limit);

    final rawList = (response as List<dynamic>)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
    final enriched = await MarketplaceService.enrichStoreNames(client, rawList);

    return enriched.map((json) => ProductModel.fromJson(json)).toList();
  }

  /// Mengambil tips harian nyata dari tabel `daily_care_tips` Supabase.
  Future<DailyCareTipModel?> fetchDailyCareTip() async {
    final client = _client;
    if (client == null) return null;

    try {
      final response = await client
          .from('daily_care_tips')
          .select()
          .eq('is_active', true)
          .order('created_at', ascending: true);

      final list = (response as List<dynamic>)
          .map(
            (json) => DailyCareTipModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();

      if (list.isEmpty) return null;

      // Pilih tips berdasarkan hari dalam setahun agar berganti setiap hari
      final now = DateTime.now();
      final dayOfYear = now.difference(DateTime(now.year, 1, 1)).inDays;
      return list[dayOfYear % list.length];
    } catch (e) {
      debugPrint('Notice fetchDailyCareTip: $e');
      return null;
    }
  }

  /// Mengambil kota dari alamat utama pengguna (jika ada) untuk cuaca lokal.
  Future<String?> fetchUserDefaultCity(String userId) async {
    final client = _client;
    if (client == null || userId.isEmpty) return null;

    try {
      final response = await client
          .from('addresses')
          .select('city')
          .eq('user_id', userId)
          .order('is_default', ascending: false)
          .limit(1)
          .maybeSingle();

      return response?['city'] as String?;
    } catch (e) {
      debugPrint('Notice fetchUserDefaultCity: $e');
      return null;
    }
  }

  /// Mengambil informasi cuaca nyata menggunakan Open-Meteo API (HTTPS, gratis, tanpa API key).
  /// Mengembalikan `WeatherInfo.unavailable()` jika jaringan tidak tersedia.
  Future<WeatherInfo> fetchCurrentWeather({String? cityName}) async {
    final httpClient = HttpClient()
      ..connectionTimeout = const Duration(seconds: 5);

    try {
      double lat = -6.2088;
      double lon = 106.8456;
      String resolvedLocation = 'Jakarta';

      if (cityName != null && cityName.trim().isNotEmpty) {
        final geoUri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
          'name': cityName.trim(),
          'count': '1',
          'language': 'id',
          'format': 'json',
        });
        final geoReq = await httpClient.getUrl(geoUri);
        final geoRes = await geoReq.close().timeout(const Duration(seconds: 5));
        if (geoRes.statusCode == 200) {
          final geoBody = await geoRes.transform(utf8.decoder).join();
          final geoJson = jsonDecode(geoBody) as Map<String, dynamic>;
          final results = geoJson['results'] as List<dynamic>?;
          if (results != null && results.isNotEmpty) {
            final first = results.first as Map<String, dynamic>;
            lat = (first['latitude'] as num?)?.toDouble() ?? lat;
            lon = (first['longitude'] as num?)?.toDouble() ?? lon;
            resolvedLocation = (first['name'] as String?) ?? cityName.trim();
          }
        }
      }

      final weatherUri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': lat.toString(),
        'longitude': lon.toString(),
        'current': 'temperature_2m,weather_code',
        'timezone': 'Asia/Jakarta',
      });

      final req = await httpClient.getUrl(weatherUri);
      final res = await req.close().timeout(const Duration(seconds: 5));

      if (res.statusCode != 200) {
        return const WeatherInfo.unavailable();
      }

      final body = await res.transform(utf8.decoder).join();
      final json = jsonDecode(body) as Map<String, dynamic>;
      final current = json['current'] as Map<String, dynamic>?;
      if (current == null) {
        return const WeatherInfo.unavailable();
      }

      final temp = (current['temperature_2m'] as num?)?.round();
      final code = (current['weather_code'] as num?)?.toInt();

      if (temp == null) {
        return const WeatherInfo.unavailable();
      }

      return WeatherInfo(
        temperatureText: '$temp°C',
        conditionText: mapWmoWeatherCode(code),
        locationName: resolvedLocation,
        weatherCode: code,
        isAvailable: true,
      );
    } catch (e) {
      debugPrint('Notice fetchCurrentWeather: $e');
      return const WeatherInfo.unavailable();
    } finally {
      httpClient.close(force: true);
    }
  }

  static String mapWmoWeatherCode(int? code) {
    if (code == null) return 'Berawan';
    if (code == 0) return 'Cerah';
    if (code == 1 || code == 2) return 'Cerah Berawan';
    if (code == 3) return 'Berawan';
    if (code == 45 || code == 48) return 'Berkabut';
    if (code >= 51 && code <= 57) return 'Gerimis';
    if (code >= 61 && code <= 67) return 'Hujan';
    if (code >= 80 && code <= 82) return 'Hujan Deras';
    if (code >= 95) return 'Badai Petir';
    return 'Berawan';
  }
}
