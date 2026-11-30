import 'package:flutter/material.dart';

import '../../../core/routing/pattern_utils.dart';
import '../../../core/theme/app_theme.dart';
import '../../../state/app_state.dart';
import '../../widgets/ui_kit.dart';

/// Card allowing the user to paste any URL to test rule matching or launch
/// the browser chooser directly.
class LinkTesterCard extends StatefulWidget {
  const LinkTesterCard({
    super.key,
    required this.state,
    required this.onOpenChooser,
  });

  final AppState state;
  final ValueChanged<String> onOpenChooser;

  @override
  State<LinkTesterCard> createState() => _LinkTesterCardState();
}

class _LinkTesterCardState extends State<LinkTesterCard> {
  final _ctrl = TextEditingController();
  String? _result;
  bool _matched = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _test() async {
    final url = extractUrl(_ctrl.text);
    if (url == null) {
      setState(() {
        _matched = false;
        _result = '请输入有效的链接';
      });
      return;
    }
    final rule = await widget.state.gateway.matchRule(url);
    if (!mounted) return;
    final fallback = widget.state.fallbackBrowser;
    setState(() {
      _matched = rule != null || fallback != null;
      _result = rule != null
          ? '匹配「${rule.pattern}」→ ${widget.state.browserName(rule)}'
          : fallback != null
              ? '未命中规则 → 将使用兜底浏览器：${fallback.name}'
              : '没有匹配的规则 → 将弹出浏览器选择';
    });
  }

  void _open() {
    final url = extractUrl(_ctrl.text);
    if (url == null) {
      setState(() {
        _matched = false;
        _result = '请输入有效的链接';
      });
      return;
    }
    FocusScope.of(context).unfocus();
    widget.onOpenChooser(url);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _ctrl,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText: '粘贴或输入链接，测试路由规则…',
              prefixIcon: Icon(Icons.link_rounded, size: 20),
            ),
            onSubmitted: (_) => _open(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _test,
                  icon: const Icon(Icons.search_rounded, size: 18),
                  label: const Text('测试规则'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _open,
                  icon: const Icon(Icons.open_in_new_rounded, size: 17),
                  label: const Text('打开…'),
                ),
              ),
            ],
          ),
          if (_result != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: (_matched
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant)
                    .withValues(alpha: context.isDark ? 0.16 : 0.08),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                children: [
                  Icon(
                    _matched
                        ? Icons.check_circle_outline_rounded
                        : Icons.info_outline_rounded,
                    size: 16,
                    color: _matched
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _result!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w500,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
