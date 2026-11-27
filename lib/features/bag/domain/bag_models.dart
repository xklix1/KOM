import 'package:flutter/material.dart';
import 'package:kom/core/constants/game_assets.dart';
import 'package:kom/core/theme/app_colors.dart';
import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

enum BagItemCategory {
  all('all'),
  speedup('speedup'),
  resource('resource'),
  shield('shield'),
  vip('vip'),
  hero('hero'),
  crystal('crystal'),
  utility('utility');

  const BagItemCategory(this.key);

  final String key;

  String label({required bool isArabic}) {
    switch (this) {
      case BagItemCategory.all:
        return isArabic ? 'الكل' : 'All';
      case BagItemCategory.speedup:
        return isArabic ? 'المسرعات' : 'Speedups';
      case BagItemCategory.resource:
        return isArabic ? 'الموارد' : 'Resources';
      case BagItemCategory.shield:
        return isArabic ? 'الدروع' : 'Shields';
      case BagItemCategory.vip:
        return isArabic ? 'أوسمة VIP' : 'VIP';
      case BagItemCategory.hero:
        return isArabic ? 'الأبطال' : 'Heroes';
      case BagItemCategory.crystal:
        return isArabic ? 'الكريستال' : 'Crystals';
      case BagItemCategory.utility:
        return isArabic ? 'الخريطة' : 'Utility';
    }
  }

  static BagItemCategory fromKey(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    for (final BagItemCategory c in BagItemCategory.values) {
      if (c.key == clean) {
        return c;
      }
    }
    return BagItemCategory.resource;
  }
}

enum BagItemRarity {
  common('common'),
  rare('rare'),
  epic('epic'),
  legendary('legendary');

  const BagItemRarity(this.key);

  final String key;

  Color get borderColor {
    switch (this) {
      case BagItemRarity.common:
        return const Color(0xFF7B8FA6);
      case BagItemRarity.rare:
        return AppColors.neonTechAccent;
      case BagItemRarity.epic:
        return const Color(0xFFB36BFF);
      case BagItemRarity.legendary:
        return AppColors.goldBright;
    }
  }

  String label({required bool isArabic}) {
    switch (this) {
      case BagItemRarity.common:
        return isArabic ? 'شائع' : 'Common';
      case BagItemRarity.rare:
        return isArabic ? 'نادر' : 'Rare';
      case BagItemRarity.epic:
        return isArabic ? 'ملحمي' : 'Epic';
      case BagItemRarity.legendary:
        return isArabic ? 'أسطوري' : 'Legendary';
    }
  }

  static BagItemRarity fromKey(String? raw) {
    final String clean = (raw ?? '').trim().toLowerCase();
    for (final BagItemRarity r in BagItemRarity.values) {
      if (r.key == clean) {
        return r;
      }
    }
    return BagItemRarity.common;
  }
}

class BagItemDefinition {
  const BagItemDefinition({
    required this.itemKey,
    required this.category,
    required this.nameAr,
    required this.nameEn,
    required this.descriptionAr,
    required this.descriptionEn,
    required this.effectType,
    required this.effectValue,
    required this.rarity,
    this.sortOrder = 0,
    this.isUsable = true,
  });

  final String itemKey;
  final BagItemCategory category;
  final String nameAr;
  final String nameEn;
  final String descriptionAr;
  final String descriptionEn;
  final String effectType;
  final int effectValue;
  final BagItemRarity rarity;
  final int sortOrder;
  final bool isUsable;

  IconData get icon {
    switch (effectType) {
      case 'speedup_seconds':
        return LucideIcons.zap;
      case 'grant_cash':
        return LucideIcons.coins;
      case 'grant_food':
        return LucideIcons.wheat;
      case 'grant_iron':
        return LucideIcons.hammer;
      case 'grant_oil':
        return LucideIcons.droplet;
      case 'peace_shield_hours':
        return LucideIcons.shieldCheck;
      case 'vip_points':
        return LucideIcons.crown;
      case 'hero_xp_future':
        return LucideIcons.bookOpen;
      case 'crystal_future':
        return LucideIcons.gem;
      case 'relocate_city':
        return LucideIcons.compass;
      default:
        return LucideIcons.package;
    }
  }

  String? get assetPath => GameAssets.bagItemAsset(itemKey);

  Color get accentColor {
    switch (effectType) {
      case 'speedup_seconds':
        return AppColors.neonTechAccent;
      case 'grant_cash':
        return AppColors.statusSuccess;
      case 'grant_food':
        return const Color(0xFF8CD959);
      case 'grant_iron':
        return const Color(0xFF9FB4CC);
      case 'grant_oil':
        return AppColors.statusWarning;
      case 'peace_shield_hours':
        return AppColors.statusInfo;
      case 'vip_points':
        return AppColors.goldBright;
      default:
        return rarity.borderColor;
    }
  }

