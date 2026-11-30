import 'package:flutter/material.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../widgets/browser_avatar.dart';
import '../../widgets/ui_kit.dart';

/// Single row displaying a domain rule with its target browser and toggle switch.
class RuleTile extends StatelessWidget {
  const RuleTile({
    super.key,
    required this.state,
    required this.rule,
    required this.onTap,
  });

  final AppState state;
  final Rule rule;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final browser = state.browserById(rule.browserId);
    final missing = browser == null;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Opacity(
              opacity: rule.enabled ? 1 : 0.45,
              child: browser != null
                  ? BrowserAvatar(browser: browser, size: 40)
                  : const IconBadge(icon: Icons.help_outline_rounded, size: 40),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rule.pattern,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: rule.enabled
                          ? theme.colorScheme.onSurface
                          : theme.disabledColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    missing
                        ? '${state.browserName(rule)}（未安装，将弹出选择）'
                        : '→ ${browser.name}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: missing
                          ? theme.colorScheme.error
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch.adaptive(
              value: rule.enabled,
              onChanged: (v) => state.setRuleEnabled(rule, v),
            ),
          ],
        ),
      ),
    );
  }
}
