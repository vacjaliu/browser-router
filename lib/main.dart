import 'package:flutter/material.dart';

import 'src/core/gateway/method_channel_gateway.dart';
import 'src/core/gateway/router_gateway.dart';
import 'src/core/theme/app_theme.dart';
import 'src/ui/features/chooser/chooser_app.dart';
import 'src/ui/features/home/home_page.dart';

/// Main entrypoint: rules & settings UI (and, on iOS, the modal chooser sheet).
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(BrowserRouterApp(gateway: MethodChannelRouterGateway()));
}

/// Android-only entrypoint used by the transparent ChooserActivity.
@pragma('vm:entry-point')
void chooserMain() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ChooserApp(gateway: MethodChannelRouterGateway()));
}

class BrowserRouterApp extends StatelessWidget {
  const BrowserRouterApp({super.key, required this.gateway});

  final RouterGateway gateway;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Browser Router',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: HomePage(gateway: gateway),
    );
  }
}
