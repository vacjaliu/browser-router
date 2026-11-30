import 'package:flutter/material.dart';

import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../widgets/ui_kit.dart';
import 'link_tester_card.dart';
import 'rule_editor_dialog.dart';
import 'rule_tile.dart';

/// Main Rules tab: quick link tester + domain rule list.
class RulesTab extends StatelessWidget {
  const RulesTab({
    super.key,
    required this.state,
    required this.onOpenChooser,
  });

  final AppState state;
  final ValueChanged<String> onOpenChooser;

  Future<void> _edit(BuildContext context, [Rule? rule]) async {
    final result = await showDialog<Rule>(
      context: context,
      builder: (_) => RuleEditorDialog(state: state, rule: rule),
    );
    if (result != null) await state.upsertRule(result);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rules = state.rules;
    final enabledCount = rules.where((r) => r.enabled).length;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: state.browsers.isEmpty ? null : () => _edit(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('添加规则'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
        children: [
          LinkTesterCard(state: state, onOpenChooser: onOpenChooser),
          const SizedBox(height: 22),
          SectionHeader(
            title: '域名规则',
            subtitle: '命中后直接拉起对应浏览器；默认包含子域名，更具体的规则优先',
            trailing: rules.isNotEmpty
                ? StatusPill(label: '$enabledCount / ${rules.length} 启用')
                : null,
          ),
          if (rules.isEmpty)
            SurfaceCard(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
              child: Column(
                children: [
                  const IconBadge(
                    icon: Icons.alt_route_rounded,
                    size: 54,
                    iconSize: 28,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '还没有域名规则',
                    style: theme.textTheme.titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '选择浏览器时打开「记住选择」，或点击右下角按钮添加规则',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            )
          else
            SurfaceCard(
              child: Column(
                children: [
                  for (var i = 0; i < rules.length; i++) ...[
                    if (i > 0) const CardDivider(),
                    Dismissible(
                      key: ValueKey(rules[i].id),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        color: theme.colorScheme.error,
                        child: Icon(
                          Icons.delete_outline_rounded,
                          color: theme.colorScheme.onError,
                        ),
                      ),
                      onDismissed: (_) {
                        final r = rules[i];
                        final index = state.rules.indexOf(r);
                        state.deleteRule(r);
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('已删除 ${r.pattern}'),
                          action: SnackBarAction(
                            label: '撤销',
                            onPressed: () => state.insertRuleAt(index, r),
                          ),
                        ));
                      },
                      child: RuleTile(
                        state: state,
                        rule: rules[i],
                        onTap: () => _edit(context, rules[i]),
                      ),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}
