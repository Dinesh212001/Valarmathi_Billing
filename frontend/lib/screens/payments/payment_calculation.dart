
class PaymentCalculation {
  final double invoiceAmount;
  final double additionalRent;
  final double gstPercent;

  const PaymentCalculation({
    required this.invoiceAmount,
    this.additionalRent = 0,
    this.gstPercent = 0,
  });

  // Invoice Amount + Additional Rent
  double get taxableAmount => invoiceAmount + additionalRent;

  // GST calculation
  double get gstAmount => taxableAmount * gstPercent / 100;

  // Final invoice amount
  double get grandTotal => taxableAmount + gstAmount;

  // Balance calculation
  double balanceAmount(double amountReceived) {
    return (grandTotal - amountReceived)
        .clamp(0, double.infinity)
        .toDouble();
  }

  // Reusable calculation from input values
  static PaymentCalculation calculate({
    required double invoiceAmount,
    double additionalRent = 0,
    double gstPercent = 0,
  }) {
    return PaymentCalculation(
      invoiceAmount: invoiceAmount,
      additionalRent: additionalRent,
      gstPercent: gstPercent,
    );
  }
}
