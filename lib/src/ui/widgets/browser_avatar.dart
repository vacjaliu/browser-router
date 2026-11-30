import 'package:flutter/material.dart';

import '../../core/theme/browser_brand_registry.dart';
import '../../models/models.dart';

/// Renders a browser icon: clipped native icon on Android, or a branded gradient
/// badge from [BrowserBrandRegistry] on iOS / built-in targets.
class BrowserAvatar extends StatelessWidget {
  const BrowserAvatar({super.key, required this.browser, this.size = 46});

  final BrowserInfo browser;
  final double size;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.27);
    final icon = browser.icon;
    if (icon != null) {
      return ClipRRect(
        borderRadius: radius,
        child: Image.memory(
          icon,
          width: size,
          height: size,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        ),
      );
    }

    final brand = BrowserBrandRegistry.lookup(browser.id);
    final fallback =
        Colors.primaries[browser.name.hashCode.abs() % Colors.primaries.length];
    final c1 = brand?.startColor ?? fallback;
    final c2 = brand?.endColor ?? fallback;
    final letter =
        browser.name.isEmpty ? '?' : browser.name.characters.first.toUpperCase();

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [c1, c2],
        ),
        borderRadius: radius,
      ),
      alignment: Alignment.center,
      child: brand?.icon != null
          ? Icon(brand!.icon, color: Colors.white, size: size * 0.56)
          : Text(
              letter,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: size * 0.44,
              ),
            ),
    );
  }
}
