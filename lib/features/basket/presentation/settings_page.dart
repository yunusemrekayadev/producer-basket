import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/preferences.dart';
import '../../../l10n/app_localizations.dart';
import 'basket_cubit.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final preferences = context.watch<PreferencesCubit>().state;
    final basket = context.watch<BasketCubit>();
    return Scaffold(
      appBar: AppBar(
        title: Text(text.settings),
        leading: BackButton(
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/');
            }
          },
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
              children: [
                _Section(
                  icon: Icons.tune_rounded,
                  title: text.preferences,
                  children: [
                    DropdownButtonFormField<ThemeMode>(
                      initialValue: preferences.theme,
                      decoration: InputDecoration(
                        labelText: text.appearance,
                        prefixIcon: const Icon(Icons.palette_outlined),
                      ),
                      borderRadius: BorderRadius.circular(16),
                      items: [
                        DropdownMenuItem(
                          value: ThemeMode.system,
                          child: Text(text.system),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.light,
                          child: Text(text.light),
                        ),
                        DropdownMenuItem(
                          value: ThemeMode.dark,
                          child: Text(text.dark),
                        ),
                      ],
                      onChanged: (value) async {
                        if (value == null) return;
                        final saved = await context
                            .read<PreferencesCubit>()
                            .setTheme(value);
                        if (!saved && context.mounted) _showSaveError(context);
                      },
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: preferences.language,
                      decoration: InputDecoration(
                        labelText: text.language,
                        prefixIcon: const Icon(Icons.translate_rounded),
                      ),
                      borderRadius: BorderRadius.circular(16),
                      items: const [
                        DropdownMenuItem(value: 'en', child: Text('English')),
                        DropdownMenuItem(value: 'tr', child: Text('Türkçe')),
                      ],
                      onChanged: (value) async {
                        if (value == null) return;
                        final saved = await context
                            .read<PreferencesCubit>()
                            .setLanguage(value);
                        if (!saved && context.mounted) _showSaveError(context);
                      },
                    ),
                  ],
                ),
                if (basket.demo) ...[
                  const SizedBox(height: 14),
                  _Section(
                    icon: Icons.science_outlined,
                    title: text.demoTools,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: const Icon(Icons.wifi_off_rounded),
                        title: Text(text.simulated),
                        value: basket.demoOffline,
                        onChanged: basket.state.busy
                            ? null
                            : basket.simulateOffline,
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

void _showSaveError(BuildContext context) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(content: Text(AppLocalizations.of(context)!.saveFailed)),
  );
}

class _Section extends StatelessWidget {
  const _Section({
    required this.icon,
    required this.title,
    required this.children,
  });
  final IconData icon;
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Text(title, style: theme.textTheme.titleMedium),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}
