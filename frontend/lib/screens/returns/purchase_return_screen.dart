import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/returns/return_enums.dart';
import '../../models/returns/return_source_document.dart';
import '../../providers/returns/returns_provider.dart';
import 'widgets/eligible_invoice_picker.dart';
import 'widgets/return_formatters.dart';
import 'widgets/return_state_views.dart';

/// Purchase Return creation screen connected to [ReturnsProvider].
class PurchaseReturnScreen extends StatefulWidget {
  final VoidCallback onBack;

  /// Optional shared [ReturnsProvider]. When omitted, the screen creates and
  /// owns its own [ReturnsProvider] instance.
  final ReturnsProvider? provider;

  const PurchaseReturnScreen({super.key, required this.onBack, this.provider});

  @override
  State<PurchaseReturnScreen> createState() => _PurchaseReturnScreenState();
}

class _PurchaseReturnScreenState extends State<PurchaseReturnScreen> {
  static const List<String> _standardReasons = [
    'Damaged / Defective Goods',
    'Wrong Item Supplied',
    'Quality Mismatch',
    'Excess Quantity Received',
    'Other',
  ];

  static const List<SettlementMethod> _supportedPurchaseSettlementMethods = [
    SettlementMethod.refundReceived,
    SettlementMethod.supplierCreditNote,
    SettlementMethod.debitAdjustment,
    SettlementMethod.adjustNextPurchase,
  ];

  late final ReturnsProvider _provider;
  late final bool _ownsProvider;
  late final TextEditingController _customReasonController;
  late final TextEditingController _notesController;

  String? _selectedDocumentId;
  DateTime _returnDate = DateTime.now();
  String? _selectedReason;
  SettlementMethod? _selectedSettlementMethod;

  final Map<String, int> _selectedQuantitiesMillis = {};
  final Map<String, TextEditingController> _qtyControllers = {};
  final Map<String, String?> _qtyErrors = {};

  String? _formValidationError;
  String? _pendingClientRequestId;
  int _requestSequence = 0;

