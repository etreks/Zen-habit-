enum AppVariant { zen, now }

/// Compile-time brand configuration shared across the unified Zen / Now codebase.
/// Both flavors share the exact same database schema, backup JSON format, sync,
/// and core features, differing only in visual design language and structure.
class AppBrand {
  static AppVariant current = AppVariant.zen;

  static bool get isNow => current == AppVariant.now;
  static bool get isZen => current == AppVariant.zen;

  static String get appName => isNow ? 'Now' : 'Zen';
  static String get tagline =>
      isNow ? 'Live life where it happens' : 'Conscious time';
  static String get apkChannel => isNow ? 'now' : 'generalized';
}
