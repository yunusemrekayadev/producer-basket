import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../l10n/app_localizations.dart';
import '../domain/basket.dart';

String itemName(BuildContext context, Names value) =>
    localized(value, Localizations.localeOf(context).languageCode);

String money(BuildContext context, int minor) => NumberFormat.currency(
  locale: Localizations.localeOf(context).languageCode,
  name: 'TRY',
  symbol: '₺',
  decimalDigits: 2,
).format(minor / 100);

String pickupDate(BuildContext context, Pickup pickup) {
  final date = DateTime.tryParse(pickup.date);
  return date == null
      ? pickup.date
      : DateFormat.yMMMMEEEEd(Localizations.localeOf(context).languageCode)
            .format(date);
}

String issueText(AppLocalizations text, BasketIssue issue) => switch (issue) {
  BasketIssue.unavailable => text.offline,
  BasketIssue.stock => text.stock,
  BasketIssue.price => text.price,
  BasketIssue.closed => text.closed,
  BasketIssue.invalid => text.invalid,
  BasketIssue.intent => text.mismatch,
  BasketIssue.storage => text.storage,
};
