import 'package:flutter/material.dart';

import '../models/models.dart';
import 'app_theme.dart';

class CategoryVisual {
  const CategoryVisual({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  Color get tint => color.withValues(alpha: 0.14);

  Color iconColor(BuildContext context) {
    final theme = Theme.of(context);
    final background = Color.alphaBlend(tint, theme.colorScheme.surface);
    var candidate = color;
    final hsl = HSLColor.fromColor(color);
    final direction = theme.brightness == Brightness.dark ? 1 : -1;
    for (var step = 0; step <= 12; step++) {
      if (_contrast(candidate, background) >= 3) return candidate;
      final lightness = (hsl.lightness + direction * step * 0.05)
          .clamp(0.0, 1.0)
          .toDouble();
      candidate = hsl.withLightness(lightness).toColor();
    }
    return theme.brightness == Brightness.dark ? Colors.white : Colors.black;
  }

  double _contrast(Color foreground, Color background) {
    final first = foreground.computeLuminance();
    final second = background.computeLuminance();
    final lighter = first > second ? first : second;
    final darker = first > second ? second : first;
    return (lighter + 0.05) / (darker + 0.05);
  }
}

const Map<String, IconData> categoryIconOptions = {
  'food': Icons.restaurant_rounded,
  'coffee': Icons.local_cafe_rounded,
  'transport': Icons.directions_car_rounded,
  'shopping': Icons.shopping_bag_rounded,
  'bills': Icons.receipt_long_rounded,
  'entertainment': Icons.movie_rounded,
  'health': Icons.medical_services_rounded,
  'education': Icons.school_rounded,
  'home': Icons.home_rounded,
  'travel': Icons.flight_rounded,
  'tech': Icons.devices_rounded,
  'pet': Icons.pets_rounded,
  'salary': Icons.payments_rounded,
  'bonus': Icons.card_giftcard_rounded,
  'invest': Icons.trending_up_rounded,
  'other': Icons.category_rounded,
};

const Map<String, IconData> goalIconOptions = {
  'flag': Icons.flag_rounded,
  'savings': Icons.savings_rounded,
  'emergency': Icons.health_and_safety_rounded,
  'tech': Icons.laptop_mac_rounded,
  'home': Icons.home_rounded,
  'car': Icons.directions_car_rounded,
  'travel': Icons.flight_takeoff_rounded,
  'education': Icons.school_rounded,
  'wedding': Icons.favorite_rounded,
  'gift': Icons.card_giftcard_rounded,
};

const List<Color> visualColorPalette = [
  Color(0xFF20B8A6), // Teal
  Color(0xFF16A36A), // Hijau
  Color(0xFF2F6FED), // Biru
  Color(0xFF7C5DFA), // Ungu
  Color(0xFFE45B64), // Merah muda / Coral
  Color(0xFFEA7B2D), // Oranye
  Color(0xFFD99B16), // Amber
  Color(0xFF142D4E), // Navy
];

CategoryVisual visualForCategory(
  Category? category, {
  TxType fallbackType = TxType.expense,
}) {
  final type = category?.type ?? fallbackType;
  final inferred = _inferCategoryVisual(category?.name ?? '', type);
  final icon =
      category?.iconKey != null &&
          categoryIconOptions.containsKey(category!.iconKey)
      ? categoryIconOptions[category.iconKey]!
      : inferred.icon;
  final color = category?.colorValue != null
      ? Color(category!.colorValue!)
      : inferred.color;
  return CategoryVisual(icon: icon, color: color);
}

CategoryVisual visualForGoal(Goal goal) {
  final inferred = _inferGoalVisual(goal.name);
  final icon = goal.iconKey != null && goalIconOptions.containsKey(goal.iconKey)
      ? goalIconOptions[goal.iconKey]!
      : inferred.icon;
  final color = goal.colorValue != null
      ? Color(goal.colorValue!)
      : inferred.color;
  return CategoryVisual(icon: icon, color: color);
}

CategoryVisual _inferCategoryVisual(String rawName, TxType type) {
  final name = rawName.trim().toLowerCase();
  if (name.contains('makan') ||
      name.contains('food') ||
      name.contains('minum') ||
      name.contains('kopi') ||
      name.contains('kuliner')) {
    return const CategoryVisual(
      icon: Icons.restaurant_rounded,
      color: Color(0xFFEA7B2D),
    );
  }
  if (name.contains('transport') ||
      name.contains('bensin') ||
      name.contains('ojek') ||
      name.contains('parkir')) {
    return const CategoryVisual(
      icon: Icons.directions_car_rounded,
      color: Color(0xFF2F6FED),
    );
  }
  if (name.contains('belanja') || name.contains('shop')) {
    return const CategoryVisual(
      icon: Icons.shopping_bag_rounded,
      color: Color(0xFF7C5DFA),
    );
  }
  if (name.contains('tagihan') ||
      name.contains('bill') ||
      name.contains('listrik') ||
      name.contains('internet') ||
      name.contains('sewa')) {
    return const CategoryVisual(
      icon: Icons.receipt_long_rounded,
      color: Color(0xFFD99B16),
    );
  }
  if (name.contains('hiburan') ||
      name.contains('entertain') ||
      name.contains('nonton') ||
      name.contains('game')) {
    return const CategoryVisual(
      icon: Icons.movie_rounded,
      color: Color(0xFFE45B64),
    );
  }
  if (name.contains('kesehatan') ||
      name.contains('health') ||
      name.contains('obat') ||
      name.contains('dokter')) {
    return const CategoryVisual(
      icon: Icons.medical_services_rounded,
      color: Color(0xFFE45B64),
    );
  }
  if (name.contains('pendidikan') ||
      name.contains('educat') ||
      name.contains('kuliah') ||
      name.contains('kursus') ||
      name.contains('buku')) {
    return const CategoryVisual(
      icon: Icons.school_rounded,
      color: Color(0xFF20B8A6),
    );
  }
  if (name.contains('gaji') ||
      name.contains('salary') ||
      name.contains('upah')) {
    return const CategoryVisual(
      icon: Icons.payments_rounded,
      color: AppColors.income,
    );
  }
  if (name.contains('bonus') ||
      name.contains('hadiah') ||
      name.contains('gift')) {
    return const CategoryVisual(
      icon: Icons.card_giftcard_rounded,
      color: Color(0xFF20B8A6),
    );
  }
  if (name.contains('invest') ||
      name.contains('dividen') ||
      name.contains('saham')) {
    return const CategoryVisual(
      icon: Icons.trending_up_rounded,
      color: AppColors.income,
    );
  }

  return type == TxType.income
      ? const CategoryVisual(
          icon: Icons.arrow_downward_rounded,
          color: AppColors.income,
        )
      : const CategoryVisual(
          icon: Icons.category_rounded,
          color: AppColors.expense,
        );
}

CategoryVisual _inferGoalVisual(String rawName) {
  final name = rawName.trim().toLowerCase();
  if (name.contains('darurat') || name.contains('emergency')) {
    return const CategoryVisual(
      icon: Icons.health_and_safety_rounded,
      color: Color(0xFFE45B64),
    );
  }
  if (name.contains('laptop') ||
      name.contains('hp') ||
      name.contains('komputer') ||
      name.contains('gadget')) {
    return const CategoryVisual(
      icon: Icons.laptop_mac_rounded,
      color: Color(0xFF2F6FED),
    );
  }
  if (name.contains('rumah') ||
      name.contains('tanah') ||
      name.contains('kost')) {
    return const CategoryVisual(
      icon: Icons.home_rounded,
      color: Color(0xFFEA7B2D),
    );
  }
  if (name.contains('mobil') ||
      name.contains('motor') ||
      name.contains('kendaraan')) {
    return const CategoryVisual(
      icon: Icons.directions_car_rounded,
      color: Color(0xFF7C5DFA),
    );
  }
  if (name.contains('libur') ||
      name.contains('travel') ||
      name.contains('wisata') ||
      name.contains('umrah')) {
    return const CategoryVisual(
      icon: Icons.flight_takeoff_rounded,
      color: Color(0xFF20B8A6),
    );
  }
  if (name.contains('nikah') || name.contains('wedding')) {
    return const CategoryVisual(
      icon: Icons.favorite_rounded,
      color: Color(0xFFE45B64),
    );
  }
  if (name.contains('kuliah') ||
      name.contains('sekolah') ||
      name.contains('studi')) {
    return const CategoryVisual(
      icon: Icons.school_rounded,
      color: Color(0xFF2F6FED),
    );
  }
  return const CategoryVisual(icon: Icons.flag_rounded, color: AppColors.teal);
}
