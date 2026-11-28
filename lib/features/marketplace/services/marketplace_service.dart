import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../data/marketplace_demo_data.dart';

class MarketplaceService {
  final supa.SupabaseClient? _client;

  MarketplaceService({supa.SupabaseClient? client})
    : _client = client ?? _resolveClient();

  static supa.SupabaseClient? _resolveClient() {
    try {
      return supa.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Mengambil daftar kategori produk dari Supabase (dengan fallback kategori standar).
  Future<List<String>> fetchCategories() async {
    final client = _client;
    if (client == null) {
      return MarketplaceDemoData.categories;
    }

    try {
      final response = await client
          .from('categories')
          .select('name')
          .eq('is_active', true)
          .order('name');

      final list = (response as List<dynamic>)
          .map((item) => item['name'] as String)
          .toList();

      if (list.isNotEmpty) {
        if (!list.contains('Semua')) {
          list.insert(0, 'Semua');
        }
        return list;
      }
    } catch (e) {
      debugPrint('Notice fetchCategories Supabase: $e');
    }

    return MarketplaceDemoData.categories;
  }

  /// Melengkapi nama toko dari `seller_profiles` tanpa mengandalkan FK join PostgREST.
  static Future<List<Map<String, dynamic>>> enrichStoreNames(
    supa.SupabaseClient client,
    List<Map<String, dynamic>> rawProducts,
  ) async {
    final sellerIds = rawProducts
        .map((p) => p['seller_id'] as String?)
        .where((id) => id != null && id.isNotEmpty)
        .cast<String>()
        .toSet()
        .toList();

    if (sellerIds.isEmpty) return rawProducts;

    try {
      final sellers = await client
          .from('seller_profiles')
          .select('user_id, store_name')
          .inFilter('user_id', sellerIds);

      final storeMap = <String, String>{};
      for (final s in (sellers as List<dynamic>)) {
        final uid = s['user_id'] as String?;
        final name = s['store_name'] as String?;
        if (uid != null && name != null && name.isNotEmpty) {
          storeMap[uid] = name;
        }
      }

      return rawProducts.map((p) {
        final sid = p['seller_id'] as String?;
        final storeName = sid != null ? storeMap[sid] : null;
        if (storeName != null) {
          return {...p, 'store_name': storeName};
        }
        return p;
      }).toList();
    } catch (e) {
      debugPrint('Notice enrichStoreNames: $e');
      return rawProducts;
    }
  }

  /// Mengambil katalog produk dengan filter kategori, pencarian, dan pengurutan.
  Future<List<ProductModel>> fetchProducts({
    String selectedCategory = 'Semua',
    String searchQuery = '',
    String sortBy = 'Terpopuler',
  }) async {
    final client = _client;
    List<ProductModel> results = [];

    if (client != null) {
      final response = await client
          .from('products')
          .select('*, categories(name)')
          .eq('is_published', true);

      final rawList = (response as List<dynamic>)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();

      final enriched = await enrichStoreNames(client, rawList);
      results = enriched.map((json) => ProductModel.fromJson(json)).toList();
    } else {
      // Fallback hanya saat mode offline / unit test tanpa Supabase
      results = List.of(MarketplaceDemoData.products);
    }

    // Filter Kategori
    if (selectedCategory != 'Semua') {
      results = results
          .where(
            (p) => p.category.toLowerCase() == selectedCategory.toLowerCase(),
          )
          .toList();
    }

    // Filter Pencarian
    final cleanQuery = searchQuery.trim().toLowerCase();
    if (cleanQuery.isNotEmpty) {
      results = results.where((p) {
        return p.name.toLowerCase().contains(cleanQuery) ||
            p.storeName.toLowerCase().contains(cleanQuery) ||
            p.category.toLowerCase().contains(cleanQuery);
      }).toList();
    }

    // Pengurutan (Sorting)
    switch (sortBy) {
      case 'Harga Termurah':
        results.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'Harga Tertinggi':
        results.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'Terpopuler':
      default:
        results.sort((a, b) {
          final cmpRating = b.rating.compareTo(a.rating);
          if (cmpRating != 0) return cmpRating;
          return b.reviewCount.compareTo(a.reviewCount);
        });
        break;
    }

    return results;
  }

  /// Mengambil detail satu produk berdasarkan ID.
  Future<ProductModel?> fetchProductById(String id) async {
    final client = _client;
    if (client != null) {
      try {
        final response = await client
            .from('products')
            .select('*, categories(name)')
            .eq('id', id)
            .maybeSingle();

        if (response != null) {
          final enriched = await enrichStoreNames(client, [
            Map<String, dynamic>.from(response),
          ]);
          return ProductModel.fromJson(enriched.first);
        }
      } catch (e) {
        debugPrint('Notice fetchProductById Supabase: $e');
      }
      return null;
    }

    // Fallback offline/test
    try {
      return MarketplaceDemoData.products.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }
}
