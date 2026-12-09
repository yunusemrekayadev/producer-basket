import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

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
        title: Text(text.app),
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

    return ListView(
      padding: const EdgeInsets.fromLTRB(17, 12, 17, 28),
      children: [
        Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          color: colors.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (cubit.demo)
                  Text(
                    text.localDemo,
                    style: theme.labelMedium?.copyWith(
                      color: colors.onPrimaryContainer,
                    ),
                  ),
                Text(
                  text.heading,
                  style: theme.headlineMedium?.copyWith(
                    color: colors.onPrimaryContainer,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.9,
                  ),
                ),
                if (window != null) ...[
                  const SizedBox(height: 9),
                  InputDecorator(
                    decoration: InputDecoration(labelText: text.pickup),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const ValueKey('pickup-selector'),
                        value: window.pickup.id,
                        isDense: true,
                        isExpanded: true,
                        items: [
                          for (final item in state.catalogue.windows)
                            DropdownMenuItem(
                              value: item.pickup.id,
                              child: Text(
                                itemName(context, item.pickup.name),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: state.pending || state.busy
                            ? null
                            : (id) {
                                if (id != null) _choose(context, id);
                              },
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    '${pickupDate(context, window.pickup)}\n${window.pickup.slot} · ${text.pickupTime}',
                    style: TextStyle(color: colors.onPrimaryContainer),
                  ),
                ],
              ],
            ),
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
        if (window == null && state.fresh) Text(text.emptyShop),
        if (window != null)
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
    return Card.outlined(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.5,
            child: quadrant < 0
                ? ColoredBox(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: const Icon(Icons.eco_outlined),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 11, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  itemName(context, product.name),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  itemName(context, product.unit),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 6),
                Text(
                  money(context, product.price),
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  product.stock == 0
                      ? text.soldOut
                      : text.remaining(product.stock),
                  style: theme.textTheme.bodySmall,
                ),
                if (product.stock != 0) ...[
                  const SizedBox(height: 5),
                  if (quantity == 0)
                    FilledButton.tonalIcon(
                      key: ValueKey('add-${product.id}'),
                      onPressed: blocked
                          ? null
                          : () => cubit.change(product, 1),
                      icon: const Icon(Icons.add),
                      label: Text(text.add),
                    )
                  else
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        IconButton(
                          tooltip: text.remove,
                          onPressed: blocked
                              ? null
                              : () => cubit.change(product, -1),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          '$quantity',
                          semanticsLabel: text.lineAmount(quantity),
                        ),
                        IconButton(
                          key: ValueKey('increase-${product.id}'),
                          tooltip: text.add,
                          onPressed:
                              blocked ||
                                  quantity >= product.stock ||
                                  quantity >= 10
                              ? null
                              : () => cubit.change(product, 1),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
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
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          text.basket,
          style: theme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 10),
        if (state.issue case final issue?) _Message(issueText(text, issue)),
        if (state.pending) _Message(text.pending),
        if (pickup != null && lines.isNotEmpty) _PickupSummary(pickup),
        if (lines.isEmpty) ...[
          Text(text.basketEmpty),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: () => context.go('/'),
            child: Text(text.continueShopping),
          ),
        ] else ...[
          const SizedBox(height: 10),
          for (final item in lines)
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
          const Divider(height: 30),
          _Total(state.total),
          const SizedBox(height: 7),
          Text(text.payAtPickup),
          const SizedBox(height: 14),
          if (!state.pending && !state.fresh) _Message(text.noCheckout),
          if (state.busy) LinearProgressIndicator(semanticsLabel: text.send),
          FilledButton(
            key: const Key('reserve-order'),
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
    return ListView(
      padding: const EdgeInsets.all(18),
      children: receipt == null
          ? [
              Text(text.receipt, style: theme.textTheme.headlineMedium),
              const SizedBox(height: 12),
              Text(text.noReceipt),
            ]
          : [
              Text(
                text.confirmation,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              _PickupSummary(receipt.pickup),
              const SizedBox(height: 18),
              Text(text.code, style: theme.textTheme.labelLarge),
              SelectableText(receipt.code, key: const Key('pickup-code')),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  icon: const Icon(Icons.copy_outlined),
                  label: Text(text.copyCode),
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: receipt.code));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(text.copied)));
                    }
                  },
                ),
              ),
              for (final item in receipt.lines) _OrderTile(item),
              const Divider(height: 26),
              _Total(receipt.total),
              const SizedBox(height: 7),
              Text(text.payAtPickup),
            ],
    );
  }
}

class _PickupSummary extends StatelessWidget {
  const _PickupSummary(this.pickup);
  final Pickup pickup;

  @override
  Widget build(BuildContext context) => Card.filled(
    margin: EdgeInsets.zero,
    child: ListTile(
      leading: const Icon(Icons.location_on_outlined),
      title: Text(itemName(context, pickup.name)),
      subtitle: Text(
        '${pickupDate(context, pickup)}\n${pickup.slot} · ${AppLocalizations.of(context)!.pickupTime}',
      ),
    ),
  );
}

class _OrderTile extends StatelessWidget {
  const _OrderTile(this.line, {this.remove});
  final OrderLine line;
  final VoidCallback? remove;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context)!;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: remove == null
          ? null
          : IconButton(
              onPressed: remove,
              tooltip: text.remove,
              icon: const Icon(Icons.remove_circle_outline),
            ),
      title: Text(itemName(context, line.name)),
      subtitle: Text(text.lineAmount(line.quantity)),
      trailing: Text(money(context, line.price * line.quantity)),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.total);
  final int total;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 10,
    children: [
      Text(
        AppLocalizations.of(context)!.total,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      Text(
        money(context, total),
        style: Theme.of(context).textTheme.titleLarge
            ?.copyWith(fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class _Message extends StatelessWidget {
  const _Message(this.message, {this.action});
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [Text(message), ?action],
      ),
    ),
  );
}
