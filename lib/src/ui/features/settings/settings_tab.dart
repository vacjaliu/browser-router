import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../widgets/browser_avatar.dart';
import '../../widgets/ui_kit.dart';
import 'default_browser_card.dart';

/// Settings tab: default browser status, redirect-resolver preference,
/// usage tips, and JSON rule import/export.
class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key, required this.state});

  final AppState state;

  Future<void> _export(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: Rule.listToJson(state.rules)));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已复制 ${state.rules.length} 条规则到剪贴板')),
      );
    }
  }

  Future<void> _import(BuildContext context) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    List<Rule> imported;
    try {
      imported = Rule.listFromJson(data?.text);
    } catch (_) {
      imported = [];
    }
    if (!context.mounted) return;
    if (imported.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('剪贴板中没有有效的规则 JSON')),
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导入规则'),
        content: Text('导入 ${imported.length} 条规则？相同域名的规则会被覆盖。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('取消')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('导入')),
        ],
      ),
    );
    if (ok != true) return;
    final patterns = imported.map((r) => r.pattern).toSet();
    await state.replaceRules([
      ...imported,
      ...state.rules.where((r) => !patterns.contains(r.pattern)),
    ]);
  }

  Future<void> _pickFallback(BuildContext context) async {
    final candidates = state.fallbackCandidates;
    final current = state.fallbackBrowserId;
    final selected = await showModalBottomSheet<String?>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(
                '选择兜底浏览器',
                style: Theme.of(ctx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            ListTile(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
              leading: const IconBadge(icon: Icons.touch_app_outlined, size: 38),
              title: const Text('每次弹出选择面板'),
              subtitle: const Text('不设兜底，未命中规则时手动选择'),
              trailing: current == null
                  ? Icon(Icons.check_rounded,
                      color: Theme.of(ctx).colorScheme.primary)
                  : null,
              onTap: () => Navigator.pop(ctx, ''),
            ),
            for (final b in candidates)
              ListTile(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                leading: BrowserAvatar(browser: b, size: 38),
                title: Text(b.name),
                trailing: current == b.id
                    ? Icon(Icons.check_rounded,
                        color: Theme.of(ctx).colorScheme.primary)
                    : null,
                onTap: () => Navigator.pop(ctx, b.id),
              ),
          ],
        ),
      ),
    );
    if (selected == null) return;
    await state.setFallbackBrowserId(selected.isEmpty ? null : selected);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final info = state.info;
    final isIOS = info?.isIOS ?? false;
    final fallback = state.fallbackBrowser;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
      children: [
        DefaultBrowserCard(
          isIOS: isIOS,
          isMacOS: info?.isMacOS ?? false,
          isDefault: info?.isDefaultBrowser,
          onOpenSettings: state.gateway.openDefaultBrowserSettings,
        ),
        const SizedBox(height: 22),
        const SectionHeader(title: '路由行为'),
        SurfaceCard(
          child: Column(
            children: [
              InkWell(
                onTap: () => _pickFallback(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      fallback != null
                          ? BrowserAvatar(browser: fallback, size: 38)
                          : const IconBadge(icon: Icons.open_in_browser_rounded),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '兜底浏览器',
                              style: theme.textTheme.bodyMedium
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              fallback != null
                                  ? '未命中规则（含短链解析后）时自动用 ${fallback.name} 打开'
                                  : '未设置（未命中规则时弹出选择面板）',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(label: fallback?.name ?? '每次询问'),
                    ],
                  ),
                ),
              ),
              const CardDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    const IconBadge(icon: Icons.alt_route_rounded),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '解析后未命中规则时自动弹出选择',
                            style: theme.textTheme.bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '仅在未设置兜底浏览器时生效',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Switch.adaptive(
                      value: state.autoPromptAfterResolve,
                      onChanged: state.setAutoPromptAfterResolve,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const SectionHeader(title: '使用提示'),
        SurfaceCard(
          child: Column(
            children: [
              const _TipRow(
                icon: Icons.alt_route_rounded,
                title: '短链解析与二次路由（如 t.co）',
                body: '把短链域名（例如 t.co）的规则设为「内置解析跳转」，再为真实目标域名分别设置对应浏览器。'
                    '点击短链时会先跟随跳转，解析出真实网址后自动拉起对应浏览器。',
              ),
              const CardDivider(),
              const _TipRow(
                icon: Icons.chat_bubble_outline_rounded,
                title: '微信',
                body: '微信默认在内置页面打开链接。点击右上角「···」→「在默认浏览器打开」，即可交给 Browser Router。',
              ),
              const CardDivider(),
              _TipRow(
                icon: Icons.alternate_email_rounded,
                title: 'X / Twitter',
                body: isIOS
                    ? 'X 默认用内置浏览器打开，可在内置浏览器里点击 Safari/分享图标改为外部打开。'
                    : '可在 X 的「设置 › 无障碍、显示和语言 › 显示」中关闭「使用应用内浏览器」。',
              ),
              const CardDivider(),
              const _TipRow(
                icon: Icons.share_outlined,
                title: '分享链接',
                body: '在任何应用中把链接分享给 Browser Router（Android 分享菜单 / iOS 快捷指令 browserrouter://open?url=…）。',
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        const SectionHeader(title: '数据备份'),
        SurfaceCard(
          child: Column(
            children: [
              _ActionRow(
                icon: Icons.upload_outlined,
                title: '导出规则',
                subtitle: '复制为 JSON，可在另一台设备导入',
                onTap: () => _export(context),
              ),
              const CardDivider(),
              _ActionRow(
                icon: Icons.download_outlined,
                title: '从剪贴板导入规则',
                subtitle: '覆盖相同域名的规则',
                onTap: () => _import(context),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: Text(
            'Browser Router 1.1.0',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
        ),
      ],
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.icon, required this.title, required this.body});

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconBadge(icon: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            IconBadge(icon: icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
