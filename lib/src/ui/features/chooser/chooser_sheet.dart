import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/gateway/router_gateway.dart';
import '../../../core/routing/pattern_utils.dart';
import '../../../core/theme/app_theme.dart';
import '../../../models/models.dart';
import '../../widgets/ui_kit.dart';
import 'browser_grid.dart';

/// Bottom sheet allowing the user to choose a browser for [url] and optionally
/// save a domain rule for future links.
class ChooserSheet extends StatefulWidget {
  const ChooserSheet({
    super.key,
    required this.gateway,
    required this.url,
    required this.onDone,
  });

  final RouterGateway gateway;
  final String url;
  final VoidCallback onDone;

  @override
  State<ChooserSheet> createState() => _ChooserSheetState();
}

class _ChooserSheetState extends State<ChooserSheet> {
  List<BrowserInfo>? _browsers;
  bool _remember = false;
  late final List<String> _suggestions = suggestPatterns(widget.url);
  late String? _pattern = _suggestions.isNotEmpty ? _suggestions.first : null;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await widget.gateway.browsers(url: widget.url);
      if (mounted) setState(() => _browsers = list);
    } catch (e) {
      if (mounted) setState(() => _error = '读取浏览器列表失败：$e');
    }
  }

  Future<void> _pick(BrowserInfo b) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_remember && _pattern != null) {
        final rules = await widget.gateway.rules();
        rules.removeWhere((r) => r.pattern == _pattern);
        rules.add(Rule(
          id: newId(),
          pattern: _pattern!,
          browserId: b.id,
          browserName: b.name,
        ));
        await widget.gateway.saveRules(rules);
      }
      final ok = await widget.gateway.openUrl(widget.url, b.id);
      if (ok) {
        widget.onDone();
        return;
      }
      setState(() => _error = '无法用 ${b.name} 打开该链接');
    } catch (e) {
      setState(() => _error = '打开失败：$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final uri = Uri.tryParse(widget.url);
    final host = uri?.host.isNotEmpty == true ? uri!.host : widget.url;
    final browsers = _browsers;
    final mainList =
        browsers?.where((b) => b.kind != BrowserKind.app).toList() ?? [];
    final apps =
        browsers?.where((b) => b.kind == BrowserKind.app).toList() ?? [];

    return Container(
      decoration: BoxDecoration(
        color: context.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: context.borderColor, width: 1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.onSurfaceVariant
                            .withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _LinkPreviewBanner(host: host, url: widget.url),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.only(left: 2),
                    child: Text(
                      '选择浏览器',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (browsers == null && _error == null)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (mainList.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('没有检测到其他浏览器'),
                    )
                  else
                    BrowserGrid(browsers: mainList, onTap: _pick, enabled: !_busy),
                  if (apps.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: Text(
                        '用 App 打开',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 10),
                    BrowserGrid(browsers: apps, onTap: _pick, enabled: !_busy),
                  ],
                  const SizedBox(height: 12),
                  if (_suggestions.isNotEmpty)
                    _RememberRuleCard(
                      remember: _remember,
                      pattern: _pattern,
                      suggestions: _suggestions,
                      onRememberChanged: (v) => setState(() => _remember = v),
                      onPatternSelected: (p) => setState(() => _pattern = p),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        _error!,
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 44,
                    child: TextButton(
                      onPressed: widget.onDone,
                      style: TextButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: const Text('取消'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LinkPreviewBanner extends StatelessWidget {
  const _LinkPreviewBanner({required this.host, required this.url});

  final String host;
  final String url;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
      decoration: BoxDecoration(
        color: context.subtleSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        children: [
          const IconBadge(icon: Icons.link_rounded, size: 38, iconSize: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  host,
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  url,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '复制链接',
            icon: const Icon(Icons.copy_rounded, size: 19),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: url));
              if (context.mounted) {
                ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                  const SnackBar(content: Text('已复制链接')),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

class _RememberRuleCard extends StatelessWidget {
  const _RememberRuleCard({
    required this.remember,
    required this.pattern,
    required this.suggestions,
    required this.onRememberChanged,
    required this.onPatternSelected,
  });

  final bool remember;
  final String? pattern;
  final List<String> suggestions;
  final ValueChanged<bool> onRememberChanged;
  final ValueChanged<String> onPatternSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: context.subtleSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: Text(
              '记住选择',
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              remember
                  ? '以后 $pattern 的链接将直接用所选浏览器打开'
                  : '为这个域名创建自动路由规则',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            value: remember,
            onChanged: onRememberChanged,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            child: remember && suggestions.length > 1
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        for (final s in suggestions)
                          ChoiceChip(
                            label: Text(s),
                            selected: s == pattern,
                            onSelected: (_) => onPatternSelected(s),
                          ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}
