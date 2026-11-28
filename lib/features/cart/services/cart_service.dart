import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

import '../../marketplace/models/product_model.dart';
import '../models/cart_item_model.dart';

class CartService {
  static final CartService _instance = CartService._internal();
  factory CartService({supa.SupabaseClient? client}) {
    if (client != null) {
      _instance._client = client;
    }
    return _instance;
  }

  CartService._internal() {
    _client = _resolveClient();
  }

  supa.SupabaseClient? _client;

  static supa.SupabaseClient? _resolveClient() {
    try {
      return supa.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Memisahkan keranjang pengunjung (null) dan keranjang pengguna yang login (userId)
  /// agar data keranjang tidak tercampur saat login atau logout.
  final List<CartItemModel> _guestItems = [];
  final List<CartItemModel> _userItems = [];
  String? _activeUserId;

  final ValueNotifier<int> cartCountNotifier = ValueNotifier<int>(0);

  List<CartItemModel> get _currentItems =>
      _activeUserId != null && _activeUserId!.isNotEmpty
      ? _userItems
      : _guestItems;

  List<CartItemModel> get items => List.unmodifiable(_currentItems);

  int get totalAmount =>
      _currentItems.fold<int>(0, (sum, item) => sum + item.subtotal);

  String get formattedTotalAmount {
    final str = totalAmount.toString();
    final buffer = StringBuffer('Rp ');
    final len = str.length;
    for (int i = 0; i < len; i++) {
      if (i > 0 && (len - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(str[i]);
    }
    return buffer.toString();
  }

  void _updateNotifier() {
    final totalCount = _currentItems.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );
    cartCountNotifier.value = totalCount;
  }

  /// Dipanggil saat status autentikasi berubah (login/logout) agar keranjang
  /// pengunjung dan keranjang akun tidak pernah saling terbaca.
  Future<void> syncWithAuth(String? userId) async {
    final normalized = (userId != null && userId.isNotEmpty) ? userId : null;
    if (_activeUserId != normalized) {
      _activeUserId = normalized;
      if (normalized == null) {
        _userItems.clear();
        _updateNotifier();
        return;
      }
    }
    await fetchCart(normalized);
  }

  /// Mengambil keranjang dari database Supabase untuk pengguna login,
  /// atau mengembalikan keranjang lokal terpisah bila belum login.
  Future<List<CartItemModel>> fetchCart(String? userId) async {
    final normalized = (userId != null && userId.isNotEmpty) ? userId : null;
    _activeUserId = normalized;

    if (normalized == null) {
      _userItems.clear();
      _updateNotifier();
      return items;
    }

    final client = _client;
    if (client != null) {
      try {
        final response = await client
            .from('cart_items')
            .select('*, products(*, categories(name))')
            .eq('user_id', normalized)
            .order('created_at', ascending: false);

        final list = response as List<dynamic>;
        _userItems.clear();
        for (final item in list) {
          _userItems.add(CartItemModel.fromJson(item as Map<String, dynamic>));
        }
        _updateNotifier();
        return items;
      } catch (e) {
        debugPrint('Notice fetchCart Supabase: $e');
      }
    }

    _updateNotifier();
    return items;
  }

  /// Menambah produk ke keranjang (terisolasi antara tamu & pengguna login).
  Future<void> addToCart(
    String? userId,
    ProductModel product, {
    int quantity = 1,
  }) async {
    final normalized = (userId != null && userId.isNotEmpty) ? userId : null;
    _activeUserId = normalized;
    final targetList = normalized != null ? _userItems : _guestItems;

    final existingIndex = targetList.indexWhere(
      (item) => item.productId == product.id,
    );

    if (existingIndex >= 0) {
      final current = targetList[existingIndex];
      final newQuantity = (current.quantity + quantity).clamp(1, product.stock);
      targetList[existingIndex] = current.copyWith(
        quantity: newQuantity,
        product: product,
      );
    } else {
      final initialQuantity = quantity.clamp(
        1,
        product.stock > 0 ? product.stock : 1,
      );
      targetList.add(
        CartItemModel(
          id: 'cart_${DateTime.now().millisecondsSinceEpoch}_${product.id}',
          userId: normalized ?? '',
          productId: product.id,
          quantity: initialQuantity,
          product: product,
        ),
      );
    }

    _updateNotifier();

    final client = _client;
    if (client != null && normalized != null) {
      try {
        final item = targetList.firstWhere((it) => it.productId == product.id);
        await client.from('cart_items').upsert({
          'user_id': normalized,
          'product_id': product.id,
          'quantity': item.quantity,
          'updated_at': DateTime.now().toIso8601String(),
        }, onConflict: 'user_id,product_id');
      } catch (e) {
        debugPrint('Notice addToCart Supabase: $e');
      }
    }
  }

  /// Memperbarui kuantitas produk tertentu.
  Future<void> updateQuantity(
    String? userId,
    String productId,
    int quantity,
  ) async {
    final normalized = (userId != null && userId.isNotEmpty) ? userId : null;
    _activeUserId = normalized;
    final targetList = normalized != null ? _userItems : _guestItems;

    final index = targetList.indexWhere((item) => item.productId == productId);
    if (index < 0) return;

    if (quantity <= 0) {
      await removeFromCart(normalized, productId);
      return;
    }

    final current = targetList[index];
    final validQuantity = quantity.clamp(1, current.product.stock);
    targetList[index] = current.copyWith(quantity: validQuantity);
    _updateNotifier();

    final client = _client;
    if (client != null && normalized != null) {
      try {
        await client
            .from('cart_items')
            .update({
              'quantity': validQuantity,
              'updated_at': DateTime.now().toIso8601String(),
            })
            .eq('user_id', normalized)
            .eq('product_id', productId);
      } catch (e) {
        debugPrint('Notice updateQuantity Supabase: $e');
      }
    }
  }

  /// Menghapus produk dari keranjang.
  Future<void> removeFromCart(String? userId, String productId) async {
    final normalized = (userId != null && userId.isNotEmpty) ? userId : null;
    _activeUserId = normalized;
    final targetList = normalized != null ? _userItems : _guestItems;

    targetList.removeWhere((item) => item.productId == productId);
    _updateNotifier();

    final client = _client;
    if (client != null && normalized != null) {
      try {
        await client
            .from('cart_items')
            .delete()
            .eq('user_id', normalized)
            .eq('product_id', productId);
      } catch (e) {
        debugPrint('Notice removeFromCart Supabase: $e');
      }
    }
  }

  /// Mengosongkan keranjang aktif.
  Future<void> clearCart(String? userId) async {
    final normalized = (userId != null && userId.isNotEmpty) ? userId : null;
    _activeUserId = normalized;
    final targetList = normalized != null ? _userItems : _guestItems;

    targetList.clear();
    _updateNotifier();

    final client = _client;
    if (client != null && normalized != null) {
      try {
        await client.from('cart_items').delete().eq('user_id', normalized);
      } catch (e) {
        debugPrint('Notice clearCart Supabase: $e');
      }
    }
  }
}
