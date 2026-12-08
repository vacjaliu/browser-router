import 'package:flutter/material.dart';

import '../../../models/models.dart';

/// Modal dialog for adding or editing a custom browser / fingerprint profile.
class CustomBrowserDialog extends StatefulWidget {
  const CustomBrowserDialog({super.key, this.existing, this.isMacOS = false});

  final CustomBrowser? existing;
  final bool isMacOS;

  @override
  State<CustomBrowserDialog> createState() => _CustomBrowserDialogState();
}

class _CustomBrowserDialogState extends State<CustomBrowserDialog> {
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _template =
      TextEditingController(text: widget.existing?.template ?? '');

  @override
  void dispose() {
    _name.dispose();
    _template.dispose();
    super.dispose();
  }

  bool get _valid {
    final name = _name.text.trim();
    final tpl = _template.text.trim();
    if (name.isEmpty || tpl.isEmpty) return false;
    final hasPlaceholder = tpl.contains(RegExp(r'\{url(_encoded|_noscheme)?\}'));
    if (widget.isMacOS) {
      // Allow direct .app paths, URL schemes, or CLI/script commands containing {url}.
      final isAppPath = tpl.startsWith('/') && tpl.endsWith('.app');
      return isAppPath || hasPlaceholder;
    }
    return tpl.contains('://') && hasPlaceholder;
  }

  @override
  Widget build(BuildContext context) {
    final isMacOS = widget.isMacOS;
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? (isMacOS ? '添加自定义 / 指纹浏览器' : '添加自定义浏览器')
            : '编辑自定义浏览器',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: InputDecoration(
              labelText: '名称',
              hintText: isMacOS ? '指纹浏览器 / Chrome 工作配置' : '夸克',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _template,
            autocorrect: false,
            keyboardType: TextInputType.url,
            maxLines: isMacOS ? 3 : 1,
            minLines: 1,
            decoration: InputDecoration(
              labelText: isMacOS ? 'App 路径 / 命令 / URL 模板' : 'URL 模板',
              hintText: isMacOS
                  ? '/Applications/AdsPower Global.app 或 open -na "Google Chrome" --args --profile-directory="Profile 2" {url}'
                  : 'quark://{url}',
              helperText: isMacOS
                  ? '支持 .app 路径、URL Scheme 或含 {url} 的终端命令/脚本'
                  : '必须包含 {url}、{url_encoded} 或 {url_noscheme}',
              helperMaxLines: 2,
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: _valid
              ? () => Navigator.pop(
                    context,
                    CustomBrowser(
                      id: widget.existing?.id ?? 'custom:${newId()}',
                      name: _name.text.trim(),
                      template: _template.text.trim(),
                    ),
                  )
              : null,
          child: const Text('保存'),
        ),
      ],
    );
  }
}
