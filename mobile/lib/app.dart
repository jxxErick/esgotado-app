import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:soldout/ui/core/theme/app_theme.dart';

class const SoldoutApp({required final GoRouter router, super.key})
    extends StatelessWidget {
  static const _portuguese = Locale('pt', 'BR');

  /// The paper goes behind the bars of the system, so their icons are dark.
  static const _onPaper = SystemUiOverlayStyle(
    statusBarColor: Color(0x00000000),
    statusBarIconBrightness: .dark,
    statusBarBrightness: .light,
    systemNavigationBarColor: Color(0x00000000),
    systemNavigationBarIconBrightness: .dark,
    systemNavigationBarContrastEnforced: false,
  );

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Esgotado',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.of(defaultTargetPlatform),
    locale: _portuguese,
    supportedLocales: const [_portuguese],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    routerConfig: router,
    builder: (_, screen) => AnnotatedRegion(
      value: _onPaper,
      child: screen ?? const SizedBox.shrink(),
    ),
  );
}
