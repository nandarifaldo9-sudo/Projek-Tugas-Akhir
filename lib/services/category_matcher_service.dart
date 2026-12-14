import '../models/models.dart';

class CategoryMatcherService {
  const CategoryMatcherService._();

  static int? suggest(String text, Iterable<Category> categories) {
    final source = text.toLowerCase();
    const rules = <(List<String>, List<String>)>[
      (
        ['indomaret', 'alfamart', 'hypermart', 'supermarket'],
        ['belanja', 'kebutuhan', 'grocer'],
      ),
      (
        [
          'kfc',
          'mcdonald',
          'restoran',
          'restaurant',
          'starbucks',
          'kopi kenangan',
          'cafe',
        ],
        ['makan', 'minum', 'kuliner', 'food'],
      ),
      (['pertamina', 'spbu', 'shell'], ['transport', 'bensin', 'fuel']),
      (['apotek', 'kimia farma', 'pharmacy'], ['kesehatan', 'health']),
      (['pln', 'pdam'], ['tagihan', 'utilitas', 'bill']),
      (['steam', 'playstation'], ['hiburan', 'entertainment']),
      (['gramedia'], ['pendidikan', 'buku', 'education']),
      (['shopee', 'tokopedia'], ['belanja', 'shopping']),
    ];
    final expenses = categories.where(
      (category) => category.type == TxType.expense,
    );
    for (final rule in rules) {
      if (!rule.$1.any(source.contains)) continue;
      for (final category in expenses) {
        if (rule.$2.any(category.name.toLowerCase().contains)) {
          return category.id;
        }
      }
    }
    return null;
  }
}
