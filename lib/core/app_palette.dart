/// Role-based sRGB tokens. Pure Dart so contrast can be checked without Flutter.
class AppPalette {
  const AppPalette({
    required this.canvas,
    required this.panel,
    required this.layer,
    required this.ink,
    required this.muted,
    required this.brand,
    required this.onBrand,
    required this.brandTint,
    required this.onBrandTint,
    required this.expense,
    required this.expenseTint,
    required this.income,
    required this.incomeTint,
    required this.transfer,
    required this.transferTint,
  });

  final int canvas, panel, layer, ink, muted;
  final int brand, onBrand, brandTint, onBrandTint;
  final int expense, expenseTint, income, incomeTint, transfer, transferTint;

  static const light = AppPalette(
    canvas: 0xFFEAE7F0,
    panel: 0xFFF5F2ED,
    layer: 0xFFE1DCE8,
    ink: 0xFF292635,
    muted: 0xFF655D6D,
    brand: 0xFF6554A4,
    onBrand: 0xFFFFFFFF,
    brandTint: 0xFFE3DCF6,
    onBrandTint: 0xFF332650,
    expense: 0xFF9E463F,
    expenseTint: 0xFFF3DCD6,
    income: 0xFF286B62,
    incomeTint: 0xFFD6E9E1,
    transfer: 0xFF485F93,
    transferTint: 0xFFDEE5F4,
  );
  static const dark = AppPalette(
    canvas: 0xFF211F28,
    panel: 0xFF302D3B,
    layer: 0xFF383443,
    ink: 0xFFF0EBF5,
    muted: 0xFFBDB5C9,
    brand: 0xFFC6B5F3,
    onBrand: 0xFF302345,
    brandTint: 0xFF49405E,
    onBrandTint: 0xFFEFE5FF,
    expense: 0xFFF2A599,
    expenseTint: 0xFF55383B,
    income: 0xFF91CEBC,
    incomeTint: 0xFF304B45,
    transfer: 0xFFB0C4EF,
    transferTint: 0xFF34415B,
  );
}
