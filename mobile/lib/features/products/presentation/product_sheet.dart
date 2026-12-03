import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_localizations.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/ui/emoji.dart';
import '../../../core/ui/kit.dart';
import '../../../core/ui/motion.dart';
import '../../catalog/presentation/nutrient_labels.dart';
import '../../plan/data/plan_providers.dart';
import '../../plan/presentation/plan_format.dart';
import '../data/products_providers.dart';
import '../domain/product.dart';

/// The product of [barcode] in a draggable sheet; [product] skips the
/// lookup (after a label was saved).
Future<void> showProductSheet(
  BuildContext context, {
  required String barcode,
  Product? product,
}) {
  return showAppSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext sheetContext) {
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (BuildContext context, ScrollController scroll) {
          return ProductSheet(
            barcode: barcode,
            product: product,
            scroll: scroll,
          );
        },
      );
    },
  );
}

class ProductSheet extends ConsumerWidget {
  const ProductSheet({
    required this.barcode,
    required this.scroll,
    this.product,
    super.key,
  });

  final String barcode;
  final Product? product;
  final ScrollController scroll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final known = product;
    final Widget body;
    if (known != null) {
      body = ProductBody(product: known);
    } else {
      body = switch (ref.watch(productLookupProvider(barcode))) {
        AsyncData(:final value) => ProductBody(product: value),
        AsyncError(:final error) => _Problem(
          barcode: barcode,
          code: error is ProductException ? error.code : 'UNEXPECTED',
        ),
        _ => const _Loading(),
      };
    }
    return ListView(
      key: const Key('product-sheet'),
      controller: scroll,
      padding: const EdgeInsetsDirectional.fromSTEB(18, 4, 18, 24),
      children: <Widget>[
        body,
        TextButton(
          key: const Key('product-ask-assistant'),
          onPressed: () {
            Navigator.pop(context);
            unawaited(context.push('/assistant'));
          },
          child: Text(l10n.smartAskTitle),
        ),
      ],
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: colors.surface3,
        borderRadius: BorderRadius.circular(10),
      ),
    );
    return Column(
      key: const Key('product-loading'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            bar(72, 72),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[bar(180, 18), bar(110, 14)],
              ),
            ),
          ],
        ),
        bar(double.infinity, 96),
        bar(double.infinity, 48),
        bar(double.infinity, 48),
        const LinearProgressIndicator(),
      ],
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({required this.barcode, required this.code});

  final String barcode;
  final String code;

  @override
  Widget build(BuildContext context) {
    if (code == 'PRODUCT_NOT_FOUND') {
      return ProductNotFound(barcode: barcode);
    }
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final (emoji, text) = switch (code) {
      'NETWORK' || 'PRODUCT_LOOKUP_UNAVAILABLE' => (
        'magnifying-glass-tilted-left',
        l10n.productOffline,
      ),
      'PRODUCT_LOOKUP_BUSY' => ('hourglass-not-done', l10n.productBusy),
      'VALIDATION_ERROR' => (
        'magnifying-glass-tilted-left',
        l10n.scanInvalidCode,
      ),
      _ => ('magnifying-glass-tilted-left', l10n.productError),
    };
    return Consumer(
      builder: (BuildContext context, WidgetRef ref, Widget? child) {
        return Column(
          key: Key('product-problem-$code'),
          children: <Widget>[
            const SizedBox(height: 16),
            Emoji(emoji, size: 64),
            const SizedBox(height: 12),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, color: colors.fg),
            ),
            const SizedBox(height: 16),
            if (code != 'VALIDATION_ERROR')
              OutlinedButton(
                key: const Key('product-retry'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                ),
                onPressed: () => ref.invalidate(productLookupProvider(barcode)),
                child: Text(l10n.productRetry),
              ),
          ],
        );
      },
    );
  }
}

/// «لم نجد هذا المنتج»: the label photo comes in Phase C; typing the values
/// works now.
class ProductNotFound extends StatelessWidget {
  const ProductNotFound({required this.barcode, super.key});

