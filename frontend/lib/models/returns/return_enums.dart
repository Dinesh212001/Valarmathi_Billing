/// Direction of a product return transaction within the ERP module.
enum ReturnType {
  /// Customer returns previously billed products to Valarmathi Industries.
  sales,

  /// Valarmathi Industries returns previously purchased goods to a supplier.
  purchase,
}

/// Display helpers for [ReturnType].
extension ReturnTypeX on ReturnType {
  /// Full human-readable label for headings and forms.
  String get label {
    switch (this) {
      case ReturnType.sales:
        return 'Sales Return';
      case ReturnType.purchase:
        return 'Purchase Return';
    }
  }

  /// Compact label for tables and filter chips.
  String get shortLabel {
    switch (this) {
      case ReturnType.sales:
        return 'Sales';
      case ReturnType.purchase:
        return 'Purchase';
    }
  }
}

/// Approval decision status of a return request.
///
/// Kept independent from [StockMovementStatus] and [SettlementStatus] so a
/// return can be approved before goods move or money is settled.
enum ReturnStatus {
  /// Submitted and awaiting inspection or approval; reserves invoice eligibility.
  pending,

  /// Verified and accepted for physical processing and financial settlement.
  approved,

  /// Denied after inspection; reserved invoice quantities are released.
  rejected,

  /// Voided before completion; reserved invoice quantities are released.
  cancelled,

  /// Both physical stock movement and full financial settlement are finished.
  completed,
}

/// Display and rule helpers for [ReturnStatus].
extension ReturnStatusX on ReturnStatus {
  /// Readable status label for badges and tables.
  String get label {
    switch (this) {
      case ReturnStatus.pending:
        return 'Pending';
      case ReturnStatus.approved:
        return 'Approved';
      case ReturnStatus.rejected:
        return 'Rejected';
      case ReturnStatus.cancelled:
        return 'Cancelled';
      case ReturnStatus.completed:
        return 'Completed';
    }
  }

  /// Whether this return still holds/consumes eligible quantity on its invoice.
  bool get reservesEligibility =>
      this != ReturnStatus.rejected && this != ReturnStatus.cancelled;
}

/// Physical inventory movement progress linked to an approved return.
enum StockMovementStatus {
  /// Goods have not yet been received (sales) or prepared/dispatched (purchase).
  pending,

  /// Purchase return items are packed with dispatch details recorded,
  /// awaiting physical dispatch (inventory not yet deducted).
  readyForDispatch,

  /// Physical inventory balances have been updated.
  completed,

  /// Movement was voided (for example, when a return is rejected or cancelled).
  cancelled,
}

/// Display helpers for [StockMovementStatus].
extension StockMovementStatusX on StockMovementStatus {
  /// Readable stock movement status label.
  String get label {
    switch (this) {
      case StockMovementStatus.pending:
        return 'Pending';
      case StockMovementStatus.readyForDispatch:
        return 'Ready for Dispatch';
      case StockMovementStatus.completed:
        return 'Completed';
      case StockMovementStatus.cancelled:
        return 'Cancelled';
    }
  }
}

/// Direction of an inventory stock adjustment produced by a return.
enum StockMovementDirection {
  /// Returned customer goods entering Valarmathi Industries warehouse stock.
  stockIn,

  /// Returned purchase goods leaving Valarmathi Industries back to a supplier.
  stockOut,
}

/// Display helpers for [StockMovementDirection].
extension StockMovementDirectionX on StockMovementDirection {
  /// Readable direction label for stock ledger entries.
  String get label {
    switch (this) {
      case StockMovementDirection.stockIn:
        return 'Stock In';
      case StockMovementDirection.stockOut:
        return 'Stock Out';
    }
  }
}

/// Financial channel used to settle a customer refund or supplier recovery.
enum SettlementMethod {
  /// Immediate or counter cash refund to a customer.
  cash,

  /// Direct NEFT/RTGS/IMPS bank transfer refund to a customer.
  bankTransfer,

  /// Credit note issued to a customer against future sales invoices.
  creditNote,

  /// Replacement product provided instead of or alongside monetary refund.
  productReplacement,

  /// Monetary refund received back from a supplier.
  refundReceived,

  /// Credit note issued by the supplier to Valarmathi Industries.
  supplierCreditNote,

  /// Debit note issued to a supplier for returned purchase items.
  debitNote,

  /// Debit adjustment recorded against the supplier ledger.
  debitAdjustment,

  /// Offset the supplier recovery against the next purchase invoice.
  adjustNextPurchase,
}

