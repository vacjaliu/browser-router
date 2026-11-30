import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/gateway/router_gateway.dart';
import '../../../core/theme/app_theme.dart';
import 'chooser_sheet.dart';

/// Android transparent overlay app (entrypoint `chooserMain`) that presents
/// [ChooserSheet] directly over the source app.
class ChooserApp extends StatefulWidget {
  const ChooserApp({super.key, required this.gateway});

  final RouterGateway gateway;

  @override
  State<ChooserApp> createState() => _ChooserAppState();
}

class _ChooserAppState extends State<ChooserApp>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  StreamSubscription<String>? _sub;
  String? _url;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _sub = widget.gateway.incomingUrls.listen((u) {
      setState(() => _url = u);
      _anim.forward();
    });
    widget.gateway.pendingUrl().then((u) {
      if (!mounted) return;
      if (u == null) {
        widget.gateway.close();
        return;
      }
      setState(() => _url = u);
      _anim.forward();
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    _anim.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    await _anim.reverse();
    await widget.gateway.close();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      color: Colors.transparent,
      home: Scaffold(
        backgroundColor: Colors.transparent,
        body: PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) => _close(),
          child: Stack(
            children: [
              Positioned.fill(
                child: FadeTransition(
                  opacity: _anim,
                  child: GestureDetector(
                    onTap: _close,
                    child: const ColoredBox(color: Color(0x66000000)),
                  ),
                ),
              ),
              if (_url != null)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: SlideTransition(
                    position: Tween(begin: const Offset(0, 1), end: Offset.zero)
                        .animate(CurvedAnimation(
                      parent: _anim,
                      curve: Curves.easeOutCubic,
                    )),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: ChooserSheet(
                        key: ValueKey(_url),
                        gateway: widget.gateway,
                        url: _url!,
                        onDone: _close,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
