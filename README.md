# DaunKu (`daunku_app`) — V1

Aplikasi mobile berbasis **Flutter** (target utama **Android**) untuk perawatan tanaman dan belanja produk pertanian, yang menggabungkan fitur **Diagnosis Tanaman** dan **Marketplace Pertanian** terintegrasi dengan **Supabase** (Auth, Database, Storage, Edge Functions) dan **Midtrans Sandbox**.

---

## Ringkasan Progres Menurut Rancangan Aplikasi DaunKu (`V1`)

Mengacu pada [DaunKu_Rancangan_Modularisasi.md](DaunKu_Rancangan_Modularisasi.md) dan [DaunKu_Rancangan_Pengembangan_Fitur.md](DaunKu_Rancangan_Pengembangan_Fitur.md), berikut cakupan fitur (`F01`–`F17` & `KF-01`–`KF-21`) yang sudah dikerjakan hingga versi **DaunKu V1**:

| Modul / Rancangan | Cakupan Fitur (`KF` / `F`) | Status | Ringkasan Implementasi |
| --- | --- | --- | --- |
| **Fondasi & Modularisasi** | `F01`, Arsitektur Modular, Branding | **Selesai** | Pemisahan per fitur (`screens/`, `widgets/`, `models/`, `services/`), tema global Plus Jakarta Sans (`#125238`, `#F7F9F6`), logo resmi DaunKu di header 4 tab & adaptive launcher icon Android, serta `SafeArea` navigasi sistem bawah. |
| **Autentikasi & Profil** | `F02`, `F03`, `KF-01`, `KF-02` | **Selesai** | Registrasi, login, logout, edit profil, upload foto profil ke bucket `avatars`, sinkronisasi avatar ke header seluruh tab, serta tampilan mode pengunjung yang jujur saat belum login. |
| **Beranda** | Halaman Utama | **Selesai** | Sapaan pengguna dinamis, cuaca dari Open-Meteo, tips perawatan harian (`daily_care_tips`), ringkasan kuota (`Gratis`, `Pro`, `Ultra`), diagnosis terbaru, dan carousel produk rekomendasi dari Supabase. |
| **Marketplace & Wishlist** | `F04`–`F06`, `KF-07`, `KF-08` | **Selesai** | Katalog produk Supabase, pencarian, filter kategori, pengurutan, detail produk dengan tombol **Beli Sekarang** (langsung ke checkout) maupun tambah ke keranjang, wishlist, ulasan produk (`KF-12`), pelaporan produk, serta UI bersih tanpa notifikasi SnackBar mengambang untuk aksi yang sudah terintegrasi penuh. |
| **Keranjang, Checkout & Pesanan** | `F07`–`F09`, `KF-09`–`KF-11` | **Selesai** | Isolasi keranjang tamu vs pengguna login (`CartService.syncWithAuth`), manajemen alamat pengiriman, validasi harga/stok di server, pengurangan stok atomik (`decrement_stock`), pembatalan pesanan `pending_payment`, pengajuan refund (`request-refund`), konfirmasi **Pesanan Diterima (Selesai)** oleh pembeli (`shipped` → `delivered`), serta ulasan setelah selesai. |
| **Pembayaran Midtrans** | `F10`, `KF-10` | **Selesai** | Integrasi 6 metode pembayaran aktif (**BCA VA**, **BNI VA**, **BRI VA**, **Permata VA**, **QRIS**, dan **GoPay**) tanpa opsi pembayaran kartu melalui Supabase Edge Functions (`create-payment`, `payment-webhook`, `check-payment-status`, `request-refund`), auto-cek status pembayaran berkala & saat kembali ke aplikasi, serta notifikasi pembayaran berhasil otomatis (in-app & status bar Android). |
| **Penjual & Moderasi Admin** | `F11`–`F13`, `KF-13`–`KF-17`, `KF-20`–`KF-21` | **Selesai** | Registrasi penjual, dashboard toko, CRUD produk, manajemen pesanan masuk (`paid` → `processing` → `shipped`), serta dashboard moderasi laporan produk dan transaksi untuk admin. |
| **Kuota & Langganan** | `KF-18`, `KF-19` | **Selesai** | Pengecekan kuota diagnosis (`get_quota_info`), paket **Pro Bulanan (`PRO`)** dan **Ultra Tahunan (`ULTRA`)** tanpa angka `999` pada tampilan kuota, fitur pembatalan langganan, serta terhubung ke alur pembayaran Edge Function. |
| **Notifikasi & Pengingat** | `F16` | **Selesai** | Daftar notifikasi dengan indikator unread dinamis pada header seluruh tab, notifikasi sistem Android terjadwal (`flutter_local_notifications` + `timezone`) untuk pengingat jadwal perawatan tanaman (`care_reminders`) meski aplikasi ditutup, sinkronisasi otomatis pengingat jatuh tempo ke tab Notifikasi, serta notifikasi pembayaran/pesanan. |
| **Bantuan, Pengaturan & Hapus Akun** | `F17`, `UC-020` | **Selesai** | Halaman Bantuan & FAQ dengan pencarian/kategori, pengaturan preferensi notifikasi, dan alur penghapusan akun teraudit. |
| **Diagnosis Tanaman** | `F14`–`F15`, `KF-03`–`KF-06` | **Terintegrasi AI** | Pengambilan foto kamera/galeri (dengan guard login), upload gambar ke storage `diagnosis`, analisis ke backend **DaunKu AI** (`POST /predict`), pencatatan kuota, riwayat diagnosis (`diagnosis_history`), fitur hapus riwayat diagnosis (satuan & hapus semua), serta pesan hasil sederhana dan mudah dipahami saat tanaman belum dapat dikenali dengan yakin. |

---

