import 'package:flutter/material.dart';

import '../../../models/models.dart';
import '../../widgets/browser_avatar.dart';

/// 4-column responsive grid of browser or link-handler tiles.
class BrowserGrid extends StatelessWidget {
  const BrowserGrid({
    super.key,
    required this.browsers,
    required this.onTap,
    required this.enabled,
  });

  final List<BrowserInfo> browsers;
  final ValueChanged<BrowserInfo> onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(builder: (context, constraints) {
      const perRow = 4;
      final tileWidth = constraints.maxWidth / perRow;
      return Wrap(
        runSpacing: 4,
        children: [
          for (final b in browsers)
            SizedBox(
              width: tileWidth,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: enabled ? () => onTap(b) : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Column(
                    children: [
                      BrowserAvatar(browser: b, size: 48),
                      const SizedBox(height: 7),
                      Text(
                        b.name,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      if (b.isSystemDefault)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            '系统默认',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}
