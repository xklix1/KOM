import 'dart:ui';

import 'package:kom/core/theme/app_colors.dart';

enum CityDistrictId {
  projectsCommerce,
  militaryUtility,
  rawResources,
}

class CityIslandSpec {
  const CityIslandSpec({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.shortLabelAr,
    required this.shortLabelEn,
    required this.center,
    required this.rx,
    required this.ry,
    required this.stepX,
    required this.stepY,
    required this.accentColor,
    required this.buildingKeys,
  });

  final CityDistrictId id;
  final String nameAr;
  final String nameEn;
  final String shortLabelAr;
  final String shortLabelEn;
  final Offset center;
  final double rx;
  final double ry;
  final double stepX;
  final double stepY;
  final Color accentColor;
  final List<String> buildingKeys;

  double normalizedDiamondMetric(Offset p) {
    return ((p.dx - center.dx).abs() / rx) + ((p.dy - center.dy).abs() / ry);
  }

  bool containsPlotCenter(Offset p, {double maxMetric = 0.70}) {
    return normalizedDiamondMetric(p) <= maxMetric;
  }

  Offset gridToWorld(double i, double j) {
    return Offset(
      center.dx + (i - j) * stepX,
      center.dy + (i + j) * stepY,
    );
  }

  ({double i, double j}) worldToGrid(Offset p) {
    final double u = (p.dx - center.dx) / stepX;
    final double v = (p.dy - center.dy) / stepY;
    return (i: (u + v) * 0.5, j: (v - u) * 0.5);
  }

  Path buildDiamondPath({double insetFactor = 1.0}) {
    final double scaledRx = rx * insetFactor;
    final double scaledRy = ry * insetFactor;
    return Path()
      ..moveTo(center.dx, center.dy - scaledRy)
      ..lineTo(center.dx + scaledRx, center.dy)
      ..lineTo(center.dx, center.dy + scaledRy)
      ..lineTo(center.dx - scaledRx, center.dy)
      ..close();
  }
}

class CityBridgeSpec {
  const CityBridgeSpec({
    required this.from,
    required this.to,
    required this.accentColor,
  });

  final Offset from;
  final Offset to;
  final Color accentColor;
}

final class CityDistrictLayout {
  const CityDistrictLayout._();

  static const double worldWidth = 3100.0;
  static const double worldHeight = 2620.0;
  static const Offset hqCenter = Offset(1550.0, 980.0);

  // Sector 1: Projects, Commerce, Industry & Parent HQ (20 buildings)
  static const CityIslandSpec projectsCommerceIsland = CityIslandSpec(
    id: CityDistrictId.projectsCommerce,
    nameAr: 'حي المشاريع والأعمال',
    nameEn: 'Projects & Commerce',
    shortLabelAr: 'المشاريع',
    shortLabelEn: 'Projects',
    center: Offset(1550.0, 980.0),
    rx: 1000.0,
    ry: 620.0,
    stepX: 155.0,
    stepY: 96.0,
    accentColor: AppColors.goldBright,
    buildingKeys: <String>[
      'parent_hq',
      'kiosk',
      'coffee_cart',
      'supermarket',
      'corporate_bank',
      'farm',
      'food_factory',
      'production_studio',
      'software_company',
      'shipping_company',
      'import_export',
      'solar_power',
      'car_factory',
      'chip_factory',
      'petrochemicals',
      'oil_refinery',
      'airport',
      'rocket_factory',
      'satellites',
      'space_station',
    ],
  );

  // Sector 2: Military Barracks, Research, Hospital & Support (10 buildings)
  static const CityIslandSpec militaryUtilityIsland = CityIslandSpec(
    id: CityDistrictId.militaryUtility,
    nameAr: 'الحي العسكري والمنشآت',
    nameEn: 'Military & Utility',
    shortLabelAr: 'العسكرية',
    shortLabelEn: 'Military',
    center: Offset(1190.0, 1620.0),
    rx: 960.0,
    ry: 600.0,
    stepX: 150.0,
    stepY: 94.0,
    accentColor: AppColors.neonTechAccent,
    buildingKeys: <String>[
      'research_center',
      'infantry_barracks',
      'snipers_barracks',
      'war_machines_barracks',
      'cargo_barracks',
      'hospital',
      'alliance_hq',
      'storage',
      'hr_office',
      'gear_workshop',
    ],
  );

  // Sector 3: Raw Resource Extraction & Gathering (3 buildings)
  static const CityIslandSpec rawResourcesIsland = CityIslandSpec(
    id: CityDistrictId.rawResources,
    nameAr: 'حي الموارد والطاقة',
    nameEn: 'Raw Resources',
    shortLabelAr: 'الموارد',
    shortLabelEn: 'Resources',
    center: Offset(1980.0, 1560.0),
    rx: 560.0,
    ry: 350.0,
    stepX: 150.0,
    stepY: 94.0,
    accentColor: AppColors.statusSuccess,
    buildingKeys: <String>[
      'grain_silo',
      'iron_foundry',
      'oil_extractor',
    ],
  );

  static const List<CityIslandSpec> islands = <CityIslandSpec>[
    projectsCommerceIsland,
    militaryUtilityIsland,
    rawResourcesIsland,
  ];

  static const List<CityBridgeSpec> bridges = <CityBridgeSpec>[
    CityBridgeSpec(
      from: Offset(1395.0, 1268.0),
      to: Offset(1190.0, 1432.0),
      accentColor: AppColors.goldBright,
    ),
    CityBridgeSpec(
      from: Offset(1705.0, 1268.0),
      to: Offset(1830.0, 1466.0),
      accentColor: AppColors.statusSuccess,
    ),
    CityBridgeSpec(
      from: Offset(1490.0, 1620.0),
      to: Offset(1830.0, 1466.0),
      accentColor: AppColors.neonTechAccent,
    ),
  ];

  static CityIslandSpec? islandForBuilding(String buildingKey) {
    for (final CityIslandSpec island in islands) {
      if (island.buildingKeys.contains(buildingKey)) {
        return island;
      }
    }
    return null;
  }

  static CityIslandSpec islandById(CityDistrictId id) {
    for (final CityIslandSpec island in islands) {
      if (island.id == id) {
        return island;
      }
    }
    return projectsCommerceIsland;
  }
}