  final String barcode;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    return Column(
      key: const Key('product-not-found'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: 8),
        Center(
          child: Container(
            width: 112,
            height: 112,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colors.brandSoft,
            ),
            alignment: Alignment.center,
            child: const Emoji('face-with-monocle', size: 64),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          l10n.productNotFoundTitle,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.productNotFoundBody,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 15, color: colors.fg2),
        ),
        const SizedBox(height: 18),
        OutlinedButton.icon(
          key: const Key('product-photo-label'),
          style: OutlinedButton.styleFrom(minimumSize: const Size(48, 52)),
          onPressed: () {
            final router = GoRouter.of(context);
            Navigator.of(context).pop();
            unawaited(router.push('/scan/label-photo/$barcode'));
          },
          icon: const Icon(Icons.photo_camera_outlined),
          label: Text(l10n.productPhotoLabel),
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          key: const Key('product-manual'),
          style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
          onPressed: () => unawaited(_openForm(context)),
          icon: const Icon(Icons.edit_note_rounded),
          label: Text(l10n.productManualEntry),
        ),
      ],
    );
  }

  Future<void> _openForm(BuildContext context) async {
    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    final saved = await router.push<Product>('/scan/label/$barcode');
    final host = router.routerDelegate.navigatorKey.currentContext;
    if (saved != null && host != null && host.mounted) {
      await showProductSheet(host, barcode: barcode, product: saved);
    }
  }
}

/// One short line under the grade when a cap lowered the score letter.
String? gradeCapLine(AppLocalizations l10n, String? code) {
  return switch (code) {
    'HIGH_LIGHT' => l10n.gradeCapHighLight,
    'HIGH_CONDITION_NUTRIENT' => l10n.gradeCapHighCondition,
    'MEDIUM_CONDITION_NUTRIENT' => l10n.gradeCapMediumCondition,
    'DRINK_SUGARS_MEDIUM' => l10n.gradeCapDrinkSugars,
    _ => null,
  };
}

Color gradeColor(AppColors colors, String? grade) {
  return switch (grade) {
    'A' => colors.gradeA,
    'B' => colors.gradeB,
    'C' => colors.gradeC,
    'D' => colors.gradeD,
    _ => colors.miss,
  };
}

String nutrientLabel(AppLocalizations l10n, Nutrient nutrient) {
  return switch (nutrient) {
    Nutrient.fat => l10n.lightFat,
    Nutrient.saturates => l10n.lightSaturates,
    Nutrient.sugars => l10n.lightSugars,
    Nutrient.salt => l10n.lightSalt,
  };
}

String levelLabel(AppLocalizations l10n, LightLevel level) {
  return switch (level) {
    LightLevel.low => l10n.levelLow,
    LightLevel.medium => l10n.levelMedium,
    LightLevel.high => l10n.levelHigh,
    LightLevel.unknown => l10n.levelUnknown,
  };
}

Color levelColor(AppColors colors, LightLevel level) {
  return switch (level) {
    LightLevel.low => colors.ok,
    LightLevel.medium => colors.part,
    LightLevel.high => colors.danger,
    LightLevel.unknown => colors.miss,
  };
}

/// The grade letter in a large round badge.
class GradeBadge extends StatelessWidget {
  const GradeBadge({required this.grade, this.size = 76, super.key});

