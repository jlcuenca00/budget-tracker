import 'dart:io' show stdout;

import 'dart:math' as math;

import 'package:money_tracker/core/app_palette.dart';

// Run directly with Dart; no Flutter engine or package resolution required.
double luminance(int argb) {
  double channel(int shift) {
    final c = ((argb >> shift) & 255) / 255;
    return c <= .04045
        ? c / 12.92
        : math.pow((c + .055) / 1.055, 2.4).toDouble();
  }

  return .2126 * channel(16) + .7152 * channel(8) + .0722 * channel(0);
}

double contrast(int a, int b) {
  final x = luminance(a), y = luminance(b);
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  var count = 0;
  var minimum = double.infinity;
  for (final entry in {
    'light': AppPalette.light,
    'dark': AppPalette.dark,
  }.entries) {
    final p = entry.value;
    final pairs = <String, (int, int)>{
      for (final surface in {
        'canvas': p.canvas,
        'panel': p.panel,
        'layer': p.layer,
      }.entries)
        for (final ink in {
          'text': p.ink,
          'muted': p.muted,
          'brand': p.brand,
          'expense': p.expense,
          'income': p.income,
          'transfer': p.transfer,
        }.entries)
          '${ink.key}/${surface.key}': (ink.value, surface.value),
      'brand label': (p.onBrand, p.brand),
      'selected label': (p.onBrandTint, p.brandTint),
      'selected chip label': (p.ink, p.brandTint),
      'expense tint label': (p.ink, p.expenseTint),
      'income tint label': (p.ink, p.incomeTint),
      'transfer tint label': (p.ink, p.transferTint),
    };
    for (final pair in pairs.entries) {
      final ratio = contrast(pair.value.$1, pair.value.$2);
      if (ratio < 4.5) {
        throw StateError(
          '${entry.key} ${pair.key}: ${ratio.toStringAsFixed(3)} < 4.5',
        );
      }
      minimum = math.min(minimum, ratio);
      count++;
    }
    if (p.canvas == p.panel || p.panel == p.layer) {
      throw StateError('Surface roles collapsed');
    }
    if (p.brand == p.income || p.brandTint == p.incomeTint) {
      throw StateError('Settings reused income');
    }
  }
  stdout.writeln(
    '$count token text pairs pass 4.5:1; minimum ${minimum.toStringAsFixed(2)}:1. Rendered states still require device review.',
  );
}
