class ReceiptScanResult {
  const ReceiptScanResult({
    this.merchant,
    this.date,
    this.total,
    this.paymentMethod,
    this.needsTypeConfirmation = false,
  });

  final String? merchant;
  final DateTime? date;
  final int? total;
  final String? paymentMethod;
  final bool needsTypeConfirmation;
}
