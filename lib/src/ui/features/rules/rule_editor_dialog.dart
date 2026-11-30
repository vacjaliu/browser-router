import 'package:flutter/material.dart';

import '../../../core/routing/pattern_utils.dart';
import '../../../models/models.dart';
import '../../../state/app_state.dart';
import '../../widgets/browser_avatar.dart';

/// Modal dialog for creating or editing a [Rule].
class RuleEditorDialog extends StatefulWidget {
  const RuleEditorDialog({super.key, required this.state, this.rule});

  final AppState state;
  final Rule? rule;

  @override
  State<RuleEditorDialog> createState() => _RuleEditorDialogState();
}

class _RuleEditorDialogState extends State<RuleEditorDialog> {
  late final TextEditingController _ctrl =
      TextEditingController(text: widget.rule?.pattern ?? '');
  late String? _browserId = widget.rule?.browserId ??
      (widget.state.browsers.isNotEmpty ? widget.state.browsers.first.id : null);
  late bool _enabled = widget.rule?.enabled ?? true;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalized = normalizePattern(_ctrl.text);
    final browsers = widget.state.browsers;
    final ids = browsers.map((b) => b.id).toSet();
    final canSave = normalized != null && _browserId != null;

    return AlertDialog(
      title: Text(
        widget.rule == null ? '添加规则' : '编辑规则',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _ctrl,
              autofocus: widget.rule == null,
              autocorrect: false,
              keyboardType: TextInputType.url,
              decoration: InputDecoration(
                labelText: '域名或路径',
                hintText: 'example.com',
                helperText: normalized == null
                    ? '例：t.co、github.com、*.google.com、x.com/elonmusk'
                    : '将匹配：$normalized 及其子域名',
                helperMaxLines: 2,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _browserId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '用此浏览器打开'),
              items: [
                for (final b in browsers)
                  DropdownMenuItem(
                    value: b.id,
                    child: Row(children: [
                      BrowserAvatar(browser: b, size: 24),
                      const SizedBox(width: 10),
                      Expanded(child: Text(b.name, overflow: TextOverflow.ellipsis)),
                    ]),
                  ),
                if (_browserId != null && !ids.contains(_browserId))
                  DropdownMenuItem(
                    value: _browserId,
                    child: Text('${widget.rule?.browserName ?? _browserId}（未安装）'),
                  ),
              ],
              onChanged: (v) => setState(() => _browserId = v),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('启用规则'),
              value: _enabled,
              onChanged: (v) => setState(() => _enabled = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: canSave
              ? () => Navigator.pop(
                    context,
                    Rule(
                      id: widget.rule?.id ?? newId(),
                      pattern: normalized,
                      browserId: _browserId!,
                      browserName: widget.rule?.browserName,
                      enabled: _enabled,
                    ),
                  )
              : null,
          child: const Text('保存'),
        ),
      ],
    );
  }
}
