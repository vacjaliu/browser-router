import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/gateway/router_gateway.dart';
import '../../../core/theme/app_theme.dart';
import '../../../state/app_state.dart';
import '../../widgets/ui_kit.dart';
import '../browsers/browsers_tab.dart';
import '../chooser/chooser_sheet.dart';
import '../rules/rules_tab.dart';
import '../settings/settings_tab.dart';

/// Main shell with brand AppBar, bottom navigation, and modal chooser handling.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.gateway});

  final RouterGateway gateway;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final AppState _state = AppState(gateway: widget.gateway);
  StreamSubscription<String>? _sub;
  late final AppLifecycleListener _lifecycle;
  int _tab = 0;
  bool _sheetOpen = false;

  @override
  void initState() {
    super.initState();
    _state.load();
    _lifecycle = AppLifecycleListener(onResume: _state.refresh);
    _sub = widget.gateway.incomingUrls.listen(_presentChooser);
    widget.gateway.pendingUrl().then((u) {
      if (u != null) _presentChooser(u);
    });
  }

  Future<void> _presentChooser(String url) async {
    if (!mounted) return;
    final nav = Navigator.of(context);
    if (_sheetOpen) nav.pop();
    _sheetOpen = true;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ChooserSheet(
        gateway: widget.gateway,
        url: url,
        onDone: () {
          widget.gateway.close();
          Navigator.of(ctx).pop();
        },
      ),
    );
    _sheetOpen = false;
    _state.refresh();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _lifecycle.dispose();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _state,
      builder: (context, _) {
        final isDefault = _state.info?.isDefaultBrowser;
        final pages = [
          RulesTab(state: _state, onOpenChooser: _presentChooser),
          BrowsersTab(state: _state),
          SettingsTab(state: _state),
        ];
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 20,
            title: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF6366F1), Color(0xFF2563EB)],
                    ),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(
                    Icons.alt_route_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                const Text('Browser Router'),
              ],
            ),
            actions: [
              if (isDefault != null)
                Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: GestureDetector(
                    onTap: () => setState(() => _tab = 2),
                    child: StatusPill(
                      label: isDefault ? '默认浏览器' : '未设为默认',
                      color: isDefault
                          ? const Color(0xFF10B981)
                          : const Color(0xFFF59E0B),
                    ),
                  ),
                ),
            ],
          ),
          body: _state.loading
              ? const Center(child: CircularProgressIndicator())
              : IndexedStack(index: _tab, children: pages),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: context.borderColor, width: 1),
              ),
            ),
            child: NavigationBar(
              selectedIndex: _tab,
              onDestinationSelected: (i) => setState(() => _tab = i),
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.alt_route_outlined),
                  selectedIcon: Icon(Icons.alt_route_rounded),
                  label: '规则',
                ),
                NavigationDestination(
                  icon: Icon(Icons.public_outlined),
                  selectedIcon: Icon(Icons.public_rounded),
                  label: '浏览器',
                ),
                NavigationDestination(
                  icon: Icon(Icons.tune_outlined),
                  selectedIcon: Icon(Icons.tune_rounded),
                  label: '设置',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
