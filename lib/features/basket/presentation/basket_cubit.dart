import 'dart:math';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/repositories.dart';
import '../domain/basket.dart';
import '../domain/basket_repository.dart';

class BasketState {
  const BasketState({
    this.catalogue = const Catalogue([]),
    this.pickupId = '',
    this.quantities = const {},
    this.checkout = (intent: null, receipt: null),
    this.busy = false,
    this.fresh = false,
    this.canCheckout = true,
    this.issue,
  });

  final Catalogue catalogue;
  final String pickupId;
  final Map<String, int> quantities;
  final Checkout checkout;
  final bool busy;
  final bool fresh;
  final bool canCheckout;
  final BasketIssue? issue;

  bool get pending => checkout.intent != null;

  ({Pickup pickup, List<Product> products})? get window =>
      catalogue.windows.where((item) => item.pickup.id == pickupId).firstOrNull;

  List<OrderLine> get lines =>
      checkout.intent?.lines ??
      [
        for (final product in window?.products ?? const <Product>[])
          if (quantities[product.id] case final quantity?)
            OrderLine(product.id, product.name, quantity, product.price),
      ];

  int get total =>
      lines.fold(0, (sum, item) => sum + item.quantity * item.price);
  int get units => lines.fold(0, (sum, item) => sum + item.quantity);

  BasketState copy({
    Catalogue? catalogue,
    String? pickupId,
    Map<String, int>? quantities,
    Checkout? checkout,
    bool? busy,
    bool? fresh,
    bool? canCheckout,
    BasketIssue? issue,
  }) => BasketState(
    catalogue: catalogue ?? this.catalogue,
    pickupId: pickupId ?? this.pickupId,
    quantities: quantities ?? this.quantities,
    checkout: checkout ?? this.checkout,
    busy: busy ?? this.busy,
    fresh: fresh ?? this.fresh,
    canCheckout: canCheckout ?? this.canCheckout,
    issue: issue,
  );
}

class BasketCubit extends Cubit<BasketState> {
  BasketCubit(this._repository, this._store)
    : super(const BasketState(busy: true));

  final BasketRepository _repository;
  final BasketStore _store;

  bool get demo => _repository.demo;
  bool get demoOffline => switch (_repository) {
    DemoBasketRepository(online: false) => true,
    _ => false,
  };

  Future<void> start() async {
    Checkout checkout = (intent: null, receipt: null);
    var canCheckout = true;
    try {
      checkout = await _store.checkout();
    } on Exception {
      canCheckout = false;
    }
    Catalogue? cached;
    try {
      cached = await _store.cached();
    } on Exception {
      // A corrupt public cache can be replaced by the next catalogue response.
    }
    _emit(
      state.copy(
        catalogue: cached,
        pickupId:
            checkout.intent?.pickup.id ??
            cached?.windows.firstOrNull?.pickup.id,
        checkout: checkout,
        busy: false,
        canCheckout: canCheckout,
        issue: canCheckout ? null : BasketIssue.storage,
      ),
    );
    if (!isClosed) await refresh();
  }

  Future<void> refresh({BasketIssue? issue}) async {
    if (isClosed || state.busy) return;
    _emit(state.copy(busy: true, issue: issue));
    final result = await _repository.fetch();
    if (isClosed) return;
    switch (result) {
      case Failure():
        _emit(
          state.copy(
            busy: false,
            fresh: false,
            issue: issue ?? BasketIssue.unavailable,
          ),
        );
      case Success(:final value):
        final window = value.windows
            .where((item) => item.pickup.id == state.pickupId)
            .firstOrNull;
        final reconcile = <String, int>{};
        for (final item in window?.products ?? const <Product>[]) {
          final quantity = min(item.stock, state.quantities[item.id] ?? 0);
          if (quantity > 0) reconcile[item.id] = quantity;
        }
        _emit(
          state.copy(
            catalogue: value,
            busy: false,
            fresh: true,
            pickupId:
                window?.pickup.id ?? value.windows.firstOrNull?.pickup.id ?? '',
            quantities: Map.unmodifiable(reconcile),
            issue: issue ?? (state.canCheckout ? null : BasketIssue.storage),
          ),
        );
        try {
          await _store.cache(value);
        } on Exception {
          // The live catalogue remains usable if its optional cache write fails.
        }
    }
  }

  void choose(String id) {
    if (state.pending ||
        state.busy ||
        !state.catalogue.windows.any((window) => window.pickup.id == id)) {
      return;
    }
    if (id != state.pickupId) {
      _emit(state.copy(pickupId: id, quantities: const {}));
    }
  }

  void change(Product product, int delta) {
    if (state.busy || state.pending) return;
    final current = state.window?.products
        .where((item) => item.id == product.id)
        .firstOrNull;
    if (current == null) return;
    final result = ((state.quantities[product.id] ?? 0) + delta).clamp(
      0,
      min(10, current.stock),
    );
    final quantities = {...state.quantities};
    if (result == 0) {
      quantities.remove(product.id);
    } else {
      quantities[product.id] = result.toInt();
    }
    _emit(state.copy(quantities: Map.unmodifiable(quantities)));
  }

  Future<bool> place() async {
    if (state.busy || !state.canCheckout) return false;
    final pending = state.checkout.intent;
    final pickup = state.window?.pickup;
    final lines = state.lines;
    if (pending == null && (!state.fresh || pickup == null || lines.isEmpty)) {
      return false;
    }
    final intent = pending ?? Intent.create(pickup!, lines);
    final previous = state.checkout.receipt;
    _emit(state.copy(busy: true));
    try {
      if (pending == null) {
        await _store.saveCheckout((intent: intent, receipt: previous));
        _emit(
          state.copy(checkout: (intent: intent, receipt: previous), busy: true),
        );
      }
      final result = await _repository.submit(intent);
      if (isClosed) return false;
      switch (result) {
        case Failure(:final issue)
            when issue == BasketIssue.unavailable ||
                issue == BasketIssue.intent:
          // The server may already have committed. Keep the original key and payload.
          _emit(state.copy(busy: false, fresh: false, issue: issue));
          return false;
        case Failure(:final issue):
          final cleared = (intent: null, receipt: previous);
          await _store.saveCheckout(cleared);
          _emit(
            state.copy(
              checkout: cleared,
              busy: false,
              fresh: false,
              issue: issue,
            ),
          );
          await refresh(issue: issue);
          return false;
        case Success(:final value):
          final receipt = (intent: null, receipt: value);
          await _store.saveCheckout(receipt);
          _emit(
            state.copy(
              checkout: receipt,
              quantities: const {},
              busy: false,
              fresh: false,
            ),
          );
          await refresh();
          return true;
      }
    } on Exception {
      _emit(state.copy(busy: false, issue: BasketIssue.storage));
      return false;
    }
  }

  Future<void> simulateOffline(bool value) async {
    if (state.busy) return;
    if (_repository case final DemoBasketRepository repository) {
      repository.online = !value;
      await refresh();
    }
  }

  void _emit(BasketState next) {
    if (!isClosed) emit(next);
  }
}
