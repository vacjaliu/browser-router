import 'package:flutter/material.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../widgets/browser_avatar.dart';
import '../../widgets/ui_kit.dart';
import 'custom_browser_dialog.dart';

/// Displays detected browsers and (on iOS) user-defined custom URL-scheme browsers.
class BrowsersTab extends StatelessWidget {
  const BrowsersTab({super.key, required this.state});

  final AppState state;

  Future<void> _editCustom(BuildContext context, [CustomBrowser? existing]) async {
    final result = await showDialog<CustomBrowser>(
      context: context,
      builder: (_) => CustomBrowserDialog(
        existing: existing,
        isMacOS: state.info?.isMacOS ?? false,
      ),
    );
    if (result == null) return;
    final list = [...state.customBrowsers];
    final i = list.indexWhere((b) => b.id == result.id);
    if (i >= 0) {
      list[i] = result;
    } else {
      list.add(result);
    }
    await state.saveCustomBrowsers(list);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isIOS = state.info?.isIOS ?? false;
    final isMacOS = state.info?.isMacOS ?? false;
    final supportsCustom = state.info?.supportsCustomBrowsers ?? isIOS;
    final detected = state.browsers.where((b) => !b.isCustom).toList();

    return RefreshIndicator(
      onRefresh: state.refresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
        children: [
          SectionHeader(
            title: isIOS ? '检测到的浏览器' : '已安装的浏览器',
            subtitle: isIOS
                ? 'iOS 通过 URL Scheme 探测常见浏览器，未列出的可在下方手动添加'
                : isMacOS
                    ? '自动发现系统已安装浏览器及常见指纹浏览器，未列出或需指定配置可在下方添加'
                    : '安装新浏览器后下拉刷新即可显示',
            trailing: StatusPill(label: '${detected.length} 个'),
          ),
          if (detected.isEmpty)
            const SurfaceCard(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('没有检测到其他浏览器')),
            )
          else
            SurfaceCard(
              child: Column(
                children: [
                  for (var i = 0; i < detected.length; i++) ...[
                    if (i > 0) const CardDivider(),
                    _BrowserRow(
                      browser: detected[i],
                      ruleCount: state.rules
                          .where((r) => r.browserId == detected[i].id)
                          .length,
                    ),
                  ],
                ],
              ),
            ),
          if (supportsCustom) ...[
            const SizedBox(height: 24),
            SectionHeader(
              title: isMacOS ? '自定义 / 指纹浏览器' : '自定义浏览器',
              subtitle: isMacOS
                  ? '支持 .app 路径（如 /Applications/AdsPower Global.app）、URL Scheme 或含 {url} 的命令/脚本（如指定 Chrome Profile 或指纹浏览器环境）'
                  : '通过 URL 模板唤起任意 App（如 quark://{url}），'
                      '支持 {url}、{url_encoded}、{url_noscheme}',
              trailing: TextButton.icon(
                onPressed: () => _editCustom(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('添加'),
              ),
            ),
            if (state.customBrowsers.isEmpty)
              SurfaceCard(
                padding: const EdgeInsets.all(20),
                child: Text(
                  '暂无自定义浏览器，点击右上角「添加」配置',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              SurfaceCard(
                child: Column(
                  children: [
                    for (var i = 0; i < state.customBrowsers.length; i++) ...[
                      if (i > 0) const CardDivider(),
                      _CustomBrowserRow(
                        browser: state.customBrowsers[i],
                        onTap: () => _editCustom(context, state.customBrowsers[i]),
                        onDelete: () => state.saveCustomBrowsers(
                          state.customBrowsers
                              .where((x) => x.id != state.customBrowsers[i].id)
                              .toList(),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _BrowserRow extends StatelessWidget {
  const _BrowserRow({required this.browser, required this.ruleCount});

  final BrowserInfo browser;
  final int ruleCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          BrowserAvatar(browser: browser, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  browser.name,
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 2),
                Text(
                  browser.kind == BrowserKind.builtin
                      ? '先在内置页面打开并跟随跳转，再按目标域名规则自动路由'
                      : browser.id,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(
            label: '$ruleCount 条规则',
            color: ruleCount > 0
                ? theme.colorScheme.primary
                : theme.colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

class _CustomBrowserRow extends StatelessWidget {
  const _CustomBrowserRow({
    required this.browser,
    required this.onTap,
    required this.onDelete,
  });

  final CustomBrowser browser;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            BrowserAvatar(
              browser: BrowserInfo(
                id: browser.id,
                name: browser.name,
                kind: BrowserKind.browser,
              ),
              size: 40,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    browser.name,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    browser.template,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded, size: 20),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}