/// Display and workflow helpers for [SettlementMethod].
extension SettlementMethodX on SettlementMethod {
  /// Readable payment/credit method name for dropdowns and receipts.
  String get label {
    switch (this) {
      case SettlementMethod.cash:
        return 'Cash Refund';
      case SettlementMethod.bankTransfer:
        return 'Bank Transfer';
      case SettlementMethod.creditNote:
        return 'Credit Note';
      case SettlementMethod.productReplacement:
        return 'Product Replacement';
      case SettlementMethod.refundReceived:
        return 'Refund Received';
      case SettlementMethod.supplierCreditNote:
        return 'Supplier Credit Note';
      case SettlementMethod.debitNote:
        return 'Debit Note';
      case SettlementMethod.debitAdjustment:
        return 'Debit Adjustment';
      case SettlementMethod.adjustNextPurchase:
        return 'Adjust Next Purchase';
    }
  }

  /// Supported settlement options for a given [ReturnType].
  static List<SettlementMethod> optionsFor(ReturnType type) {
    switch (type) {
      case ReturnType.sales:
        return const [
          SettlementMethod.cash,
          SettlementMethod.bankTransfer,
          SettlementMethod.creditNote,
          SettlementMethod.productReplacement,
        ];
      case ReturnType.purchase:
        return const [
          SettlementMethod.refundReceived,
          SettlementMethod.supplierCreditNote,
          SettlementMethod.debitAdjustment,
          SettlementMethod.adjustNextPurchase,
          SettlementMethod.productReplacement,
        ];
    }
  }

  /// Whether this method is valid for [type], including legacy [debitNote].
  bool isAllowedFor(ReturnType type) {
    if (type == ReturnType.purchase && this == SettlementMethod.debitNote) {
      return true;
    }
    return optionsFor(type).contains(this);
  }
}

/// Financial settlement lifecycle status, independent of approval and stock.
enum SettlementStatus {
  /// No settlement recorded yet (`settledAmountPaise == 0`).
  pending,

  /// Partial settlement recorded (`0 < settledAmountPaise < approvedAmountPaise`).
  partial,

  /// Full approved return value settled (`settledAmountPaise == approvedAmountPaise`).
  completed,

  /// Settlement voided (for example, when a return is rejected or cancelled).
  cancelled,
}

/// Display helpers for [SettlementStatus].
extension SettlementStatusX on SettlementStatus {
  /// Readable settlement status label.
  String get label {
    switch (this) {
      case SettlementStatus.pending:
        return 'Pending';
      case SettlementStatus.partial:
        return 'Partially Settled';
      case SettlementStatus.completed:
        return 'Completed';
      case SettlementStatus.cancelled:
        return 'Cancelled';
    }
  }
}

/// Physical condition of returned items used to route inventory accurately.
enum StockCondition {
  /// Product is intact and can return to sellable stock.
  resalable,

  /// Product is defective or damaged and must go to damaged/quarantine stock.
  damaged,
}

/// Display helpers for [StockCondition].
extension StockConditionX on StockCondition {
  /// Readable stock condition label for inspection and forms.
  String get label {
    switch (this) {
      case StockCondition.resalable:
        return 'Resalable';
      case StockCondition.damaged:
        return 'Damaged';
    }
  }
}

/// Audit timeline event category recorded across a return's lifecycle.
enum ReturnHistoryEventType {
  /// Return request submitted.
  created,

  /// Return approved by owner/admin.
  approved,

  /// Return rejected by owner/admin.
  rejected,

  /// Return cancelled before completion.
  cancelled,

  /// Purchase return items prepared for dispatch with dispatch metadata.
  preparedForDispatch,

  /// Physical stock movement processed (sales receipt or purchase dispatch).
  stockUpdated,

  /// Partial or full financial settlement recorded.
  settlementRecorded,

  /// Physical movement and full settlement are both finished.
  completed,
}

/// Display helpers for [ReturnHistoryEventType].
extension ReturnHistoryEventTypeX on ReturnHistoryEventType {
  /// Readable timeline event label.
  String get label {
    switch (this) {
      case ReturnHistoryEventType.created:
        return 'Return Submitted';
      case ReturnHistoryEventType.approved:
        return 'Return Approved';
      case ReturnHistoryEventType.rejected:
        return 'Return Rejected';
      case ReturnHistoryEventType.cancelled:
        return 'Return Cancelled';
      case ReturnHistoryEventType.preparedForDispatch:
        return 'Prepared for Dispatch';
      case ReturnHistoryEventType.stockUpdated:
        return 'Inventory Updated';
      case ReturnHistoryEventType.settlementRecorded:
        return 'Settlement Recorded';
      case ReturnHistoryEventType.completed:
        return 'Return Completed';
    }
  }
}

/// Safely parses an enum value by [name] with an optional fallback.
T? enumFromNameOrNull<T extends Enum>(Iterable<T> values, String? name) {
  if (name == null) return null;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}