  final String? grade;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final color = gradeColor(colors, grade);
    return Container(
      key: Key('grade-${grade ?? 'none'}'),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: softShadow(colors),
      ),
      child: Text(
        grade ?? '?',
        style: colors.numeric.copyWith(
          fontSize: size * 0.48,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class ProductBody extends ConsumerStatefulWidget {
  const ProductBody({required this.product, super.key});

  final Product product;

  @override
  ConsumerState<ProductBody> createState() => _ProductBodyState();
}

enum _Unit { grams, servings }

class _ProductBodyState extends ConsumerState<ProductBody> {
  late var _unit = widget.product.servingG == null
      ? _Unit.grams
      : _Unit.servings;
  late double _grams = widget.product.servingG ?? 100;
  double _servings = 1;
  var _busy = false;

  double get _amountGrams => _unit == _Unit.grams
      ? _grams
      : _servings * (widget.product.servingG ?? 100);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final product = widget.product;
    final names =
        ref.watch(conditionNamesProvider).asData?.value ??
        const <String, String>{};
    final facts = portionFacts(product.per100, _amountGrams);
    return Column(
      key: const Key('product-body'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                width: 72,
                height: 72,
                child: product.imageUrl == null
                    ? const EmojiTile('shopping-cart', size: 72)
                    : Image.network(
                        product.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) =>
                            const EmojiTile('shopping-cart', size: 72),
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    product.title,
                    key: const Key('product-name'),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (product.brand != null)
                    Text(
                      product.brand!,
                      style: TextStyle(fontSize: 15, color: colors.fg2),
                    ),
                  if (product.isDrink)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: StateBadge(
                        label: l10n.productDrink,
                        color: colors.water,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        AppCard(
          tint: gradeColor(colors, product.grade),
          child: Row(
            children: <Widget>[
              GradeBadge(grade: product.grade),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      l10n.productGradeLabel,
                      style: TextStyle(fontSize: 15, color: colors.fg2),
                    ),
                    if (product.grade == null)
                      Text(
                        l10n.productGradeUnknown,
                        key: const Key('grade-unknown'),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    if (gradeCapLine(l10n, product.gradeCappedBy)
                        case final line?)
                      Text(
                        line,
                        key: const Key('grade-cap'),
                        style: const TextStyle(fontSize: 15),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (product.allergenConflicts.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          AppCard(
            key: const Key('product-allergens'),
            tint: colors.danger,
            borderColor: colors.danger.withValues(alpha: 0.5),
            child: Row(
              children: <Widget>[
                Icon(Icons.warning_amber_rounded, color: colors.danger),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    l10n.productAllergens(
                      product.allergenConflicts
                          .map((String code) => allergenLabel(l10n, code))
                          .join('، '),
                    ),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: colors.danger,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (product.reasons.isNotEmpty) ...<Widget>[
          const SizedBox(height: 14),
          SectionHeader(title: l10n.productReasons),
          for (final reason in product.reasons.take(3))
            _ReasonRow(reason: reason, conditionNames: names),
        ],
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final nutrient in Nutrient.values)
              _LightChip(
                nutrient: nutrient,
                level: product.lights[nutrient] ?? LightLevel.unknown,
                perPortion: product.perPortionLights.contains(nutrient),
              ),
          ],
        ),
        const SizedBox(height: 18),
        SectionHeader(
          title: l10n.portionTitle,
          action: product.servingG == null
              ? null
              : SegToggle<_Unit>(
                  key: const Key('portion-unit'),
                  options: <(_Unit, String)>[
                    (_Unit.grams, l10n.portionGrams),
                    (_Unit.servings, l10n.portionServings),
                  ],
                  value: _unit,
                  onChanged: (_Unit unit) => setState(() => _unit = unit),
                ),
        ),
        _Stepper(
          label: _unit == _Unit.grams
              ? l10n.portionGramsValue(formatWhole(context, _grams))
              : l10n.portionServingsValue(formatFixed(context, _servings, 1)),
          onMinus: () => setState(() {
            if (_unit == _Unit.grams) {
              _grams = (_grams - 10).clamp(10, 3000);
            } else {
              _servings = (_servings - 0.5).clamp(0.5, 10);
            }
          }),
          onPlus: () => setState(() {
            if (_unit == _Unit.grams) {
              _grams = (_grams + 10).clamp(10, 3000);
            } else {
              _servings = (_servings + 0.5).clamp(0.5, 10);
            }
          }),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            _Fact(
              key: const Key('fact-kcal'),
              label: l10n.portionKcal,
              value: formatWhole(context, facts.kcal),
              color: colors.kcal,
            ),
            const SizedBox(width: 8),
            _Fact(
              key: const Key('fact-sugar'),
              label: l10n.portionSugar,
              value: facts.sugarsG == null
                  ? '—'
                  : formatFixed(context, facts.sugarsG!, 1),
              color: colors.carb,
            ),
            const SizedBox(width: 8),
            _Fact(
              key: const Key('fact-salt'),
              label: l10n.portionSalt,
              value: facts.saltG == null
                  ? '—'
                  : formatFixed(context, facts.saltG!, 2),
              color: colors.signal,
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          key: const Key('product-add-log'),
          style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
          onPressed: _busy ? null : () => unawaited(_add()),
          icon: const Icon(Icons.add_task_rounded),
          label: Text(l10n.productAddLog),
        ),
      ],
    );
  }

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() => _busy = true);
    try {
      await ref
          .read(productsRepositoryProvider)
          .logPortion(widget.product, _amountGrams);
    } on ProductException {
      if (mounted) {
        setState(() => _busy = false);
      }
      messenger.showSnackBar(SnackBar(content: Text(l10n.failureGeneric)));
      return;
    }
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(l10n.productAdded)));
  }
}

class _ReasonRow extends StatelessWidget {
  const _ReasonRow({required this.reason, required this.conditionNames});

  final ProductReason reason;
  final Map<String, String> conditionNames;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final color = levelColor(colors, reason.level);
    final amount = reason.perPortion && reason.perPortionAmount != null
        ? l10n.reasonPerPortion(
            formatFixed(context, reason.perPortionAmount!, 1),
          )
        : l10n.reasonPer100(formatFixed(context, reason.per100, 1));
    final condition = reason.condition;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            margin: const EdgeInsetsDirectional.only(top: 6, end: 10),
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${nutrientLabel(l10n, reason.nutrient)}: '
                  '${levelLabel(l10n, reason.level)} · $amount',
                  style: const TextStyle(fontSize: 15),
                ),
                if (condition != null)
                  Text(
                    l10n.reasonCondition(
                      conditionNames[condition] ?? condition,
                    ),
                    style: TextStyle(fontSize: 13, color: colors.fg3),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LightChip extends StatelessWidget {
  const _LightChip({
    required this.nutrient,
    required this.level,
    required this.perPortion,
  });

  final Nutrient nutrient;
  final LightLevel level;
  final bool perPortion;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = context.appColors;
    final color = levelColor(colors, level);
    return Container(
      key: Key('light-${nutrient.name}'),
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 12, 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            nutrientLabel(l10n, nutrient),
            style: TextStyle(fontSize: 13, color: colors.fg2),
          ),
          Text(
            perPortion
                ? '${levelLabel(l10n, level)} · ${l10n.portionTitle}'
                : levelLabel(l10n, level),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return AppCard(
      padding: const EdgeInsets.all(6),
      child: Row(
        children: <Widget>[
          IconButton.filledTonal(
            key: const Key('portion-minus'),
            iconSize: 26,
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            onPressed: onMinus,
            icon: const Icon(Icons.remove),
          ),
          Expanded(
            child: Text(
              label,
              key: const Key('portion-value'),
              textAlign: TextAlign.center,
              style: colors.numeric.copyWith(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: colors.fg,
              ),
            ),
          ),
          IconButton.filledTonal(
            key: const Key('portion-plus'),
            iconSize: 26,
            constraints: const BoxConstraints(minWidth: 52, minHeight: 52),
            onPressed: onPlus,
            icon: const Icon(Icons.add),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({
    required this.label,
    required this.value,
    required this.color,
    super.key,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Expanded(
      child: AppCard(
        tint: color,
        padding: const EdgeInsets.all(10),
        child: Column(
          children: <Widget>[
            Text(
              value,
              style: colors.numeric.copyWith(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: colors.fg,
              ),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: colors.fg2),
            ),
          ],
        ),
      ),
    );
  }
}
