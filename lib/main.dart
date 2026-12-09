import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import 'core/bootstrap.dart';
import 'core/preferences.dart';
import 'features/basket/domain/basket_repository.dart';
import 'features/basket/presentation/basket_cubit.dart';
import 'features/basket/presentation/basket_pages.dart';
import 'features/basket/presentation/settings_page.dart';
import 'l10n/app_localizations.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await Preferences.load();
  GetIt? services;
  try {
    services = bootstrapBasket(preferences);
  } on FormatException {
    // The router will display the localized configuration error.
  }
  runApp(ProducerBasketApp(preferences: preferences, services: services));
}

class ProducerBasketApp extends StatefulWidget {
  const ProducerBasketApp({
    required this.preferences,
    required this.services,
    super.key,
  });

  final Preferences preferences;
  final GetIt? services;

  @override
  State<ProducerBasketApp> createState() => _ProducerBasketAppState();
}

class _ProducerBasketAppState extends State<ProducerBasketApp> {
  late final _router = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => widget.services == null
            ? Scaffold(
                body: Center(
                  child: Text(AppLocalizations.of(context)!.configError),
                ),
              )
            : const MarketShell(tab: 0),
      ),
      GoRoute(
        path: '/basket',
        builder: (context, state) => const MarketShell(tab: 1),
      ),
      GoRoute(
        path: '/receipt',
        builder: (context, state) => const MarketShell(tab: 2),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsPage(),
      ),
    ],
    redirect: (context, state) {
      if (widget.services == null && state.uri.path != '/') return '/';
      return null;
    },
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = widget.services;
    final app = BlocProvider(
      create: (context) => PreferencesCubit(widget.preferences),
      child: BlocBuilder<PreferencesCubit, Preferences>(
        builder: (context, preferences) => MaterialApp.router(
          onGenerateTitle: (context) => AppLocalizations.of(context)!.app,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(preferences.language),
          theme: _theme(Brightness.light),
          darkTheme: _theme(Brightness.dark),
          themeMode: preferences.theme,
          routerConfig: _router,
          debugShowCheckedModeBanner: false,
        ),
      ),
    );
    if (services == null) return app;
    return BlocProvider(
      create: (context) {
        final basket = BasketCubit(
          services<BasketRepository>(),
          services<BasketStore>(),
        );
        unawaited(basket.start());
        return basket;
      },
      child: app,
    );
  }
}

ThemeData _theme(Brightness brightness) {
  final colors = ColorScheme.fromSeed(
    seedColor: const Color(0xff365c28),
    brightness: brightness,
    surface: brightness == Brightness.light
        ? const Color(0xfffbf9f0)
        : const Color(0xff171e16),
  );
  return ThemeData(useMaterial3: true, colorScheme: colors);
}
