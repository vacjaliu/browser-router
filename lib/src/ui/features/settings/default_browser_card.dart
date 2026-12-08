import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../widgets/ui_kit.dart';

/// Highlighted status card guiding the user to set Browser Router as default.
class DefaultBrowserCard extends StatelessWidget {
  const DefaultBrowserCard({
    super.key,
    required this.isIOS,
    this.isMacOS = false,
    required this.isDefault,
    required this.onOpenSettings,
  });

  final bool isIOS;
  final bool isMacOS;
  final bool? isDefault;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = isDefault == true
        ? const Color(0xFF10B981)
        : theme.colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: context.isDark ? 0.22 : 0.11),
            accent.withValues(alpha: context.isDark ? 0.10 : 0.04),
          ],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: accent.withValues(alpha: context.isDark ? 0.35 : 0.25),
        ),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBadge(
                icon: isDefault == true
                    ? Icons.verified_rounded
                    : Icons.public_rounded,
                color: accent,
                size: 42,
                iconSize: 22,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  switch (isDefault) {
                    true => 'Browser Router 已是默认浏览器',
                    false => '尚未设为默认浏览器',
                    null => '默认浏览器',
                  },
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            isIOS
                ? '前往 设置 › App › 默认 App › 浏览器 App，选择 Browser Router。'
                    '（需要应用获得 Apple 默认浏览器授权，详见 README）'
                : isMacOS
                    ? '设为默认浏览器后，从微信、Slack、飞书、X 等桌面应用点开的链接都会先交给 Browser Router。'
                    : '设为默认浏览器后，从微信、X 等应用点开的链接都会先交给 Browser Router。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: onOpenSettings,
            child: Text(isIOS ? '打开系统设置' : '设为默认浏览器'),
          ),
        ],
      ),
    );
  }
}
