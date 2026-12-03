import 'package:daunku_app/core/errors/app_exception.dart';
import 'package:daunku_app/features/cart/services/cart_service.dart';
import 'package:daunku_app/features/checkout/services/address_service.dart';
import 'package:daunku_app/features/diagnosis/diagnosis_screen.dart';
import 'package:daunku_app/features/home/screens/home_screen.dart';
import 'package:daunku_app/features/home/services/home_service.dart';
import 'package:daunku_app/features/home/widgets/home_quota_card.dart';
import 'package:daunku_app/features/marketplace/data/marketplace_demo_data.dart';
import 'package:daunku_app/features/notifications/models/notification_models.dart';
import 'package:daunku_app/features/notifications/screens/add_edit_reminder_screen.dart';
import 'package:daunku_app/features/notifications/screens/notifications_screen.dart';
import 'package:daunku_app/features/notifications/services/notification_service.dart';
import 'package:daunku_app/features/orders/models/order_model.dart';
import 'package:daunku_app/features/orders/screens/order_detail_screen.dart';
import 'package:daunku_app/features/payment/models/payment_model.dart';
import 'package:daunku_app/features/payment/screens/payment_screen.dart';
import 'package:daunku_app/features/payment/services/payment_service.dart';
import 'package:daunku_app/features/payment/widgets/payment_method_selector.dart';
import 'package:daunku_app/features/profile/screens/account_settings_screen.dart';
import 'package:daunku_app/features/profile/screens/delete_account_screen.dart';
import 'package:daunku_app/features/profile/screens/help_faq_screen.dart';
import 'package:daunku_app/features/profile/screens/profile_screen.dart';
import 'package:daunku_app/features/profile/services/profile_service.dart';
import 'package:daunku_app/features/profile/widgets/profile_stats_bento.dart';
import 'package:daunku_app/features/subscription/models/subscription_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('F16 — Notifications & Care Reminders tests', () {
    test('CareReminderModel parses JSON and resolves labels', () {
      final json = {
        'id': 'rem-1',
        'user_id': 'u-1',
        'plant_name': 'Monstera',
        'activity_type': 'pupuk',
        'title': 'Beri Pupuk NPK',
        'scheduled_at': '2026-12-01T07:00:00.000Z',
        'repeat_rule': 'weekly',
        'is_active': true,
        'is_completed': false,
      };

      final reminder = CareReminderModel.fromJson(json);
      expect(reminder.plantName, 'Monstera');
      expect(reminder.activityLabel, 'Pemupukan');
      expect(reminder.repeatLabel, 'Setiap Minggu');
      expect(reminder.isActive, isTrue);
    });

    test('NotificationItemModel parses JSON and copyWith marks read', () {
      final item = NotificationItemModel.fromJson({
        'id': 'n-1',
        'user_id': 'u-1',
        'type': 'payment',
        'title': 'Pembayaran Berhasil',
        'body': 'Pesanan sudah dibayar.',
        'is_read': false,
        'created_at': '2026-11-27T01:00:00.000Z',
      });

      expect(item.isRead, isFalse);
      final read = item.copyWith(isRead: true);
      expect(read.isRead, isTrue);
    });

    testWidgets(
      'NotificationsScreen renders guest prompt when unauthenticated',
      (tester) async {
        await tester.pumpWidget(const MaterialApp(home: NotificationsScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Notifikasi & Pengingat'), findsOneWidget);
        expect(
          find.text('Masuk untuk Melihat Notifikasi & Jadwal Rawat'),
          findsOneWidget,
        );
      },
    );

    testWidgets('AddEditReminderScreen renders required form fields', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(home: AddEditReminderScreen(userId: 'u-1')),
      );

      expect(find.text('Tambah Pengingat Rawat'), findsOneWidget);
      expect(find.text('Nama Tanaman'), findsOneWidget);
      expect(find.text('Judul Pengingat'), findsOneWidget);
      expect(find.text('Simpan Pengingat'), findsOneWidget);
    });
  });

  group('F17 — Help/FAQ, Settings, and UC-020 Account Deletion tests', () {
    testWidgets('HelpFaqScreen supports searching and category filtering', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: HelpFaqScreen()));

      expect(find.text('Bantuan & FAQ'), findsOneWidget);
      expect(find.textContaining('foto tanaman'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'hapus akun');
      await tester.pumpAndSettle();

      expect(find.textContaining('menghapus akun'), findsOneWidget);
    });

    testWidgets('AccountSettingsScreen renders unauthenticated notice safely', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: AccountSettingsScreen()));
      expect(find.text('Pengaturan Akun'), findsOneWidget);
    });

    testWidgets('DeleteAccountScreen renders unauthenticated notice safely', (
      tester,
    ) async {
      await tester.pumpWidget(const MaterialApp(home: DeleteAccountScreen()));
      expect(find.text('Hapus Akun'), findsOneWidget);
    });

    test('ProfileService.deleteAccount rejects wrong confirmation text', () {
      final service = ProfileService();
      expect(
        () => service.deleteAccount(confirmationText: 'bukan'),
        throwsA(isA<ValidationException>()),
      );
    });
  });

  group('F10 — Sandbox Payment & Webhook client tests', () {
    test('PaymentModel parses JSON and formats amount & status', () {
      final payment = PaymentModel.fromJson({
        'id': 'pay-1',
        'user_id': 'u-1',
        'order_id': 'ord-1',
        'provider': 'midtrans_sandbox',
        'payment_method': 'bca_va',
        'external_id': 'DK-ORD-12345678-1',
        'amount': 85000,
        'status': 'pending',
        'va_number': '12345678901',
        'created_at': '2026-11-27T01:00:00.000Z',
      });

      expect(payment.formattedAmount, 'Rp 85.000');
      expect(payment.statusLabel, 'Menunggu Pembayaran');
      expect(payment.methodLabel, 'BCA Virtual Account');
      expect(payment.isPending, isTrue);
    });

    test('PaymentService.resolveGatewayMethod maps all 7 payment methods correctly', () {
      expect(
        PaymentService.resolveGatewayMethod('BCA Virtual Account'),
        'bca_va',
      );
      expect(
        PaymentService.resolveGatewayMethod('BNI Virtual Account'),
        'bni_va',
      );
      expect(
        PaymentService.resolveGatewayMethod('BRI Virtual Account'),
        'bri_va',
      );
      expect(
        PaymentService.resolveGatewayMethod('Permata Virtual Account'),
        'permata_va',
      );
      expect(PaymentService.resolveGatewayMethod('QRIS / GoPay / OVO'), 'qris');
      expect(PaymentService.resolveGatewayMethod('gopay'), 'gopay');
      expect(PaymentService.resolveGatewayMethod('Midtrans Snap'), 'snap');
    });

    testWidgets(
      'PaymentScreen renders single-line VA and clean production wording',
      (tester) async {
        final payment = PaymentModel(
          id: 'pay-1',
          userId: 'u-1',
          orderId: 'ord-1',
          provider: 'midtrans_sandbox',
          paymentMethod: 'bca_va',
          externalId: 'DK-ORD-TEST-001',
          amount: 50000,
          status: 'pending',
          vaNumber: '70012345678901234567',
          createdAt: DateTime(2026, 11, 27),
        );

        await tester.pumpWidget(
          MaterialApp(home: PaymentScreen(initialPayment: payment)),
        );

        expect(find.text('Menunggu Pembayaran'), findsOneWidget);
        expect(find.text('Rp 50.000'), findsOneWidget);
        expect(find.text('70012345678901234567'), findsOneWidget);
        expect(find.text('Cek Status Pembayaran'), findsOneWidget);
        expect(find.textContaining('Sandbox'), findsNothing);
        expect(find.textContaining('Terverifikasi Server'), findsNothing);
      },
    );
  });

  group('Home real data & Diagnosis Header navigation tests', () {
    test('HomeService.mapWmoWeatherCode maps WMO codes to Indonesian', () {
      expect(HomeService.mapWmoWeatherCode(0), 'Cerah');
      expect(HomeService.mapWmoWeatherCode(2), 'Cerah Berawan');
      expect(HomeService.mapWmoWeatherCode(63), 'Hujan');
      expect(HomeService.mapWmoWeatherCode(95), 'Badai Petir');
    });

    testWidgets(
      'HomeScreen shows honest guest greeting and Lihat Riwayat navigates to DiagnosisHistoryScreen',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.5;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Halo, Sahabat DaunKu'), findsOneWidget);
        expect(find.text('Halo, Wisnu'), findsNothing);

        await tester.scrollUntilVisible(find.text('Lihat Riwayat'), 200);
        await tester.tap(find.text('Lihat Riwayat'));
        await tester.pumpAndSettle();

        expect(find.text('Riwayat Diagnosis'), findsOneWidget);
      },
    );

    testWidgets(
      'DiagnosisScreen header buttons navigate to Profile callback and NotificationsScreen',
      (tester) async {
        bool profileTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            home: DiagnosisScreen(onOpenProfile: () => profileTapped = true),
          ),
        );

        // Tap Profile avatar di DiagnosisHeader
        await tester.tap(find.byIcon(Icons.person_outline));
        await tester.pumpAndSettle();
        expect(profileTapped, isTrue);

        // Tap Notification bell di DiagnosisHeader
        await tester.tap(find.byTooltip('Notifikasi'));
        await tester.pumpAndSettle();
        expect(find.text('Notifikasi & Pengingat'), findsOneWidget);
      },
    );
  });

  group('Regression tests — auth isolation, guest states, notifications', () {
    test(
      'CartService isolates guest cart from authenticated user cart',
      () async {
        final cart = CartService();
        final productA = MarketplaceDemoData.products.first;
        final productB = MarketplaceDemoData.products[1];

        await cart.syncWithAuth(null);
        await cart.clearCart(null);
        await cart.syncWithAuth('user-a');
        await cart.clearCart('user-a');

        // Tambah sebagai tamu
        await cart.syncWithAuth(null);
        await cart.addToCart(null, productA);
        expect(cart.cartCountNotifier.value, 1);

        // Login sebagai user-a: keranjang tamu tidak boleh terbawa
        await cart.syncWithAuth('user-a');
        expect(cart.cartCountNotifier.value, 0);
        await cart.addToCart('user-a', productB, quantity: 2);
        expect(cart.cartCountNotifier.value, 2);

        // Logout ke mode tamu: keranjang user-a tidak ikut muncul
        await cart.syncWithAuth(null);
        expect(cart.cartCountNotifier.value, 1);
        expect(cart.items.first.product.id, productA.id);

        // Bersihkan state singleton untuk test lain
        await cart.clearCart(null);
        await cart.syncWithAuth('user-a');
        await cart.clearCart('user-a');
        await cart.syncWithAuth(null);
      },
    );

    test(
      'AddressService returns empty list for unauthenticated guest',
      () async {
        final addresses = await AddressService().fetchAddresses('');
        expect(addresses, isEmpty);
      },
    );

    test(
      'NotificationService resets unreadCountNotifier when userId is null',
      () async {
        final service = NotificationService();
        service.unreadCountNotifier.value = 4;
        final count = await service.refreshUnreadCount(null);
        expect(count, 0);
        expect(service.unreadCountNotifier.value, 0);
      },
    );

    testWidgets(
      'ProfileScreen hides logout, delete account, and account settings when logged out',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.5;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Pengunjung DaunKu'), findsOneWidget);
        expect(find.text('Mode Pengunjung'), findsOneWidget);
        expect(find.text('Wisnu Wardhana'), findsNothing);
        expect(find.text('Masuk / Daftar Akun'), findsOneWidget);
        expect(find.text('Keluar dari Akun'), findsNothing);
        expect(find.text('Hapus Akun'), findsNothing);
        expect(find.text('Pengaturan Akun'), findsNothing);
      },
    );
  });

  group('Regression tests — auth isolation, guest states, notifications', () {
    test(
      'CartService isolates guest cart from authenticated user cart',
      () async {
        final cart = CartService();
        final productA = MarketplaceDemoData.products.first;
        final productB = MarketplaceDemoData.products[1];

        await cart.syncWithAuth(null);
        await cart.clearCart(null);
        await cart.syncWithAuth('user-a');
        await cart.clearCart('user-a');

        // Tambah sebagai tamu
        await cart.syncWithAuth(null);
        await cart.addToCart(null, productA);
        expect(cart.cartCountNotifier.value, 1);

        // Login sebagai user-a: keranjang tamu tidak boleh terbawa
        await cart.syncWithAuth('user-a');
        expect(cart.cartCountNotifier.value, 0);
        await cart.addToCart('user-a', productB, quantity: 2);
        expect(cart.cartCountNotifier.value, 2);

        // Logout ke mode tamu: keranjang user-a tidak ikut muncul
        await cart.syncWithAuth(null);
        expect(cart.cartCountNotifier.value, 1);
        expect(cart.items.first.product.id, productA.id);

        // Bersihkan state singleton untuk test lain
        await cart.clearCart(null);
        await cart.syncWithAuth('user-a');
        await cart.clearCart('user-a');
        await cart.syncWithAuth(null);
      },
    );

    test(
      'AddressService returns empty list for unauthenticated guest',
      () async {
        final addresses = await AddressService().fetchAddresses('');
        expect(addresses, isEmpty);
      },
    );

    test(
      'NotificationService resets unreadCountNotifier when userId is null',
      () async {
        final service = NotificationService();
        service.unreadCountNotifier.value = 4;
        final count = await service.refreshUnreadCount(null);
        expect(count, 0);
        expect(service.unreadCountNotifier.value, 0);
      },
    );

    testWidgets(
      'ProfileScreen hides logout, delete account, and account settings when logged out',
      (tester) async {
        tester.view.physicalSize = const Size(1080, 2400);
        tester.view.devicePixelRatio = 2.5;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: ProfileScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Pengunjung DaunKu'), findsOneWidget);
        expect(find.text('Mode Pengunjung'), findsOneWidget);
        expect(find.text('Wisnu Wardhana'), findsNothing);
        expect(find.text('Masuk / Daftar Akun'), findsOneWidget);
        expect(find.text('Keluar dari Akun'), findsNothing);
        expect(find.text('Hapus Akun'), findsNothing);
        expect(find.text('Pengaturan Akun'), findsNothing);
      },
    );

    test('SubscriptionPlanModel & QuotaInfo resolve Pro and Ultra tiers without 999', () {
      const monthly = SubscriptionPlanModel(
        id: 'p-1',
        name: 'Bulanan',
        slug: 'monthly',
        price: 29900,
        durationDays: 30,
        diagnosisQuota: 50,
      );
      const yearly = SubscriptionPlanModel(
        id: 'p-2',
        name: 'Tahunan',
        slug: 'yearly',
        price: 249000,
        durationDays: 365,
        diagnosisQuota: -1,
      );
      const ultraQuota = QuotaInfo(
        quotaLimit: 999,
        usedCount: 0,
        remaining: 999,
        isPremium: true,
      );

      expect(monthly.displayName, 'Pro Bulanan');
      expect(monthly.tierBadge, 'PRO');
      expect(yearly.displayName, 'Ultra Tahunan');
      expect(yearly.tierBadge, 'ULTRA');
      expect(ultraQuota.isUnlimited, isTrue);
      expect(ultraQuota.tierName, 'Ultra');
    });

    testWidgets(
      'HomeQuotaCard and ProfileStatsBento display Ultra instead of 999',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  HomeQuotaCard(
                    usedQuota: 999,
                    totalQuota: 999,
                    isPremium: true,
                    isUnlimited: true,
                    onUpgradeTap: () {},
                  ),
                  const ProfileStatsBento(
                    completedDiagnosis: 2,
                    activeOrders: 1,
                    remainingQuota: 999,
                    totalQuota: 999,
                    isPremium: true,
                    isUnlimited: true,
                  ),
                ],
              ),
            ),
          ),
        );

        expect(
          find.text('Paket Ultra · Diagnosis tanpa batas'),
          findsOneWidget,
        );
        expect(find.text('Ultra'), findsOneWidget);
        expect(find.textContaining('999'), findsNothing);
      },
    );

    testWidgets(
      'OrderDetailScreen shows Pesanan Diterima button when status is shipped',
      (tester) async {
        final order = OrderModel(
          id: 'ord-ship-1',
          buyerId: 'u-1',
          status: 'shipped',
          subtotal: 35000,
          shippingCost: 15000,
          total: 50000,
          shippingAddressSnapshot: const {
            'recipient_name': 'Budi',
            'phone': '08123456789',
            'address_line': 'Jl. Mawar No. 1',
            'city': 'Bandung',
            'province': 'Jawa Barat',
          },
          createdAt: DateTime(2026, 11, 28),
          items: const [
            OrderItemModel(
              id: 'oi-1',
              orderId: 'ord-ship-1',
              productId: 'prod-1',
              sellerId: 's-1',
              productName: 'Fungisida Organik Neem Oil 250ml Kemasan Premium',
              unitPrice: 35000,
              quantity: 1,
              lineTotal: 35000,
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(home: OrderDetailScreen(order: order)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Pesanan Diterima (Selesai)'), findsOneWidget);
      },
    );

    testWidgets(
      'DiagnosisScreen redirects guest user to LoginScreen when tapping photo picker',
      (tester) async {
        tester.view.physicalSize = const Size(1200, 2400);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(const MaterialApp(home: DiagnosisScreen()));
        await tester.pumpAndSettle();

        expect(find.text('Masuk untuk Mendiagnosis'), findsOneWidget);
        expect(find.textContaining('diagnosis tersedia'), findsNothing);

        await tester.ensureVisible(find.text('Ambil Foto Langsung'));
        await tester.tap(find.text('Ambil Foto Langsung'));
        await tester.pumpAndSettle();

        expect(find.text('Selamat Datang Kembali'), findsOneWidget);
      },
    );

    testWidgets(
      'PaymentMethodSelector displays 7 payment methods and updates selection',
      (tester) async {
        String selected = 'bca_va';

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return PaymentMethodSelector(
                      selectedCode: selected,
                      onSelected: (code) => setState(() => selected = code),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        expect(find.text('BCA Virtual Account'), findsOneWidget);
        expect(find.text('BNI Virtual Account'), findsOneWidget);
        expect(find.text('BRI Virtual Account'), findsOneWidget);
        expect(find.text('Permata Virtual Account'), findsOneWidget);
        expect(find.text('QRIS'), findsOneWidget);
        expect(find.text('GoPay'), findsOneWidget);
        expect(find.text('Kartu / E-Wallet Lainnya'), findsOneWidget);

        await tester.tap(find.text('BNI Virtual Account'));
        await tester.pump();
        expect(selected, 'bni_va');
      },
    );

    testWidgets(
      'OrderDetailScreen shows Ajukan Refund button when status is paid',
      (tester) async {
        final order = OrderModel(
          id: 'ord-paid-1',
          buyerId: 'u-1',
          status: 'paid',
          subtotal: 35000,
          shippingCost: 15000,
          total: 50000,
          shippingAddressSnapshot: const {
            'recipient_name': 'Budi',
            'phone': '08123456789',
            'address_line': 'Jl. Mawar No. 1',
            'city': 'Bandung',
            'province': 'Jawa Barat',
          },
          createdAt: DateTime(2026, 12, 1),
          items: const [
            OrderItemModel(
              id: 'oi-1',
              orderId: 'ord-paid-1',
              productId: 'prod-1',
              sellerId: 's-1',
              productName: 'Pupuk Organik 500ml',
              unitPrice: 35000,
              quantity: 1,
              lineTotal: 35000,
            ),
          ],
        );

        await tester.pumpWidget(
          MaterialApp(home: OrderDetailScreen(order: order)),
        );
        await tester.pumpAndSettle();

        expect(find.text('Ajukan Refund / Pembatalan'), findsOneWidget);
      },
    );

    test('PaymentService.requestOrderRefund rejects short reason', () {
      final service = PaymentService();
      expect(
        () => service.requestOrderRefund(
          userId: 'u-1',
          orderId: 'ord-1',
          amount: 50000,
          reason: 'abc',
        ),
        throwsA(isA<ValidationException>()),
      );
    });
  });
}
