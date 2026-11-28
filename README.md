# DaunKu (`daunku_app`)

Aplikasi mobile berbasis **Flutter** (target utama **Android**) untuk membantu perawatan tanaman melalui fitur **Diagnosis Tanaman** dan **Marketplace Pertanian**, terintegrasi dengan **Supabase** (Auth, Database, Storage, Edge Functions) dan **Midtrans Sandbox**.

---

## Progres Pengembangan

### Sudah Diimplementasikan
- **Navigasi & Arsitektur Modular (`lib/navigation/`, `lib/core/`)**
  - Navigasi utama 4 tab (**Beranda**, **Diagnosis**, **Marketplace**, **Profil**) dengan tema global Plus Jakarta Sans (`#125238`, `#F7F9F6`).
  - Sinkronisasi state otomatis antar tab saat status autentikasi berubah atau setelah melakukan diagnosis.
- **Autentikasi & Profil (`lib/features/auth/`, `lib/features/profile/`)**
  - Registrasi, login, logout, edit profil, serta upload foto profil ke Supabase Storage bucket `avatars`.
  - Tampilan mode pengunjung yang jujur saat belum login (menyembunyikan tombol keluar akun, hapus akun, dan pengaturan akun).
  - Pengaturan preferensi notifikasi, halaman Bantuan & FAQ, serta alur penghapusan akun.
- **Beranda (`lib/features/home/`)**
  - Sapaan sesuai status login, informasi cuaca dari Open-Meteo, tips perawatan harian dari tabel `daily_care_tips`, ringkasan kuota & diagnosis terbaru, serta carousel produk rekomendasi dari Supabase.
- **Diagnosis Tanaman (`lib/features/diagnosis/`)**
  - Pengambilan/pemilihan foto tanaman, pengecekan kuota (`get_quota_info`), penyimpanan riwayat diagnosis (`diagnosis_history`), dan rekomendasi produk terkait.
  - *Status AI:* alur analisis saat ini masih **mode demo / fondasi arsitektur**; integrasi model/API AI sungguhan ditunda ke tahap berikutnya.
- **Marketplace, Keranjang, Checkout & Pesanan (`lib/features/marketplace/`, `cart/`, `checkout/`, `orders/`)**
  - Katalog produk dari Supabase lengkap dengan pencarian, filter kategori, pengurutan, detail produk, wishlist, ulasan, dan laporan produk.
  - Isolasi keranjang tamu vs pengguna login (`CartService.syncWithAuth`), manajemen alamat pengiriman, validasi harga/stok di server, pengurangan stok atomik via RPC `decrement_stock`, serta riwayat dan pembatalan pesanan.
- **Pembayaran Midtrans Sandbox (`lib/features/payment/`, `supabase/functions/`)**
  - Pembuatan tagihan **BCA Virtual Account**, **QRIS**, dan **Pembayaran Instan** secara aman di sisi server melalui Supabase Edge Functions (`create-payment`, `payment-webhook`, `check-payment-status`).
  - Tampilan pembayaran siap pakai (nomor VA satu baris anti-wrap, tampilan QRIS rapi dengan tombol salin tautan QR, tombol **Cek Status Pembayaran** full-width di bottom bar, serta copywriting bersih tanpa label `Sandbox`/`Demo`).
  - Verifikasi status pembayaran melalui server/webhook tanpa menyimpan secret key di aplikasi klien.
- **Notifikasi & Pengingat Rawat (`lib/features/notifications/`)**
  - Daftar notifikasi dengan indikator unread dinamis pada header semua tab, serta fitur pengingat jadwal perawatan tanaman (`care_reminders`).
- **Penjual, Langganan & Moderasi Admin (`lib/features/seller/`, `subscription/`, `admin/`)**
  - Registrasi dan dashboard penjual, daftar paket langganan & kuota, serta dashboard moderasi laporan produk untuk admin.
- **Database & Migrasi Supabase (`supabase/migrations/01`–`15`)**
  - Skema tabel lengkap, konfigurasi storage bucket, fungsi RPC, seed produk awal, serta perbaikan policy RLS (`is_admin`, `is_order_buyer`, `is_order_seller`) agar bebas error rekursi (`42P17`).

### Tahap Berikutnya (Rencana Lanjutan)
- Integrasi model/API AI diagnosis penyakit tanaman yang sesungguhnya.
- Penyempurnaan alur pengujian end-to-end webhook pembayaran & persiapan konfigurasi produksi saat siap rilis.

---

## Struktur Utama Proyek

```text
lib/
├── app.dart
├── main.dart
├── core/                 # Konfigurasi Supabase, tema global, error handling
├── navigation/           # Navigasi bawah 4 tab utama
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
└── migrations/           # 01_initial_schema.sql s.d. 15_fix_orders_rls_recursion.sql

test/                     # Unit & widget tests (7 file test)
```

---

## Menjalankan & Memverifikasi Proyek

### 1. Setup Database & Edge Functions (Supabase)
1. Jalankan seluruh skrip migrasi secara berurutan pada **Supabase Dashboard → SQL Editor** mulai dari `01_initial_schema.sql` hingga `15_fix_orders_rls_recursion.sql`.
2. Deploy Edge Functions di folder `supabase/functions/` (`create-payment`, `payment-webhook`, `check-payment-status`) dan atur secret `MIDTRANS_SERVER_KEY` (Sandbox) serta `MIDTRANS_IS_PRODUCTION=false`.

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

### Status Verifikasi Terakhir
- `flutter analyze`: **No issues found!**
- `flutter test`: **50/50 tests passed**
- Build & uji perangkat Android (`--release`): terpasang dan terhubung dengan Supabase serta alur checkout/pembayaran sandbox berfungsi.