### Pembaruan Terbaru
- **Notifikasi Sistem Android & Sinkronisasi Pengingat Rawat:** Menambahkan `LocalNotificationService` (`flutter_local_notifications` + `timezone`, izin `POST_NOTIFICATIONS` & core library desugaring Android) agar pengingat perawatan muncul di status bar HP sesuai jadwal meski aplikasi ditutup, sekaligus menambahkan `NotificationService.syncCareReminders` agar pengingat jatuh tempo otomatis masuk ke tab **Notifikasi** & memperbarui badge lonceng.
- **Auto-Cek Status Pembayaran:** Menambahkan polling otomatis tiap 5 detik selama status `pending` dan pengecekan ulang otomatis saat kembali ke aplikasi (`AppLifecycleState.resumed`) pada `PaymentScreen`, sehingga status pembayaran langsung berubah menjadi **Pembayaran Berhasil** tanpa perlu klik manual.
- **Notifikasi Pembayaran Berhasil:** Menambahkan `ensurePaymentSuccessNotification` pada `NotificationService`, sinkronisasi di `PaymentScreen`, serta pencatatan notifikasi di Edge Function `check-payment-status` agar pembayaran berstatus `paid` selalu memunculkan notifikasi di aplikasi, status bar HP, dan memperbarui badge lonceng.
- **Beli Langsung di Marketplace:** Menambahkan tombol **Beli Sekarang** pada `ProductDetailScreen` untuk langsung membawa pengguna ke `CheckoutScreen` tanpa harus keluar ke halaman keranjang terlebih dahulu.
- **Penghapusan Pembayaran Kartu:** Menghapus opsi **Kartu / E-Wallet Lainnya (`snap`)** dari `PaymentMethodSelector` sehingga pilihan berfokus pada VA (BCA, BNI, BRI, Permata), QRIS, dan GoPay.
- **UI Lebih Bersih:** Menghapus SnackBar mengambang yang berlebihan pada aksi Marketplace, Detail Produk, Keranjang, dan Cek Status Pembayaran.
- **Penyederhanaan Pesan Analisis:** Menyederhanakan ringkasan hasil diagnosis saat status `SPECIES_UNCERTAIN` agar ringkas dan fokus pada panduan pengambilan foto ulang.

---

### Tahap Lanjutan (Setelah DaunKu V1)
- Konfigurasi kunci produksi Midtrans (`MIDTRANS_IS_PRODUCTION=true`) dan URL produksi API DaunKu AI (`DAUNKU_AI_BASE_URL`) apabila aplikasi siap dirilis ke publik.

---

## Struktur Utama Proyek

```text
assets/
└── images/               # daunku_logo.png (ikon header resmi)

lib/
├── app.dart              # Konfigurasi MaterialApp & SafeArea navigasi bawah
├── main.dart             # Entry point, inisialisasi Supabase & SystemUiOverlayStyle
├── core/
│   ├── config/           # Konfigurasi Supabase & DaunKu AI (ai_config.dart)
│   ├── errors/           # Penanganan exception aplikasi
│   ├── theme/            # Tema global DaunKu (#125238, #F7F9F6)
│   └── widgets/          # DaunKuLogoBadge & UserAvatarBadge
├── navigation/           # MainNavigationScreen & MainBottomNav (4 tab utama)
└── features/
    ├── admin/
    ├── auth/
    ├── cart/
    ├── checkout/
    ├── diagnosis/
    ├── home/
    ├── marketplace/
    ├── notifications/
    ├── orders/
    ├── payment/
    ├── profile/
    ├── seller/
    └── subscription/

supabase/
├── functions/            # create-payment, payment-webhook, check-payment-status, request-refund
└── migrations/           # 01_initial_schema.sql s.d. 17_refund_requests_and_cancel_subscription.sql

test/                     # 8 file unit & widget test (61 test cases)
```

---

## Menjalankan & Memverifikasi Proyek

### 1. Setup Database & Edge Functions (Supabase)
1. Jalankan seluruh skrip migrasi secara berurutan pada **Supabase Dashboard → SQL Editor** mulai dari `01_initial_schema.sql` hingga `17_refund_requests_and_cancel_subscription.sql`.
2. Deploy Edge Functions pada folder `supabase/functions/` (`create-payment`, `payment-webhook`, `check-payment-status`, `request-refund`) dan atur secret `MIDTRANS_SERVER_KEY` (Sandbox) serta `MIDTRANS_IS_PRODUCTION=false`.

### 2. Pengujian Pembayaran (Midtrans Sandbox Simulator)
Untuk menguji transaksi berhasil tanpa menggunakan saldo/rekening asli:
- Buka `https://simulator.sandbox.midtrans.com/`, lalu pilih menu simulator sesuai metode pembayaran yang dipilih di aplikasi (**Virtual Account** atau **QRIS / GoPay**).
- Salin nomor VA atau tautan/kode QR dari aplikasi, selesaikan simulasi pembayaran, lalu kembali ke aplikasi dan tekan **Cek Status Pembayaran** (atau tunggu webhook otomatis).

### 3. Menjalankan Aplikasi & Pengujian Lokal

```powershell
# Install dependency
flutter pub get

# Analisis statis kode
flutter analyze

# Jalankan seluruh unit & widget test
flutter test

# Jalankan di perangkat Android (mode release)
flutter run --release
```

### Status Verifikasi Terbaru
- `flutter analyze`: **No issues found!**
- `flutter test`: **61/61 tests passed**
- Perangkat Android (`--release`): logo launcher & header DaunKu aktif, navigasi bawah aman dari bar sistem Android, dan seluruh alur utama (Auth, Profil, Beranda, Marketplace, Checkout, Pembayaran, Pesanan, Diagnosis & Riwayat) telah diuji.