  @override
  void initState() {
    super.initState();
    _ownsProvider = widget.provider == null;
    _provider = widget.provider ?? ReturnsProvider();
    _customReasonController = TextEditingController();
    _notesController = TextEditingController();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (_provider.purchaseInvoices.isEmpty) {
        await _provider.loadInitialData();
      } else if (widget.provider == null && _provider.returns.isEmpty) {
        await _provider.refreshReturns();
      }
    });
  }

  @override
  void dispose() {
    _customReasonController.dispose();
    _notesController.dispose();
    for (final controller in _qtyControllers.values) {
      controller.dispose();
    }
    if (_ownsProvider) {
      _provider.dispose();
    }
    super.dispose();
  }

  ReturnSourceDocument? get _selectedDocument {
    final docId = _selectedDocumentId;
    if (docId == null) return null;
    for (final doc in _provider.purchaseInvoices) {
      if (doc.documentId == docId) return doc;
    }
    return null;
  }

  String get _effectiveReason {
    if (_selectedReason == 'Other') {
      return _customReasonController.text.trim();
    }
    return (_selectedReason ?? '').trim();
  }

  int get _totalReturnAmountPaise {
    final doc = _selectedDocument;
    if (doc == null) return 0;

    var total = 0;
    for (final line in doc.items) {
      final qtyMillis = _selectedQuantitiesMillis[line.lineId] ?? 0;
      if (qtyMillis <= 0) continue;
      total += calculateLineAmountPaise(
        quantityMillis: qtyMillis,
        unitPaise: line.effectiveUnitPaiseFor(ReturnType.purchase),
      );
    }
    return total;
  }

  int get _selectedLineCount =>
      _selectedQuantitiesMillis.values.where((qty) => qty > 0).length;

  void _invalidateRequestKey() {
    _pendingClientRequestId = null;
  }

  int _reservedStockMillisForProduct({
    required String branchId,
    required String productId,
  }) {
    var reserved = 0;
    for (final record in _provider.returns) {
      if (record.returnType != ReturnType.purchase ||
          record.branchId != branchId) {
        continue;
      }
      if (record.status == ReturnStatus.pending) {
        for (final item in record.items) {
          if (item.productId == productId) {
            reserved += item.requestedQuantityMillis;
          }
        }
      } else if (record.status == ReturnStatus.approved &&
          record.stockMovementStatus != StockMovementStatus.completed) {
        for (final item in record.items) {
          if (item.productId == productId) {
            reserved += item.approvedQuantityMillis;
          }
        }
      }
    }
    return reserved;
  }

  int? _availableBranchStockMillis(ReturnSourceDocument doc, String productId) {
    final stockMap = _provider.branchStockBalancesMillis[productId];
    if (stockMap == null) return null;
    final resalable = stockMap[StockCondition.resalable] ?? 0;
    final damaged = stockMap[StockCondition.damaged] ?? 0;
    final reserved = _reservedStockMillisForProduct(
      branchId: doc.branchId,
      productId: productId,
    );
    final available = resalable + damaged - reserved;
    return available < 0 ? 0 : available;
  }

  Future<void> _onInvoiceSelected(String? documentId) async {
    setState(() {
      _selectedDocumentId = documentId;
      _selectedQuantitiesMillis.clear();
      _qtyErrors.clear();
      _formValidationError = null;
      _invalidateRequestKey();

      for (final controller in _qtyControllers.values) {
        controller.dispose();
      }
      _qtyControllers.clear();

      final doc = _selectedDocument;
      if (doc != null) {
        for (final line in doc.items) {
          _qtyControllers[line.lineId] = TextEditingController(text: '0');
        }
        final docDay = DateTime(
          doc.documentDate.year,
          doc.documentDate.month,
          doc.documentDate.day,
        );
        final returnDay = DateTime(
          _returnDate.year,
          _returnDate.month,
          _returnDate.day,
        );
        if (returnDay.isBefore(docDay)) {
          _returnDate = docDay;
        }
      }
    });

    final doc = _selectedDocument;
    if (doc != null) {
      await _provider.fetchEligibleQuantities(doc.documentId);
      if (mounted) {
        await _provider.fetchBranchStockBalances(doc.branchId);
      }
    }
  }

  void _updateLineQuantityFromStep(
    ReturnSourceLineItem line,
    int maxAllowedMillis,
    int deltaMillis,
  ) {
    final current = _selectedQuantitiesMillis[line.lineId] ?? 0;
    final next = (current + deltaMillis).clamp(0, maxAllowedMillis);
    setState(() {
      _selectedQuantitiesMillis[line.lineId] = next;
      _qtyErrors[line.lineId] = null;
      _formValidationError = null;
      _invalidateRequestKey();
      final controller = _qtyControllers[line.lineId];
      if (controller != null) {
        controller.text = formatQuantityMillis(next);
      }
    });
  }

  void _onLineQuantityTextChanged(
    ReturnSourceLineItem line,
    int eligibleMillis,
    int? availableStockMillis,
    String rawText,
  ) {
    final trimmed = rawText.trim();
    setState(() {
      _formValidationError = null;
      _invalidateRequestKey();

      if (trimmed.isEmpty) {
        _selectedQuantitiesMillis[line.lineId] = 0;
        _qtyErrors[line.lineId] = null;
        return;
      }

      final parsed = num.tryParse(trimmed);
      if (parsed == null) {
        _qtyErrors[line.lineId] = 'Enter a valid number';
        return;
      }

      if (parsed < 0) {
        _qtyErrors[line.lineId] = 'Quantity cannot be negative';
        return;
      }

      final int millis;
      try {
        millis = quantityToMillis(parsed);
      } on ArgumentError {
        _qtyErrors[line.lineId] = 'Use at most 3 decimal places';
        return;
      }

      if (millis > eligibleMillis) {
        _qtyErrors[line.lineId] =
            'Exceeds eligible (${formatQuantityMillis(eligibleMillis)})';
        return;
      }

      if (availableStockMillis != null && millis > availableStockMillis) {
        _qtyErrors[line.lineId] =
            'Exceeds stock (${formatQuantityMillis(availableStockMillis)})';
        return;
      }

      _qtyErrors[line.lineId] = null;
      _selectedQuantitiesMillis[line.lineId] = millis;
    });
  }

  Future<void> _pickReturnDate(ReturnSourceDocument doc) async {
    final firstDate = DateTime(
      doc.documentDate.year,
      doc.documentDate.month,
      doc.documentDate.day,
    );
    final now = DateTime.now();
    final lastDate = DateTime(now.year, now.month, now.day);
    final initialDate = _returnDate.isBefore(firstDate)
        ? firstDate
        : (_returnDate.isAfter(lastDate) ? lastDate : _returnDate);

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate.isBefore(firstDate) ? firstDate : lastDate,
    );
    if (picked != null) {
      setState(() {
        _returnDate = picked;
        _formValidationError = null;
        _invalidateRequestKey();
      });
    }
  }

  bool _validateForm() {
    final doc = _selectedDocument;
    if (doc == null) {
      setState(() {
        _formValidationError = 'Please select a purchase invoice.';
      });
      return false;
    }

    if (_qtyErrors.values.any((error) => error != null)) {
      setState(() {
        _formValidationError =
            'Please fix invalid line quantities before submitting.';
      });
      return false;
    }

    if (_selectedLineCount == 0) {
      setState(() {
        _formValidationError =
            'Please enter a positive return quantity for at least one item.';
      });
      return false;
    }

    if (_effectiveReason.isEmpty) {
      setState(() {
        _formValidationError = 'Please select or enter a return reason.';
      });
      return false;
    }

    setState(() {
      _formValidationError = null;
    });
    return true;
  }

  Future<void> _handleSubmitPressed() async {
    if (_provider.isMutating) return;
    if (!_validateForm()) return;

    final doc = _selectedDocument!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Purchase Return'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Purchase Bill: ${doc.documentNumber}'),
            const SizedBox(height: 4),
            Text('Supplier: ${doc.partyName}'),
            const SizedBox(height: 4),
            Text('Account: ${doc.branchName}'),
            const SizedBox(height: 4),
            Text(
              'Items Selected: $_selectedLineCount line'
              '${_selectedLineCount == 1 ? '' : 's'}',
            ),
            const SizedBox(height: 4),
            Text(
              'Total Return Amount: ${formatPaiseAsRupees(_totalReturnAmountPaise)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            const Text(
              'Creates a pending Purchase Return request. Stock is deducted only after approval, dispatch preparation, and physical dispatch.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryBlue,
              foregroundColor: AppColors.textWhite,
              disabledBackgroundColor: AppColors.border,
              disabledForegroundColor: AppColors.textSecondary,
              elevation: 0,
            ),
            child: const Text('Confirm & Submit'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final requestedMap = <String, int>{};
    for (final entry in _selectedQuantitiesMillis.entries) {
      if (entry.value > 0) {
        requestedMap[entry.key] = entry.value;
      }
    }

    _pendingClientRequestId ??=
        'purchase-ret-${DateTime.now().microsecondsSinceEpoch}-${++_requestSequence}';

    final created = await _provider.createReturn(
      returnType: ReturnType.purchase,
      sourceDocumentId: doc.documentId,
      returnDate: _returnDate,
      reason: _effectiveReason,
      requestedQuantitiesMillisByLineId: requestedMap,
      notes: _notesController.text,
      preferredSettlementMethod: _selectedSettlementMethod,
      createdBy: 'Purchase Staff',
      clientRequestId: _pendingClientRequestId,
    );

    if (!mounted) return;

    if (created == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _provider.errorMessage ?? 'Unable to create purchase return.',
          ),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Purchase Return ${created.returnNumber} created (${ReturnStatus.pending.label})',
        ),
      ),
    );
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListenableBuilder(
        listenable: _provider,
        builder: (context, _) {
          final invoices = _provider.purchaseInvoices;
          final doc = _selectedDocument;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(),
                if (_provider.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  ReturnErrorBanner(
                    message: _provider.errorMessage!,
                    onRetry: () async {
                      if (doc != null) {
                        await _provider.fetchEligibleQuantities(doc.documentId);
                        if (mounted) {
                          await _provider.fetchBranchStockBalances(
                            doc.branchId,
                          );
                        }
                      } else {
                        await _provider.fetchPurchaseInvoices();
                      }
                    },
                    onDismiss: _provider.clearError,
                  ),
                ],
                if (_formValidationError != null) ...[
                  const SizedBox(height: 16),
                  ReturnErrorBanner(
                    message: _formValidationError!,
                    onDismiss: () {
                      setState(() {
                        _formValidationError = null;
                      });
                    },
                  ),
                ],
                const SizedBox(height: 24),
                _buildInvoiceSelectionSection(invoices),
                if (doc != null) ...[
                  const SizedBox(height: 24),
                  _buildSupplierAndBillCard(doc),
                  const SizedBox(height: 24),
                  _buildLineItemsSection(doc),
                  const SizedBox(height: 24),
                  _buildReturnDetailsCard(doc),
                  const SizedBox(height: 24),
                  _buildTotalCard(),
                  const SizedBox(height: 24),
                  Align(
                    alignment: Alignment.centerRight,
                    child: ElevatedButton.icon(
                      onPressed: _provider.isBusy ? null : _handleSubmitPressed,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: AppColors.textWhite,
                        disabledBackgroundColor: AppColors.border,
                        disabledForegroundColor: AppColors.textSecondary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      icon: _provider.isMutating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        _provider.isMutating
                            ? 'Submitting...'
                            : 'Submit Purchase Return',
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        IconButton(
          onPressed: _provider.isMutating ? null : widget.onBack,
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to Returns',
        ),
        const SizedBox(width: 8),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create Purchase Return',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Select a supplier purchase bill and specify quantities to return',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInvoiceSelectionSection(List<ReturnSourceDocument> invoices) {
    if (_selectedDocumentId == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Select Original Purchase Bill'),
          EligibleInvoicePicker(
            returnType: ReturnType.purchase,
            invoices: invoices,
            isLoading: _provider.isLoading,
            isBusy: _provider.isBusy,
            onFilterChanged: ({search, dateFrom, dateTo, status}) =>
                _provider.fetchPurchaseInvoices(
                  search: search,
                  dateFrom: dateFrom,
                  dateTo: dateTo,
                  status: status,
                ),
            onInvoiceSelected: (doc) => _onInvoiceSelected(doc.documentId),
          ),
        ],
      );
    }

    final selected = _selectedDocument;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Original Purchase Bill'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    selected == null
                        ? 'Purchase #$_selectedDocumentId'
                        : '${selected.documentNumber} • ${selected.partyName} '
                              '(${formatReturnDate(selected.documentDate)})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _provider.isMutating
                      ? null
                      : () => _onInvoiceSelected(null),
                  icon: const Icon(Icons.swap_horiz, size: 18),
                  label: const Text('Change Bill'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSupplierAndBillCard(ReturnSourceDocument doc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Supplier & Bill Details'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 650;
                final left = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow('Supplier', doc.partyName),
                    const SizedBox(height: 10),
                    _infoRow('Phone', doc.partyPhone ?? '—'),
                    const SizedBox(height: 10),
                    _infoRow('Account', doc.branchName),
                  ],
                );
                final right = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow('Bill No.', doc.documentNumber),
                    const SizedBox(height: 10),
                    _infoRow('Bill Date', formatReturnDate(doc.documentDate)),
                    const SizedBox(height: 10),
                    _infoRow('Bill Status', doc.documentStatus ?? 'Received'),
                  ],
                );

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: left),
                      const SizedBox(width: 24),
                      Expanded(child: right),
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [left, const SizedBox(height: 10), right],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLineItemsSection(ReturnSourceDocument doc) {
    if (_provider.isLoading &&
        (_provider.eligibleQuantitiesMillis.isEmpty ||
            _provider.branchStockBalancesMillis.isEmpty)) {
      return const ReturnLoadingState(
        message: 'Checking bill eligibility and stock...',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Select Items to Return to Supplier'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (int i = 0; i < doc.items.length; i++) ...[
                  _buildLineItemRow(doc, doc.items[i]),
                  if (i < doc.items.length - 1) const Divider(height: 24),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLineItemRow(
    ReturnSourceDocument doc,
    ReturnSourceLineItem line,
  ) {
    final eligibleMillis =
        _provider.eligibleQuantitiesMillis[line.lineId] ??
        line.originalQuantityMillis;
    final alreadyReturnedMillis = line.originalQuantityMillis - eligibleMillis;
    final stockMap = _provider.branchStockBalancesMillis[line.productId];
    final resalableStockMillis = stockMap?[StockCondition.resalable] ?? 0;
    final damagedStockMillis = stockMap?[StockCondition.damaged] ?? 0;
    final availableStockMillis = _availableBranchStockMillis(
      doc,
      line.productId,
    );
    final maxAllowedMillis = availableStockMillis == null
        ? eligibleMillis
        : (eligibleMillis < availableStockMillis
              ? eligibleMillis
              : availableStockMillis);

    final currentMillis = _selectedQuantitiesMillis[line.lineId] ?? 0;
    final unitPaise = line.effectiveUnitPaiseFor(ReturnType.purchase);
    final lineAmountPaise = calculateLineAmountPaise(
      quantityMillis: currentMillis,
      unitPaise: unitPaise,
    );
    final controller = _qtyControllers[line.lineId]!;
    final qtyError = _qtyErrors[line.lineId];
    final isDisabled = maxAllowedMillis <= 0 || _provider.isMutating;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 680;
          final details = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.productName,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    'Purchased: ${line.formattedOriginalQuantity} ${line.unit ?? ''}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'Already Returned/Reserved: '
                    '${formatQuantityMillis(alreadyReturnedMillis)}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'Eligible: ${formatQuantityMillis(eligibleMillis)} ${line.unit ?? ''}',
                    style: TextStyle(
                      color: eligibleMillis > 0
                          ? AppColors.darkGreen
                          : AppColors.error,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    'Unit Cost: ${formatPaiseAsRupees(unitPaise)}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              if (stockMap != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Stock (${doc.branchName}): '
                  'Available ${formatQuantityMillis(availableStockMillis ?? 0)} ${line.unit ?? ''} '
                  '(Resalable: ${formatQuantityMillis(resalableStockMillis)}, '
                  'Damaged: ${formatQuantityMillis(damagedStockMillis)})',
                  style: TextStyle(
                    color: (availableStockMillis ?? 0) > 0
                        ? AppColors.textSecondary
                        : AppColors.error,
                    fontSize: 12,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                'Line Return Amount: ${formatPaiseAsRupees(lineAmountPaise)}',
                style: const TextStyle(
                  color: AppColors.darkGreen,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ],
          );

          final qtyControls = Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: !isDisabled && currentMillis > 0
                        ? () => _updateLineQuantityFromStep(
                            line,
                            maxAllowedMillis,
                            -quantityScaleFactor,
                          )
                        : null,
                    icon: const Icon(Icons.remove_circle_outline),
                    tooltip: 'Decrease quantity',
                  ),
                  SizedBox(
                    width: 110,
                    child: TextField(
                      key: Key('purchase_qty_field_${line.lineId}'),
                      controller: controller,
                      enabled: !isDisabled,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textAlign: TextAlign.center,
                      decoration: InputDecoration(
                        labelText: 'Return Qty',
                        errorText: qtyError,
                        isDense: true,
                      ),
                      onChanged: (value) => _onLineQuantityTextChanged(
                        line,
                        eligibleMillis,
                        availableStockMillis,
                        value,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: !isDisabled && currentMillis < maxAllowedMillis
                        ? () => _updateLineQuantityFromStep(
                            line,
                            maxAllowedMillis,
                            quantityScaleFactor,
                          )
                        : null,
                    icon: const Icon(Icons.add_circle_outline),
                    tooltip: 'Increase quantity',
                  ),
                ],
              ),
              if (maxAllowedMillis <= 0)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Unavailable for return',
                    style: TextStyle(fontSize: 11, color: AppColors.error),
                  ),
                ),
            ],
          );

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: details),
                const SizedBox(width: 16),
                qtyControls,
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [details, const SizedBox(height: 12), qtyControls],
          );
        },
      ),
    );
  }

  Widget _buildReturnDetailsCard(ReturnSourceDocument doc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Return Details'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 650;
                    final datePicker = InkWell(
                      onTap: _provider.isMutating
                          ? null
                          : () => _pickReturnDate(doc),
                      borderRadius: BorderRadius.circular(10),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Return Date',
                          suffixIcon: Icon(Icons.calendar_today_outlined),
                        ),
                        child: Text(formatReturnDate(_returnDate)),
                      ),
                    );

                    final reasonDropdown = DropdownButtonFormField<String>(
                      initialValue: _selectedReason,
                      decoration: const InputDecoration(
                        labelText: 'Return Reason *',
                        hintText: 'Select return reason',
                      ),
                      items: _standardReasons
                          .map(
                            (reason) => DropdownMenuItem<String>(
                              value: reason,
                              child: Text(reason),
                            ),
                          )
                          .toList(growable: false),
                      onChanged: _provider.isMutating
                          ? null
                          : (value) {
                              setState(() {
                                _selectedReason = value;
                                _formValidationError = null;
                                _invalidateRequestKey();
                              });
                            },
                    );

                    if (isWide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: datePicker),
                          const SizedBox(width: 16),
                          Expanded(flex: 2, child: reasonDropdown),
                        ],
                      );
                    }

                    return Column(
                      children: [
                        datePicker,
                        const SizedBox(height: 16),
                        reasonDropdown,
                      ],
                    );
                  },
                ),
                if (_selectedReason == 'Other') ...[
                  const SizedBox(height: 16),
                  TextField(
                    controller: _customReasonController,
                    enabled: !_provider.isMutating,
                    decoration: const InputDecoration(
                      labelText: 'Specify Reason *',
                      hintText: 'Enter return reason details',
                    ),
                    onChanged: (_) {
                      setState(() {
                        _formValidationError = null;
                        _invalidateRequestKey();
                      });
                    },
                  ),
                ],
                const SizedBox(height: 16),
                DropdownButtonFormField<SettlementMethod?>(
                  initialValue: _selectedSettlementMethod,
                  decoration: const InputDecoration(
                    labelText: 'Preferred Supplier Settlement (Optional)',
                  ),
                  items: [
                    const DropdownMenuItem<SettlementMethod?>(
                      value: null,
                      child: Text('Decide later at settlement'),
                    ),
                    for (final method in _supportedPurchaseSettlementMethods)
                      DropdownMenuItem<SettlementMethod?>(
                        value: method,
                        child: Text(method.label),
                      ),
                  ],
                  onChanged: _provider.isMutating
                      ? null
                      : (value) {
                          setState(() {
                            _selectedSettlementMethod = value;
                            _invalidateRequestKey();
                          });
                        },
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _notesController,
                  enabled: !_provider.isMutating,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Supplier Notes / Remarks (Optional)',
                    hintText: 'Additional remarks or supplier reference',
                  ),
                  onChanged: (_) => _invalidateRequestKey(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTotalCard() {
    return Card(
      color: AppColors.lightGreenBackground,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Total Purchase Return Value',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Calculated from selected quantities and original purchase unit costs',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              formatPaiseAsRupees(_totalReturnAmountPaise),
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: AppColors.darkGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 110,
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
