import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';

class _FaqEntry {
  final String category;
  final String question;
  final String answer;

  const _FaqEntry({
    required this.category,
    required this.question,
    required this.answer,
  });
}

class HelpFaqScreen extends StatefulWidget {
  const HelpFaqScreen({super.key});

  @override
  State<HelpFaqScreen> createState() => _HelpFaqScreenState();
}

class _HelpFaqScreenState extends State<HelpFaqScreen> {
  final _searchController = TextEditingController();
  String _selectedCategory = 'Semua';

  static const List<String> _categories = [
    'Semua',
    'Diagnosis & Foto',
    'Belanja & Pembayaran',
    'Penjual',
    'Akun & Privasi',
  ];

  static const List<_FaqEntry> _faqs = [
    _FaqEntry(
      category: 'Diagnosis & Foto',
      question:
          'Bagaimana cara mengambil foto tanaman agar hasil diagnosis akurat?',
      answer:
          '1. Pastikan pencahayaan alami cukup terang (hindari lampu terlalu redup atau backlight).\n'
          '2. Fokuskan kamera pada daun atau bagian tanaman yang menunjukkan gejala (bercak, layu, jamur, atau hama).\n'
          '3. Jaga jarak sekitar 15–30 cm agar tekstur daun terlihat tajam.\n'
          '4. Gunakan latar belakang sederhana agar daun tidak menyatu dengan objek lain.',
    ),
    _FaqEntry(
      category: 'Diagnosis & Foto',
      question: 'Tanaman apa saja yang menjadi cakupan DaunKu?',
      answer: 'MVP DaunKu berfokus pada tanaman hias dalam ruangan/pot (seperti Monstera, Aglaonema, Anthurium, Philodendron, Pothos, Alocasia, Lidah Mertua) serta tanaman pekarangan umum (mangga, jambu, cabai, tomat). Jika foto berada di luar cakupan, sistem akan memberi tahu bahwa tanaman/kondisi belum dapat dikenali.',
    ),
    _FaqEntry(
      category: 'Diagnosis & Foto',
      question: 'Bagaimana aturan kuota diagnosis gratis dan Premium?',
      answer: 'Pengguna gratis mendapatkan kuota diagnosis bulanan yang dapat dilihat di halaman Beranda, Diagnosis, dan Profil. Kuota diperiksa sebelum analisis dijalankan. Anda dapat meningkatkan ke paket Premium untuk mendapatkan kuota lebih besar atau tanpa batas.',
    ),
    _FaqEntry(
      category: 'Belanja & Pembayaran',
      question: 'Bagaimana cara membeli produk perawatan di Marketplace?',
      answer: 'Pilih produk dari tab Marketplace, periksa detail dan ketersediaan stok, lalu tekan "+ Keranjang". Buka ikon keranjang di kanan atas, pilih atau tambah alamat pengiriman, pilih metode pembayaran, lalu selesaikan transaksi melalui instruksi pembayaran yang tersedia.',
    ),
    _FaqEntry(
      category: 'Belanja & Pembayaran',
      question: 'Bagaimana status pesanan diperbarui setelah saya membayar?',
      answer: 'Status pesanan diperbarui secara otomatis setelah verifikasi pembayaran dari payment gateway diterima oleh server DaunKu. Anda juga dapat menekan tombol "Cek Status Pembayaran" pada halaman pembayaran atau melihat riwayat pada menu "Pesanan Saya".',
    ),
    _FaqEntry(
      category: 'Belanja & Pembayaran',
      question: 'Kapan saya bisa memberikan rating dan ulasan produk?',
      answer: 'Rating dan ulasan hanya dapat diberikan setelah pesanan Anda berstatus "Selesai" (delivered) dan untuk produk yang benar-benar ada pada pesanan tersebut.',
    ),
    _FaqEntry(
      category: 'Penjual',
      question: 'Bagaimana cara mulai berjualan di DaunKu?',
      answer: 'Masuk ke tab Profil lalu pilih "Pusat Penjual / Jadi Penjual". Isi nama toko dan deskripsi singkat. Setelah toko aktif, Anda dapat menambahkan produk, mengatur harga dan stok, mengunggah foto, serta memproses pesanan masuk.',
    ),
    _FaqEntry(
      category: 'Penjual',
      question:
          'Apa yang terjadi jika saya menghapus produk yang pernah dibeli?',
      answer: 'DaunKu menjaga integritas riwayat pesanan. Data nama produk dan harga saat pembelian tersimpan sebagai snapshot pada transaksi lama sehingga riwayat pembeli dan penjual tetap aman.',
    ),
    _FaqEntry(
      category: 'Akun & Privasi',
      question: 'Bagaimana cara menghapus akun saya?',
      answer: 'Buka tab Profil → pilih "Hapus Akun". Anda akan diminta memahami kebijakan retensi data transaksi, mencentang persetujuan, dan mengetik kata "HAPUS" sebagai konfirmasi akhir. Data profil pribadi akan dianonimkan dan sesi Anda akan diakhiri.',
    ),
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<_FaqEntry> get _filteredFaqs {
    final query = _searchController.text.trim().toLowerCase();
    return _faqs.where((item) {
      final matchesCategory =
          _selectedCategory == 'Semua' || item.category == _selectedCategory;
      final matchesQuery =
          query.isEmpty ||
          item.question.toLowerCase().contains(query) ||
          item.answer.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final items = _filteredFaqs;

    return Scaffold(
      backgroundColor: AppTheme.pageBackground,
      appBar: AppBar(
        title: const Text(
          'Bantuan & FAQ',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: Color(0xFF101F16),
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            size: 20,
            color: AppTheme.forest,
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Search box
          TextField(
            controller: _searchController,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Cari topik bantuan, diagnosis, pesanan...',
              prefixIcon: const Icon(Icons.search, color: AppTheme.mutedText),
              filled: true,
              fillColor: Colors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE4DD)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFDCE4DD)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(
                  color: AppTheme.forest,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Category chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _categories.map((cat) {
                final selected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    selectedColor: AppTheme.forest,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : const Color(0xFF101F16),
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                    onSelected: (val) {
                      if (val) setState(() => _selectedCategory = cat);
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 14),

          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Column(
                children: [
                  Icon(Icons.search_off, size: 48, color: AppTheme.mutedText),
                  SizedBox(height: 10),
                  Text(
                    'Topik bantuan tidak ditemukan',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Coba kata kunci lain atau pilih kategori "Semua".',
                    style: TextStyle(fontSize: 13, color: AppTheme.mutedText),
                  ),
                ],
              ),
            )
          else
            ...items.map((faq) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Material(
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0xFFE8EEE9)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      title: Text(
                        faq.question,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: Color(0xFF101F16),
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          faq.category,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppTheme.forest,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      children: [
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            faq.answer,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF333333),
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),

          const SizedBox(height: 14),

          // Help Center Contact Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.softGreen,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.forest.withValues(alpha: 0.2)),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.support_agent, color: AppTheme.forest, size: 28),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Pusat Bantuan DaunKu',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: Color(0xFF101F16),
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Masih membutuhkan bantuan terkait pesanan atau akun? Hubungi tim dukungan kami melalui email support@daunku.id pada jam kerja (Senin–Jumat, 08.00–17.00 WIB).',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.forest,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
