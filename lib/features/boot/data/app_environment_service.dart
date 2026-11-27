import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

class AppEnvironmentInfo {
  const AppEnvironmentInfo({
    required this.version,
    required this.isIos,
  });

  final String version;
  final bool isIos;
}

abstract class AppEnvironmentService {
  Future<AppEnvironmentInfo> load();
}

class PackageAppEnvironmentService implements AppEnvironmentService {
  const PackageAppEnvironmentService();

  @override
  Future<AppEnvironmentInfo> load() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    return AppEnvironmentInfo(
      version: info.version.trim().isEmpty ? '1.0.0' : info.version.trim(),
      isIos: defaultTargetPlatform == TargetPlatform.iOS,
    );
  }
}

final Provider<AppEnvironmentService> appEnvironmentServiceProvider =
    Provider<AppEnvironmentService>(
  (Ref ref) => const PackageAppEnvironmentService(),
);
