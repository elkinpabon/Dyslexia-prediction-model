import 'package:flutter/material.dart';

import '../../core/router/app_router.dart';
import '../../data/services/auth/mobile_api_client.dart';
import '../../data/services/db/storage_service.dart';

class AuthSessionListener extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;
  const AuthSessionListener({
    super.key,
    required this.child,
    required this.navigatorKey,
  });
  @override
  State<AuthSessionListener> createState() => _AuthSessionListenerState();
}

class _AuthSessionListenerState extends State<AuthSessionListener> {
  bool _handling = false;
  @override
  void initState() {
    super.initState();
    MobileApiClient.sessionExpired.addListener(_expired);
  }

  Future<void> _expired() async {
    if (_handling) return;
    _handling = true;
    try {
      await StorageService().clearSession();
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
            AppRoutes.login,
            (_) => false,
          );
        }
      });
    } finally {
      _handling = false;
    }
  }

  @override
  void dispose() {
    MobileApiClient.sessionExpired.removeListener(_expired);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
