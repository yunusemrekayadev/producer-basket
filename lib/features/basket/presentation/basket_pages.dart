import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/basket.dart';
import 'basket_cubit.dart';
import 'labels.dart';

class MarketShell extends StatelessWidget {
  const MarketShell({required this.tab, super.key});
  final int tab;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final cubit = context.watch<BasketCubit>();
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            const MarketMark(),
            const SizedBox(width: 10),
            Flexible(child: Text(text.app, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: text.sync,
            onPressed: cubit.state.busy ? null : cubit.refresh,
            icon: const Icon(Icons.refresh),
          ),
          IconButton(
            tooltip: text.settings,
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: const [_Shop(), _Basket(), _Receipt()][tab],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) =>
            context.go(const ['/', '/basket', '/receipt'][index]),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.storefront_outlined),
            selectedIcon: const Icon(Icons.storefront),
            label: text.shop,
          ),
          NavigationDestination(
            icon: Badge.count(
              isLabelVisible: cubit.state.units > 0,
              count: cubit.state.units,
              child: const Icon(Icons.shopping_basket_outlined),
            ),
            label: text.basket,
          ),
          NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long),
            label: text.receipt,
          ),
        ],
      ),
    );
  }
}

class _Shop extends StatelessWidget {
  const _Shop();

  Future<void> _choose(BuildContext context, String id) async {
    final cubit = context.read<BasketCubit>();
    final text = AppLocalizations.of(context)!;
    if (id == cubit.state.pickupId) return;
    if (cubit.state.quantities.isNotEmpty) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          icon: const Icon(Icons.swap_horiz_rounded),
          title: Text(text.switchPoint),
          content: Text(text.switchPointDetail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(text.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(text.change),
            ),
          ],
        ),
      );
      if (!context.mounted || confirmed != true) return;
    }
    cubit.choose(id);
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final cubit = context.watch<BasketCubit>();
    final state = cubit.state;
    final window = state.window;
    final palette = context.market;

    return ListView(
      padding: const EdgeInsets.fromLTRB(17, 8, 17, 28),
      children: [
        Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            gradient: palette.hero,
            borderRadius: BorderRadius.circular(28),
          ),
          child: Stack(
            children: [
              Positioned(
                right: -30,
                top: -26,
                child: Icon(
                  Icons.eco_rounded,
                  size: 160,
                  color: palette.onHero.withValues(alpha: 0.1),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (cubit.demo)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: palette.onHero.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            text.localDemo,
                            style: theme.labelMedium?.copyWith(
                              color: palette.onHero,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      text.heading,
                      style: theme.headlineMedium?.copyWith(
                        color: palette.onHero,
                      ),
                    ),
                    if (window != null) ...[
                      const SizedBox(height: 14),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                          child: Row(
                            children: [
                              Icon(
                                Icons.location_on_outlined,
                                color: colors.primary,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: InputDecorator(
                                  decoration: InputDecoration(
                                    labelText: text.pickup,
                                    filled: false,
                                    border: InputBorder.none,
                                    enabledBorder: InputBorder.none,
                                    focusedBorder: InputBorder.none,
                                    contentPadding: EdgeInsets.zero,
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      key: const ValueKey('pickup-selector'),
                                      value: window.pickup.id,
                                      isDense: true,
                                      isExpanded: true,
                                      borderRadius: BorderRadius.circular(16),
                                      style: theme.titleMedium?.copyWith(
                                        color: colors.onSurface,
                                      ),
                                      items: [
                                        for (final item
                                            in state.catalogue.windows)
                                          DropdownMenuItem(
                                            value: item.pickup.id,
                                            child: Text(
                                              itemName(
                                                context,
                                                item.pickup.name,
                                              ),
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                      onChanged: state.pending || state.busy
                                          ? null
                                          : (id) {
                                              if (id != null) {
                                                _choose(context, id);
                                              }
                                            },
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.event_available_outlined,
                            size: 18,
                            color: palette.onHero,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${pickupDate(context, window.pickup)}\n${window.pickup.slot} · ${text.pickupTime}',
                              style: theme.bodyMedium?.copyWith(
                                color: palette.onHero,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (state.pending)
          _Message(
            text.pending,
            action: TextButton(
              onPressed: () => context.go('/basket'),
              child: Text(text.basket),
            ),
          )
        else if (!state.fresh && window != null)
          _Message(text.lastStock),
        if (state.issue case final issue?)
          if (window == null && !state.busy) _Message(issueText(text, issue)),
        if (state.busy && !state.pending)
          LinearProgressIndicator(semanticsLabel: text.loading),
        if (window == null && state.fresh)
          _Empty(icon: Icons.storefront_outlined, message: text.emptyShop),
        if (window != null) ...[
          const SizedBox(height: 4),
          LayoutBuilder(
            builder: (context, size) {
              final columns = size.maxWidth > 680
                  ? 4
                  : size.maxWidth > 270
                  ? 2
                  : 1;
              final width = (size.maxWidth - (columns - 1) * 12) / columns;
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final item in window.products)
                    SizedBox(width: width, child: _ProductCard(item)),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard(this.product);
  final Product product;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cubit = context.watch<BasketCubit>();
    final quantity = cubit.state.quantities[product.id] ?? 0;
    final blocked = cubit.state.busy || cubit.state.pending;
    final quadrant = const [
      'tomatoes',
      'bread',
      'honey',
      'carrots',
    ].indexOf(product.image);
    final palette = context.market;
    final colors = theme.colorScheme;
    final stockColor = product.stock == 0
        ? palette.soldOut
        : product.stock <= 3
        ? palette.lowStock
        : colors.onSurfaceVariant;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 1.3,
                child: quadrant < 0
                    ? ColoredBox(
                        color: colors.surfaceContainerHighest,
                        child: Icon(
                          Icons.eco_outlined,
                          size: 36,
                          color: colors.primary,
                        ),
                      )
                    : LayoutBuilder(
                        builder: (context, size) => Stack(
                          children: [
                            Positioned(
                              left: -(quadrant % 2) * size.maxWidth,
                              top: -(quadrant ~/ 2) * size.maxHeight,
                              width: size.maxWidth * 2,
                              height: size.maxHeight * 2,
                              child: Image.asset(
                                'assets/demo/produce.png',
                                fit: BoxFit.fill,
                                excludeFromSemantics: true,
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
              Positioned(
                left: 10,
                bottom: 10,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerLowest,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 8,
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Text(
                      money(context, product.price),
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: colors.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  itemName(context, product.name),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  itemName(context, product.unit),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      product.stock == 0
                          ? Icons.block_rounded
                          : Icons.inventory_2_outlined,
                      size: 14,
                      color: stockColor,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        product.stock == 0
                            ? text.soldOut
                            : text.remaining(product.stock),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: stockColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                if (product.stock != 0) ...[
                  const SizedBox(height: 10),
                  if (quantity == 0)
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.tonalIcon(
                        key: ValueKey('add-${product.id}'),
                        onPressed: blocked
                            ? null
                            : () => cubit.change(product, 1),
                        icon: const Icon(Icons.add_shopping_cart_rounded),
                        label: Text(text.add),
                      ),
                    )
                  else
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.primaryContainer,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            tooltip: text.remove,
                            color: colors.onPrimaryContainer,
                            onPressed: blocked
                                ? null
                                : () => cubit.change(product, -1),
                            icon: const Icon(Icons.remove_rounded),
                          ),
                          Text(
                            '$quantity',
                            semanticsLabel: text.lineAmount(quantity),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: colors.onPrimaryContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          IconButton(
                            key: ValueKey('increase-${product.id}'),
                            tooltip: text.add,
                            color: colors.onPrimaryContainer,
                            onPressed:
                                blocked ||
                                    quantity >= product.stock ||
                                    quantity >= 10
                                ? null
                                : () => cubit.change(product, 1),
                            icon: const Icon(Icons.add_rounded),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Basket extends StatelessWidget {
  const _Basket();

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final theme = Theme.of(context).textTheme;
    final cubit = context.watch<BasketCubit>();
    final state = cubit.state;
    final lines = state.lines;
    final pickup = state.checkout.intent?.pickup ?? state.window?.pickup;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        Text(text.basket, style: theme.headlineMedium),
        const SizedBox(height: 12),
        if (state.issue case final issue?) _Message(issueText(text, issue)),
        if (state.pending) _Message(text.pending),
        if (pickup != null && lines.isNotEmpty) _PickupSummary(pickup),
        if (lines.isEmpty) ...[
          _Empty(
            icon: Icons.shopping_basket_outlined,
            message: text.basketEmpty,
          ),
          Center(
            child: OutlinedButton.icon(
              onPressed: () => context.go('/'),
              icon: const Icon(Icons.storefront_outlined),
              label: Text(text.continueShopping),
            ),
          ),
        ] else ...[
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 16, 6),
              child: Column(
                children: [
                  for (final (index, item) in lines.indexed) ...[
                    if (index > 0) const Divider(indent: 8),
                    _OrderTile(
                      item,
                      remove: state.pending || state.busy
                          ? null
                          : () {
                              final product = state.window?.products
                                  .where((entry) => entry.id == item.product)
                                  .firstOrNull;
                              if (product != null) cubit.change(product, -1);
                            },
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Total(state.total),
          const SizedBox(height: 14),
          if (!state.pending && !state.fresh) _Message(text.noCheckout),
          if (state.busy) ...[
            LinearProgressIndicator(semanticsLabel: text.send),
            const SizedBox(height: 10),
          ],
          FilledButton(
            key: const Key('reserve-order'),
            style: FilledButton.styleFrom(minimumSize: const Size(64, 54)),
            onPressed:
                state.busy ||
                    !state.canCheckout ||
                    (!state.pending && !state.fresh)
                ? null
                : () async {
                    final completed = await cubit.place();
                    if (completed && context.mounted) context.go('/receipt');
                  },
            child: Text(state.pending ? text.retry : text.place),
          ),
        ],
      ],
    );
  }
}

class _Receipt extends StatelessWidget {
  const _Receipt();

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final receipt = context.watch<BasketCubit>().state.checkout.receipt;
    final theme = Theme.of(context);
    final palette = context.market;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: receipt == null
          ? [
              Text(text.receipt, style: theme.textTheme.headlineMedium),
              _Empty(
                icon: Icons.receipt_long_outlined,
                message: text.noReceipt,
              ),
            ]
          : [
              Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: theme.colorScheme.primary,
                    child: Icon(
                      Icons.check_rounded,
                      color: theme.colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      text.confirmation,
                      style: theme.textTheme.headlineMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.ticket,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: palette.harvest.withValues(alpha: 0.4),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
                  child: Column(
                    children: [
                      Text(
                        text.code.toUpperCase(),
                        style: theme.textTheme.labelMedium?.copyWith(
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                          color: palette.harvest,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        receipt.code,
                        key: const Key('pickup-code'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          letterSpacing: 3,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        text.showCode,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextButton.icon(
                        icon: const Icon(Icons.copy_rounded),
                        label: Text(text.copyCode),
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: receipt.code),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(text.copied)),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _PickupSummary(receipt.pickup),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        text.orderSummary,
                        style: theme.textTheme.titleMedium,
                      ),
                      for (final item in receipt.lines) _OrderTile(item),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _Total(receipt.total),
            ],
    );
  }
}

class _PickupSummary extends StatelessWidget {
  const _PickupSummary(this.pickup);
  final Pickup pickup;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.secondaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: colors.onSecondaryContainer.withValues(
                alpha: 0.1,
              ),
              child: Icon(
                Icons.location_on_outlined,
                color: colors.onSecondaryContainer,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    itemName(context, pickup.name),
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${pickupDate(context, pickup)}\n${pickup.slot} · ${AppLocalizations.of(context)!.pickupTime}',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onSecondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile(this.line, {this.remove});
  final OrderLine line;
  final VoidCallback? remove;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: remove == null
          ? null
          : IconButton(
              onPressed: remove,
              tooltip: text.remove,
              icon: const Icon(Icons.remove_circle_outline),
            ),
      title: Text(
        itemName(context, line.name),
        style: theme.textTheme.titleSmall,
      ),
      subtitle: Text(text.lineAmount(line.quantity)),
      trailing: Text(
        money(context, line.price * line.quantity),
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.total);
  final int total;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    text.total,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    text.payAtPickup,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              money(context, total),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: colors.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.icon, required this.message});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Icon(
              icon,
              size: 32,
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.message, {this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.tertiaryContainer.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 20,
                  color: colors.onTertiaryContainer,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(color: colors.onTertiaryContainer),
                  ),
                ),
                ?action,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The app mark: a basket on a leafy gradient tile.
class MarketMark extends StatelessWidget {
  const MarketMark({this.size = 34, super.key});
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.market;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: palette.hero,
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(
        Icons.shopping_basket_rounded,
        color: palette.onHero,
        size: size * 0.56,
      ),
    );
  }
}
