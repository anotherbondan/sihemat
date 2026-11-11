import 'package:flutter/material.dart';

/// Decorative category cue only; never changes confirmed transaction metadata.
class TransactionSymbol extends StatelessWidget {
  const TransactionSymbol({super.key, required this.item});
  final Map<String, dynamic> item;

  IconData get symbol {
    final category = (item['category'] as String? ?? '').trim().toLowerCase();
    final note = (item['note'] as String? ?? '').toLowerCase();
    return switch (category) {
      'makan' ||
      'makanan' ||
      'makanan dan minuman' => Icons.restaurant_outlined,
      'transport' || 'transportasi' => Icons.two_wheeler_outlined,
      'freelance' || 'pekerjaan' || 'gaji' => Icons.work_outline_rounded,
      'kuliah' || 'pendidikan' =>
        RegExp(r'\b(print|cetak|fotokopi)\b').hasMatch(note)
            ? Icons.print_outlined
            : Icons.menu_book_outlined,
      'kebutuhan' ||
      'kebutuhan rutin' ||
      'belanja' => Icons.shopping_bag_outlined,
      'tempat tinggal' || 'kos' || 'sewa' => Icons.home_outlined,
      'komunikasi' ||
      'paket data' ||
      'internet' => Icons.phone_android_outlined,
      _ =>
        item['kind'] == 'income'
            ? Icons.south_west_rounded
            : Icons.north_east_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final income = item['kind'] == 'income';
    return ExcludeSemantics(
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: income ? const Color(0xFFEDF5EF) : const Color(0xFFF8F2F4),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(
          symbol,
          size: 18,
          color: income
              ? const Color(0xFF30654E)
              : Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }
}
