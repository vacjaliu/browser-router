import 'package:flutter/material.dart';

import '../../../models/models.dart';

/// Modal dialog for adding or editing an iOS custom URL-scheme browser.
class CustomBrowserDialog extends StatefulWidget {
  const CustomBrowserDialog({super.key, this.existing});

  final CustomBrowser? existing;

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

  bool get _valid =>
      _name.text.trim().isNotEmpty &&
      _template.text.contains('://') &&
      _template.text.contains(RegExp(r'\{url(_encoded|_noscheme)?\}'));

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null ? '添加自定义浏览器' : '编辑自定义浏览器',
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(labelText: '名称', hintText: '夸克'),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _template,
            autocorrect: false,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(
              labelText: 'URL 模板',
              hintText: 'quark://{url}',
              helperText: '必须包含 {url}、{url_encoded} 或 {url_noscheme}',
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
