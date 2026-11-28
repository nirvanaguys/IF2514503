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
| **Marketplace & Wishlist** | `F04`–`F06`, `KF-07`, `KF-08` | **Selesai** | Katalog produk Supabase, pencarian, filter kategori, pengurutan, detail produk, wishlist, ulasan produk (`KF-12`), dan pelaporan produk. |
| **Keranjang, Checkout & Pesanan** | `F07`–`F09`, `KF-09`–`KF-11` | **Selesai** | Isolasi keranjang tamu vs pengguna login (`CartService.syncWithAuth`), manajemen alamat pengiriman, validasi harga/stok di server, pengurangan stok atomik (`decrement_stock`), pembatalan pesanan `pending_payment`, konfirmasi **Pesanan Diterima (Selesai)** oleh pembeli (`shipped` → `delivered`), serta ulasan setelah selesai. |
| **Pembayaran Midtrans** | `F10`, `KF-10` | **Selesai** | Integrasi **BCA Virtual Account**, **QRIS**, dan **Pembayaran Instan** melalui Supabase Edge Functions (`create-payment`, `payment-webhook`, `check-payment-status`), verifikasi status server/webhook, tampilan VA satu baris, QRIS siap pakai, dan UI bersih tanpa label `Sandbox`/`Demo`. |
| **Penjual & Moderasi Admin** | `F11`–`F13`, `KF-13`–`KF-17`, `KF-20`–`KF-21` | **Selesai** | Registrasi penjual, dashboard toko, CRUD produk, manajemen pesanan masuk (`paid` → `processing` → `shipped`), serta dashboard moderasi laporan produk dan transaksi untuk admin. |
| **Kuota & Langganan** | `KF-18`, `KF-19` | **Selesai** | Pengecekan kuota diagnosis (`get_quota_info`), paket **Pro Bulanan (`PRO`)** dan **Ultra Tahunan (`ULTRA`)** tanpa angka `999` pada tampilan kuota, terhubung ke alur pembayaran Edge Function. |
| **Notifikasi & Pengingat** | `F16` | **Selesai** | Daftar notifikasi dengan indikator unread dinamis pada header seluruh tab, serta pengingat jadwal perawatan tanaman (`care_reminders`). |
| **Bantuan, Pengaturan & Hapus Akun** | `F17`, `UC-020` | **Selesai** | Halaman Bantuan & FAQ dengan pencarian/kategori, pengaturan preferensi notifikasi, dan alur penghapusan akun teraudit. |
| **Diagnosis Tanaman** | `F14`–`F15`, `KF-03`–`KF-06` | **Fondasi Selesai (AI Ditunda)** | Pengambilan foto kamera/galeri, upload gambar ke storage `diagnosis`, pencatatan kuota, riwayat diagnosis (`diagnosis_history`), dan fitur **hapus riwayat diagnosis** (satuan & hapus semua). *Model/API AI sungguhan belum diintegrasikan; halaman hasil jujur menampilkan status AI belum terhubung.* |

---

### Tahap Lanjutan (Setelah DaunKu V1)
- Integrasi model/API AI diagnosis penyakit tanaman yang sesungguhnya pada `DiagnosisService._callAiService`.
- Konfigurasi kunci produksi Midtrans (`MIDTRANS_IS_PRODUCTION=true`) apabila aplikasi siap dirilis ke publik.

---

## Struktur Utama Proyek

```text
assets/
└── images/               # daunku_logo.png (ikon header resmi)

lib/
├── app.dart              # Konfigurasi MaterialApp & SafeArea navigasi bawah
├── main.dart             # Entry point, inisialisasi Supabase & SystemUiOverlayStyle
├── core/
│   ├── config/           # Konfigurasi Supabase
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
├── functions/            # create-payment, payment-webhook, check-payment-status
└── migrations/           # 01_initial_schema.sql s.d. 16_polish_subscriptions_and_buyer_complete_order.sql

test/                     # 7 file unit & widget test (53 test cases)
```

---

## Menjalankan & Memverifikasi Proyek

### 1. Setup Database & Edge Functions (Supabase)
1. Jalankan seluruh skrip migrasi secara berurutan pada **Supabase Dashboard → SQL Editor** mulai dari `01_initial_schema.sql` hingga `16_polish_subscriptions_and_buyer_complete_order.sql`.
2. Deploy Edge Functions pada folder `supabase/functions/` (`create-payment`, `payment-webhook`, `check-payment-status`) dan atur secret `MIDTRANS_SERVER_KEY` (Sandbox) serta `MIDTRANS_IS_PRODUCTION=false`.

### 2. Pengujian Pembayaran (Midtrans Sandbox Simulator)
Untuk menguji transaksi berhasil tanpa menggunakan saldo/rekening asli:
- **BCA Virtual Account:** salin nomor VA dari aplikasi, lalu uji di `https://simulator.sandbox.midtrans.com/bca/va/index` (`Inquire` → `Pay`).
- **QRIS:** tekan **Salin Tautan QR** dari aplikasi, lalu uji di `https://simulator.sandbox.midtrans.com/v2/qris/index` (`Scan QR` → `Pay`).
- Kembali ke aplikasi dan tekan **Cek Status Pembayaran** (atau tunggu webhook otomatis).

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

### Status Verifikasi DaunKu V1
- `flutter analyze`: **No issues found!**
- `flutter test`: **53/53 tests passed**
- Perangkat Android (`--release`): logo launcher & header DaunKu aktif, navigasi bawah aman dari bar sistem Android, dan seluruh alur utama (Auth, Profil, Beranda, Marketplace, Checkout, Pembayaran, Pesanan, Diagnosis & Riwayat) telah diuji.
