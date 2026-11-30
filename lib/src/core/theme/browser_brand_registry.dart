import 'package:flutter/material.dart';

/// Visual brand styling for a browser badge when no native icon is available.
class BrowserBrand {
  const BrowserBrand({
    required this.startColor,
    required this.endColor,
    this.icon,
  });

  final Color startColor;
  final Color endColor;
  final IconData? icon;
}

/// Extensible registry mapping browser IDs to [BrowserBrand]s.
/// New browsers can be registered via [register] without editing UI widgets.
class BrowserBrandRegistry {
  BrowserBrandRegistry._();

  static final Map<String, BrowserBrand> _brands = {
    'safari': const BrowserBrand(
      startColor: Color(0xFF38BDF8),
      endColor: Color(0xFF2563EB),
      icon: Icons.explore_rounded,
    ),
    'chrome': const BrowserBrand(
      startColor: Color(0xFF34D399),
      endColor: Color(0xFF059669),
    ),
    'edge': const BrowserBrand(
      startColor: Color(0xFF22D3EE),
      endColor: Color(0xFF0284C7),
    ),
    'firefox': const BrowserBrand(
      startColor: Color(0xFFFB923C),
      endColor: Color(0xFFEA580C),
    ),
    'firefox-focus': const BrowserBrand(
      startColor: Color(0xFFA78BFA),
      endColor: Color(0xFF7C3AED),
    ),
    'brave': const BrowserBrand(
      startColor: Color(0xFFFB7185),
      endColor: Color(0xFFE11D48),
    ),
    'duckduckgo': const BrowserBrand(
      startColor: Color(0xFFF97316),
      endColor: Color(0xFFDC2626),
    ),
    'opera': const BrowserBrand(
      startColor: Color(0xFFF43F5E),
      endColor: Color(0xFFBE123C),
    ),
    'yandex': const BrowserBrand(
      startColor: Color(0xFFEF4444),
      endColor: Color(0xFFB91C1C),
    ),
    'qq': const BrowserBrand(
      startColor: Color(0xFF3B82F6),
      endColor: Color(0xFF1D4ED8),
    ),
    'uc': const BrowserBrand(
      startColor: Color(0xFFF59E0B),
      endColor: Color(0xFFD97706),
    ),
    'builtin': const BrowserBrand(
      startColor: Color(0xFF6366F1),
      endColor: Color(0xFF2563EB),
      icon: Icons.alt_route_rounded,
    ),
    'browser_router:self': const BrowserBrand(
      startColor: Color(0xFF6366F1),
      endColor: Color(0xFF2563EB),
      icon: Icons.alt_route_rounded,
    ),
  };

  static BrowserBrand? lookup(String browserId) => _brands[browserId];

  static void register(String browserId, BrowserBrand brand) {
    _brands[browserId] = brand;
  }
}
