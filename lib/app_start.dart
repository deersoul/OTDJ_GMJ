import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'brand.dart';

class AppStart extends StatefulWidget {
  final Widget home;
  const AppStart({super.key, required this.home});

  @override
  State<AppStart> createState() => _AppStartState();
}

class _AppStartState extends State<AppStart> {
  bool _showIntro = true;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _timer = Timer(const Duration(seconds: 2), () {
        if (mounted) setState(() => _showIntro = false);
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_showIntro) return widget.home;
    return HomeBackScope(
      child: Scaffold(
        backgroundColor: brandPaper,
        body: StreetSurface(
          intro: true,
          child: SizedBox.expand(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Image.asset(
                        'assets/logo.png',
                        width: 108,
                        height: 108,
                        excludeFromSemantics: true,
                      ),
                      const SizedBox(height: 22),
                      const Text(
                        appName,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: brandInk,
                          fontSize: 34,
                          letterSpacing: -1.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        appDescription,
                        style: TextStyle(
                          color: brandPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        '비공식 가맹점 안내 앱',
                        style: TextStyle(color: brandMuted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomeBackScope extends StatelessWidget {
  static const _navigation = MethodChannel('kr.ontongmap/navigation');
  final Widget child;
  final VoidCallback? onBack;

  const HomeBackScope({super.key, required this.child, this.onBack});

  @override
  Widget build(BuildContext context) => PopScope<void>(
    canPop: onBack == null && defaultTargetPlatform != TargetPlatform.android,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      if (onBack != null) {
        onBack!();
      } else if (defaultTargetPlatform == TargetPlatform.android) {
        _navigation.invokeMethod<void>('backAtHome');
      }
    },
    child: child,
  );
}