  factory BagItemDefinition.fromJson(Map<Object?, Object?> raw) {
    return BagItemDefinition(
      itemKey: _readString(raw, const <String>['item_key']) ?? '',
      category: BagItemCategory.fromKey(
        _readString(raw, const <String>['category']),
      ),
      nameAr: _readString(raw, const <String>['name_ar']) ?? '',
      nameEn: _readString(raw, const <String>['name_en']) ?? '',
      descriptionAr:
          _readString(raw, const <String>['description_ar']) ?? '',
      descriptionEn:
          _readString(raw, const <String>['description_en']) ?? '',
      effectType: _readString(raw, const <String>['effect_type']) ?? '',
      effectValue: _readInt(raw, const <String>['effect_value']) ?? 0,
      rarity: BagItemRarity.fromKey(
        _readString(raw, const <String>['rarity']),
      ),
      sortOrder: _readInt(raw, const <String>['sort_order']) ?? 0,
      isUsable: _readBool(raw, const <String>['is_usable']) ?? true,
    );
  }
}

class PlayerBagItem {
  const PlayerBagItem({
    required this.itemKey,
    required this.quantity,
    this.updatedAt,
  });

  final String itemKey;
  final int quantity;
  final DateTime? updatedAt;

  factory PlayerBagItem.fromJson(Map<Object?, Object?> raw) {
    return PlayerBagItem(
      itemKey: _readString(raw, const <String>['item_key']) ?? '',
      quantity: _readInt(raw, const <String>['quantity']) ?? 0,
      updatedAt: _readDateTime(raw, const <String>['updated_at']),
    );
  }
}

class BagSnapshot {
  const BagSnapshot({
    required this.profile,
    required this.items,
    required this.catalog,
    this.usedItemKey,
    this.usedQuantity,
    this.completedTarget = false,
  });

  final PlayerProfile profile;
  final List<PlayerBagItem> items;
  final List<BagItemDefinition> catalog;
  final String? usedItemKey;
  final int? usedQuantity;
  final bool completedTarget;
}

class BagState {
  const BagState({
    this.isLoading = false,
    this.isMutating = false,
    this.profile,
    this.items = const <PlayerBagItem>[],
    this.catalog = const <BagItemDefinition>[],
    this.isOffline = false,
    this.errorMessage,
    this.feedbackMessage,
  });

  final bool isLoading;
  final bool isMutating;
  final PlayerProfile? profile;
  final List<PlayerBagItem> items;
  final List<BagItemDefinition> catalog;
  final bool isOffline;
  final String? errorMessage;
  final String? feedbackMessage;

  int get totalItemCount =>
      items.fold<int>(0, (int sum, PlayerBagItem item) => sum + item.quantity);

  int quantityOf(String itemKey) {
    for (final PlayerBagItem item in items) {
      if (item.itemKey == itemKey) {
        return item.quantity;
      }
    }
    return 0;
  }

  List<PlayerBagItem> get speedupItems {
    final Map<String, BagItemDefinition> defs = <String, BagItemDefinition>{
      for (final BagItemDefinition d in catalog) d.itemKey: d,
    };
    return items.where((PlayerBagItem item) {
      if (item.quantity <= 0) return false;
      final BagItemDefinition? def = defs[item.itemKey];
      return def?.effectType == 'speedup_seconds';
    }).toList();
  }

  BagState copyWith({
    bool? isLoading,
    bool? isMutating,
    PlayerProfile? profile,
    List<PlayerBagItem>? items,
    List<BagItemDefinition>? catalog,
    bool? isOffline,
    String? errorMessage,
    bool clearErrorMessage = false,
    String? feedbackMessage,
    bool clearFeedbackMessage = false,
  }) {
    return BagState(
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      profile: profile ?? this.profile,
      items: items ?? this.items,
      catalog: catalog ?? this.catalog,
      isOffline: isOffline ?? this.isOffline,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
      feedbackMessage: clearFeedbackMessage
          ? null
          : (feedbackMessage ?? this.feedbackMessage),
    );
  }
}

Object? _firstPresent(Map<Object?, Object?> raw, List<String> keys) {
  for (final String key in keys) {
    if (raw.containsKey(key) && raw[key] != null) {
      return raw[key];
    }
  }
  return null;
}

String? _readString(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value == null) return null;
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}

bool? _readBool(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final String lower = value.trim().toLowerCase();
    if (lower == 'true' || lower == '1') return true;
    if (lower == 'false' || lower == '0') return false;
  }
  return null;
}

int? _readInt(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) {
    return int.tryParse(value.trim()) ?? double.tryParse(value.trim())?.toInt();
  }
  return null;
}

DateTime? _readDateTime(Map<Object?, Object?> raw, List<String> keys) {
  final Object? value = _firstPresent(raw, keys);
  if (value is DateTime) return value.toUtc();
  if (value is String) return DateTime.tryParse(value.trim())?.toUtc();
  return null;
}
