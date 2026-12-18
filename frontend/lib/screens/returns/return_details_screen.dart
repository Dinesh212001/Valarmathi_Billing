import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/theme/app_colors.dart';
import '../../models/returns/return_enums.dart';
import '../../models/returns/return_item_model.dart';
import '../../models/returns/return_record_model.dart';
import '../../models/returns/return_source_document.dart';
import '../../models/returns/settlement_record_model.dart';
import '../../models/returns/stock_adjustment_model.dart';
import '../../providers/returns/returns_provider.dart';
import 'widgets/return_formatters.dart';
import 'widgets/return_state_views.dart';
import 'widgets/return_status_badge.dart';

/// Unified Return Details & Lifecycle Operations screen for both Sales Returns
/// and Purchase Returns.
class ReturnDetailsScreen extends StatefulWidget {
  final String returnId;
  final ReturnType? returnType;
  final VoidCallback onBack;
  final ReturnsProvider? provider;
  final bool canEdit;

  const ReturnDetailsScreen({
    super.key,
    required this.returnId,
    this.returnType,
    required this.onBack,
    this.provider,
    this.canEdit = true,
  });

  @override
  State<ReturnDetailsScreen> createState() => _ReturnDetailsScreenState();
}

class _ReturnDetailsScreenState extends State<ReturnDetailsScreen> {
  late final ReturnsProvider _provider;
  late final bool _ownsProvider;
  int _settlementRequestSeq = 0;

  @override
  void initState() {
    super.initState();
    _ownsProvider = widget.provider == null;
    _provider = widget.provider ?? ReturnsProvider();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _provider.fetchReturnDetails(
          widget.returnId,
          returnType: widget.returnType,
        );
      }
    });
  }

  @override
  void dispose() {
    if (_ownsProvider) {
      _provider.dispose();
    }
    super.dispose();
  }

  void _showFeedback(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openApproveDialog(ReturnRecordModel record) async {
    final approvedItems = await showDialog<List<ReturnItemModel>>(
      context: context,
      builder: (_) => _ApproveInspectionDialog(record: record),
    );
    if (approvedItems == null || !mounted) return;

    final updated = await _provider.approveReturn(
      returnId: record.returnId,
      approvedItems: approvedItems,
      approvedBy: 'Owner',
    );
    if (!mounted) return;

    if (updated == null) {
      _showFeedback(_provider.errorMessage ?? 'Unable to approve return.');
      return;
    }
    _showFeedback('${updated.returnNumber} approved for processing.');
  }

  Future<void> _openRejectDialog(ReturnRecordModel record) async {
    final confirmedReason = await showDialog<String>(
      context: context,
      builder: (_) => _RejectReturnDialog(returnNumber: record.returnNumber),
    );
    if (confirmedReason == null || !mounted) return;

    final updated = await _provider.rejectReturn(
      returnId: record.returnId,
      rejectedBy: 'Owner',
      rejectionReason: confirmedReason,
    );
    if (!mounted) return;

    if (updated == null) {
      _showFeedback(_provider.errorMessage ?? 'Unable to reject return.');
      return;
    }
    _showFeedback('${updated.returnNumber} rejected.');
  }

  Future<void> _openCancelDialog(ReturnRecordModel record) async {
    final result = await showDialog<({bool confirmed, String? reason})>(
      context: context,
      builder: (_) => _CancelReturnDialog(returnNumber: record.returnNumber),
    );
    if (result == null || !result.confirmed || !mounted) return;

    final updated = await _provider.cancelReturn(
      returnId: record.returnId,
      cancelledBy: 'Manager',
      reason: result.reason,
    );
    if (!mounted) return;

    if (updated == null) {
      _showFeedback(_provider.errorMessage ?? 'Unable to cancel return.');
      return;
    }
    _showFeedback('${updated.returnNumber} cancelled.');
  }

  Future<void> _openSalesReceiptDialog(ReturnRecordModel record) async {
    final result = await showDialog<({String receivedBy, String? reference})>(
      context: context,
      builder: (_) => _SalesReceiptDialog(record: record),
    );
    if (result == null || !mounted) return;

    final updated = await _provider.recordSalesReturnReceipt(
      returnId: record.returnId,
      receivedBy: result.receivedBy,
      reference: result.reference,
    );
    if (!mounted) return;

    if (updated == null) {
      _showFeedback(_provider.errorMessage ?? 'Unable to record receipt.');
      return;
    }
    _showFeedback('Physical receipt recorded for ${updated.returnNumber}.');
  }

  Future<void> _completeSalesReturn(ReturnRecordModel record) async {
    final updated = await _provider.completeReturn(returnId: record.returnId);
    if (!mounted) return;

    if (updated == null) {
      _showFeedback(_provider.errorMessage ?? 'Unable to complete return.');
      return;
    }
    _showFeedback('${updated.returnNumber} marked as completed.');
  }

  Future<void> _exportReturnPdf(ReturnRecordModel record) async {
    try {
      final doc = pw.Document();
      final isSales = record.returnType == ReturnType.sales;
      final title = isSales
          ? 'SALES RETURN / CREDIT NOTE'
          : 'PURCHASE RETURN / DEBIT NOTE';
      final partyLabel = isSales ? 'Customer' : 'Supplier';
      final totalPaise = record.status == ReturnStatus.pending
          ? record.totalRequestedAmountPaise
          : record.totalApprovedAmountPaise;
      final outstandingPaise = _provider.outstandingSettlementPaise;
      final settledPaise = record.status == ReturnStatus.pending
          ? 0
          : (record.totalApprovedAmountPaise - outstandingPaise).clamp(
              0,
              record.totalApprovedAmountPaise,
            );

      doc.addPage(
        pw.MultiPage(
          build: (context) => [
            pw.Header(
              level: 0,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'VALARMATHI INDUSTRIES',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    title,
                    style: pw.TextStyle(
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            pw.Text('Return Number: ${record.returnNumber}'),
            pw.Text('Source Document: ${record.sourceDocumentNumber}'),
            pw.Text('$partyLabel: ${record.partyName}'),
            if (record.branchName != null && record.branchName!.isNotEmpty)
              pw.Text('Account: ${record.branchName}'),
            pw.Text(
              'Return Date: ${record.returnDate.toIso8601String().substring(0, 10)}',
            ),
            pw.Text('Status: ${record.status.label}'),
            pw.Text('Stock Status: ${record.stockMovementStatus.label}'),
            pw.Text('Settlement Status: ${record.settlementStatus.label}'),
            pw.Text('Reason: ${record.reason}'),
            pw.SizedBox(height: 12),
            pw.TableHelper.fromTextArray(
              headers: const [
                'Product',
                'Requested',
                'Approved',
                'Unit Rate',
                'Amount',
              ],
              data: record.items.map((item) {
                final amountPaise = record.status == ReturnStatus.pending
                    ? item.requestedAmountPaise
                    : item.approvedAmountPaise;
                final unitSuffix =
                    item.unit != null && item.unit!.isNotEmpty
                    ? ' ${item.unit}'
                    : '';
                return [
                  item.productName,
                  '${formatQuantityMillis(item.requestedQuantityMillis)}$unitSuffix',
                  '${formatQuantityMillis(item.approvedQuantityMillis)}$unitSuffix',
                  formatPaiseAsRupees(item.unitPricePaise),
                  formatPaiseAsRupees(amountPaise),
                ];
              }).toList(),
            ),
            pw.SizedBox(height: 12),
            pw.Align(
              alignment: pw.Alignment.centerRight,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'Total Return Value: ${formatPaiseAsRupees(totalPaise)}',
                    style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(
                    'Settled Amount: ${formatPaiseAsRupees(settledPaise)}',
                  ),
                  pw.Text(
                    'Outstanding: ${formatPaiseAsRupees(outstandingPaise)}',
                  ),
                ],
              ),
            ),
          ],
        ),
      );

      final bytes = await doc.save();
      final saved = await FilePicker.saveFile(
        dialogTitle: 'Save ${record.returnNumber}',
        fileName: '${record.returnNumber}.pdf',
        bytes: bytes,
        mimeType: 'application/pdf',
      );
      if (!mounted) return;
      if (saved != null) {
        _showFeedback('${record.returnNumber}.pdf saved successfully.');
      }
    } catch (e) {
      _showFeedback('Failed to generate return PDF: $e');
    }
  }

  Future<void> _openPrepareDispatchDialog(ReturnRecordModel record) async {
    final result =
        await showDialog<
          ({
            String preparedBy,
            String? carrier,
            String? reference,
            String? notes,
          })
        >(context: context, builder: (_) => const _PrepareDispatchDialog());
    if (result == null || !mounted) return;

    final updated = await _provider.preparePurchaseReturnDispatch(
      returnId: record.returnId,
      preparedBy: result.preparedBy,
      dispatchCarrier: result.carrier,
      dispatchReference: result.reference,
      notes: result.notes,
    );
    if (!mounted) return;

    if (updated == null) {
      _showFeedback(_provider.errorMessage ?? 'Unable to prepare dispatch.');
      return;
    }
    _showFeedback('${updated.returnNumber} is Ready for Dispatch.');
  }

  Future<void> _openConfirmDispatchDialog(ReturnRecordModel record) async {
    final result =
        await showDialog<
          ({String dispatchedBy, String? carrier, String? reference})
        >(
          context: context,
          builder: (_) => _ConfirmDispatchDialog(record: record),
        );
    if (result == null || !mounted) return;

    final updated = await _provider.markPurchaseReturnDispatched(
      returnId: record.returnId,
      dispatchedBy: result.dispatchedBy,
      dispatchCarrier: result.carrier,
      dispatchReference: result.reference,
    );
    if (!mounted) return;

    if (updated == null) {
      _showFeedback(_provider.errorMessage ?? 'Unable to confirm dispatch.');
      return;
    }
    _showFeedback('${updated.returnNumber} marked as physically dispatched.');
  }

  Future<void> _openSettlementDialog(ReturnRecordModel record) async {
    final outstandingPaise = _provider.outstandingSettlementPaise;
    final allowedMethods = record.returnType == ReturnType.sales
        ? const [
            SettlementMethod.cash,
            SettlementMethod.bankTransfer,
            SettlementMethod.creditNote,
          ]
        : const [
            SettlementMethod.refundReceived,
            SettlementMethod.supplierCreditNote,
            SettlementMethod.debitAdjustment,
            SettlementMethod.adjustNextPurchase,
          ];

    final initialMethod =
        record.preferredSettlementMethod != null &&
            allowedMethods.contains(record.preferredSettlementMethod)
        ? record.preferredSettlementMethod!
        : allowedMethods.first;

    final result = await showDialog<_SettlementFormResult>(
      context: context,
      builder: (_) => _RecordSettlementDialog(
        record: record,
        outstandingPaise: outstandingPaise,
        allowedMethods: allowedMethods,
        initialMethod: initialMethod,
      ),
    );
    if (result == null || !mounted) return;

    final requestKey =
        'stl-${record.returnId}-${DateTime.now().microsecondsSinceEpoch}-${++_settlementRequestSeq}';

    final settlement = await _provider.recordSettlement(
      returnId: record.returnId,
      method: result.method,
      amountPaise: result.amountPaise,
      referenceNumber: result.reference,
      recordedBy: 'Accounts',
      notes: result.notes,
      clientRequestId: requestKey,
    );
    if (!mounted) return;

    if (settlement == null) {
      _showFeedback(_provider.errorMessage ?? 'Unable to record settlement.');
      return;
    }
    _showFeedback(
      'Recorded ${formatPaiseAsRupees(settlement.amountPaise)} via '
      '${settlement.method.label}.',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: ListenableBuilder(
        listenable: _provider,
        builder: (context, _) {
          final record = _provider.selectedReturn;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildTopBar(record),
                if (_provider.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  ReturnErrorBanner(
                    message: _provider.errorMessage!,
                    onRetry: () =>
                        _provider.fetchReturnDetails(widget.returnId),
                    onDismiss: _provider.clearError,
                  ),
                ],
                const SizedBox(height: 20),
                if (_provider.isLoading && record == null)
                  const ReturnLoadingState(message: 'Loading return details...')
                else if (record == null)
                  ReturnEmptyState(
                    icon: Icons.search_off_outlined,
                    title: 'Return record unavailable',
                    message:
                        'Unable to load return details for "${widget.returnId}".',
                    action: OutlinedButton.icon(
                      onPressed: () =>
                          _provider.fetchReturnDetails(widget.returnId),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  )
                else ...[
                  _buildHeaderSummaryCard(record),
                  const SizedBox(height: 20),
                  _buildLifecycleActionsCard(record),
                  const SizedBox(height: 20),
                  _buildItemsCard(record),
                  const SizedBox(height: 20),
                  _buildFinancialAndStockRow(record),
                  const SizedBox(height: 20),
                  _buildTimelineCard(record),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildTopBar(ReturnRecordModel? record) {
    return Row(
      children: [
        IconButton(
          onPressed: _provider.isMutating ? null : widget.onBack,
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to Returns',
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                record?.returnNumber ?? 'Return Details',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              if (record != null)
                Text(
                  '${record.returnId} • ${record.sourceDocumentNumber}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        if (record != null) ...[
          OutlinedButton.icon(
            onPressed: _provider.isBusy ? null : () => _exportReturnPdf(record),
            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('Export PDF'),
          ),
          const SizedBox(width: 8),
        ],
        OutlinedButton.icon(
          onPressed: _provider.isBusy
              ? null
              : () => _provider.refreshReturnOperationalData(widget.returnId),
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Refresh'),
        ),
      ],
    );
  }

  Widget _buildHeaderSummaryCard(ReturnRecordModel record) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                ReturnStatusBadge.type(record.returnType),
                ReturnStatusBadge.approval(record.status),
                ReturnStatusBadge.stock(record.stockMovementStatus),
                ReturnStatusBadge.settlement(record.settlementStatus),
              ],
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 680;
                final left = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow(
                      record.returnType == ReturnType.sales
                          ? 'Customer'
                          : 'Supplier',
                      record.partyName,
                    ),
                    const SizedBox(height: 8),
                    _infoRow('Phone', record.partyPhone ?? '—'),
                    const SizedBox(height: 8),
                    _infoRow('Account', record.branchName ?? record.branchId),
                    const SizedBox(height: 8),
                    _infoRow('Source Doc', record.sourceDocumentNumber),
                  ],
                );
                final right = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow(
                      'Return Date',
                      formatReturnDate(record.returnDate),
                    ),
                    const SizedBox(height: 8),
                    _infoRow('Created At', formatReturnDate(record.createdAt)),
                    const SizedBox(height: 8),
                    _infoRow(
                      'Requested Amount',
                      formatPaiseAsRupees(record.totalRequestedAmountPaise),
                    ),
                    const SizedBox(height: 8),
                    _infoRow(
                      'Approved Amount',
                      formatPaiseAsRupees(record.totalApprovedAmountPaise),
                    ),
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
                  children: [left, const SizedBox(height: 8), right],
                );
              },
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text(
              'Reason: ${record.reason}',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            if (record.notes != null) ...[
              const SizedBox(height: 4),
              Text(
                'Notes: ${record.notes}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
            ],
            if (record.rejectionReason != null) ...[
              const SizedBox(height: 4),
              Text(
                'Rejection Reason: ${record.rejectionReason}',
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLifecycleActionsCard(ReturnRecordModel record) {
    final isBusy = _provider.isMutating;
    final canApproveOrReject =
        widget.canEdit && record.status == ReturnStatus.pending;
    final canCancel =
        widget.canEdit &&
        (record.status == ReturnStatus.pending ||
            (record.status == ReturnStatus.approved &&
                record.stockMovementStatus != StockMovementStatus.completed &&
                record.settlementStatus == SettlementStatus.pending));
    final canRecordSalesReceipt =
        widget.canEdit &&
        record.returnType == ReturnType.sales &&
        record.status == ReturnStatus.approved &&
        record.stockMovementStatus == StockMovementStatus.pending;
    final canPrepareDispatch =
        widget.canEdit &&
        record.returnType == ReturnType.purchase &&
        record.status == ReturnStatus.approved &&
        record.stockMovementStatus == StockMovementStatus.pending;
    final canConfirmDispatch =
        widget.canEdit &&
        record.returnType == ReturnType.purchase &&
        record.status == ReturnStatus.approved &&
        record.stockMovementStatus == StockMovementStatus.readyForDispatch;
    final canRecordSettlement =
        widget.canEdit &&
        record.status == ReturnStatus.approved &&
        record.settlementStatus != SettlementStatus.completed &&
        _provider.outstandingSettlementPaise > 0;
    final canCompleteReturn =
        widget.canEdit &&
        record.status == ReturnStatus.approved &&
        record.stockMovementStatus == StockMovementStatus.completed &&
        record.settlementStatus == SettlementStatus.completed;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lifecycle Actions',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (!canApproveOrReject &&
                !canCancel &&
                !canRecordSalesReceipt &&
                !canPrepareDispatch &&
                !canConfirmDispatch &&
                !canRecordSettlement &&
                !canCompleteReturn)
              Text(
                'No pending actions for status "${record.status.label}".',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              )
            else
              Wrap(
                spacing: 12,
                runSpacing: 10,
                children: [
                  if (canApproveOrReject)
                    ElevatedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _openApproveDialog(record),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Approve & Inspect'),
                    ),
                  if (canApproveOrReject)
                    OutlinedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _openRejectDialog(record),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                      ),
                      icon: const Icon(Icons.cancel_outlined, size: 18),
                      label: const Text('Reject Return'),
                    ),
                  if (canRecordSalesReceipt)
                    ElevatedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _openSalesReceiptDialog(record),
                      icon: const Icon(Icons.inventory_outlined, size: 18),
                      label: const Text('Record Physical Receipt'),
                    ),
                  if (canPrepareDispatch)
                    ElevatedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _openPrepareDispatchDialog(record),
                      icon: const Icon(Icons.inventory_2_outlined, size: 18),
                      label: const Text('Prepare Dispatch'),
                    ),
                  if (canConfirmDispatch)
                    ElevatedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _openConfirmDispatchDialog(record),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkGreen,
                      ),
                      icon: const Icon(Icons.local_shipping_outlined, size: 18),
                      label: const Text('Confirm Physical Dispatch'),
                    ),
                  if (canRecordSettlement)
                    ElevatedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _openSettlementDialog(record),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.info,
                      ),
                      icon: const Icon(Icons.payments_outlined, size: 18),
                      label: const Text('Record Settlement'),
                    ),
                  if (canCompleteReturn)
                    ElevatedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _completeSalesReturn(record),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.darkGreen,
                      ),
                      icon: const Icon(Icons.task_alt_outlined, size: 18),
                      label: const Text('Complete Return'),
                    ),
                  if (canCancel)
                    OutlinedButton.icon(
                      onPressed: isBusy
                          ? null
                          : () => _openCancelDialog(record),
                      icon: const Icon(Icons.block_outlined, size: 18),
                      label: const Text('Cancel Return'),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildItemsCard(ReturnRecordModel record) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Returned Items (${record.items.length})',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            for (int i = 0; i < record.items.length; i++) ...[
              _buildItemRow(record.items[i]),
              if (i < record.items.length - 1) const Divider(height: 20),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildItemRow(ReturnItemModel item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Unit Rate: ${formatPaiseAsRupees(item.unitPricePaise)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      'Requested: ${item.formattedRequestedQuantity} ${item.unit ?? ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      'Approved: ${item.formattedApprovedQuantity} ${item.unit ?? ''}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    if (item.isConditionInspected)
                      Text(
                        'Condition: ${item.formattedResalableQuantity} Resalable, '
                        '${item.formattedDamagedQuantity} Damaged',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatPaiseAsRupees(item.requestedAmountPaise),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                formatPaiseAsRupees(item.approvedAmountPaise),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBlue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialAndStockRow(ReturnRecordModel record) {
    final settlements = _provider.selectedReturnSettlements;
    final adjustments = _provider.selectedReturnStockAdjustments;
    final settledPaise = settlements.fold<int>(
      0,
      (sum, entry) => sum + entry.amountPaise,
    );

    final settlementCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Financial Settlements',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                ReturnStatusBadge.settlement(record.settlementStatus),
              ],
            ),
            const SizedBox(height: 12),
            _infoRow(
              'Approved Total',
              formatPaiseAsRupees(record.totalApprovedAmountPaise),
            ),
            const SizedBox(height: 6),
            _infoRow('Total Settled', formatPaiseAsRupees(settledPaise)),
            const SizedBox(height: 6),
            _infoRow(
              'Outstanding',
              formatPaiseAsRupees(_provider.outstandingSettlementPaise),
            ),
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            if (settlements.isEmpty)
              const Text(
                'No settlement transactions recorded yet.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              )
            else
              for (final entry in settlements)
                _buildSettlementHistoryRow(entry),
          ],
        ),
      ),
    );

    final stockCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Stock Adjustments',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                ReturnStatusBadge.stock(record.stockMovementStatus),
              ],
            ),
            if (record.dispatchCarrier != null ||
                record.dispatchReference != null) ...[
              const SizedBox(height: 10),
              Text(
                'Dispatch: ${record.dispatchCarrier ?? '—'} • '
                'Ref: ${record.dispatchReference ?? '—'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 12),
            if (adjustments.isEmpty)
              const Text(
                'No physical stock adjustments posted yet.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              )
            else
              for (final adj in adjustments) _buildStockAdjustmentRow(adj),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 780) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: settlementCard),
              const SizedBox(width: 16),
              Expanded(child: stockCard),
            ],
          );
        }

        return Column(
          children: [settlementCard, const SizedBox(height: 16), stockCard],
        );
      },
    );
  }

  Widget _buildSettlementHistoryRow(SettlementRecordModel entry) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.method.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  '${formatReturnDate(entry.settledAt)}'
                  '${entry.referenceNumber != null ? ' • ${entry.referenceNumber}' : ''}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            formatPaiseAsRupees(entry.amountPaise),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: AppColors.success,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStockAdjustmentRow(StockAdjustmentModel adj) {
    final sign = adj.direction == StockMovementDirection.stockIn ? '+' : '-';
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${adj.productName} (${adj.condition.label})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Text(
                  '${adj.direction.label} • ${formatReturnDate(adj.occurredAt)}'
                  '${adj.reference != null ? ' • ${adj.reference}' : ''}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '$sign${adj.formattedQuantity}',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: adj.direction == StockMovementDirection.stockIn
                  ? AppColors.success
                  : AppColors.error,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineCard(ReturnRecordModel record) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Lifecycle Timeline',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            if (record.history.isEmpty)
              const Text(
                'No lifecycle events recorded.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              )
            else
              for (final event in record.history)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Icon(
                          Icons.fiber_manual_record,
                          size: 10,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.eventType.label,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              '${formatReturnDate(event.timestamp)} • ${event.actor}'
                              '${event.note != null ? ' • ${event.note}' : ''}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 125,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
              fontSize: 13,
            ),
          ),
        ),
      ],
    );
  }
}

class _ApproveInspectionDialog extends StatefulWidget {
  final ReturnRecordModel record;

  const _ApproveInspectionDialog({required this.record});

  @override
  State<_ApproveInspectionDialog> createState() =>
      _ApproveInspectionDialogState();
}

class _ApproveInspectionDialogState extends State<_ApproveInspectionDialog> {
  final Map<String, TextEditingController> _resalableControllers = {};
  final Map<String, TextEditingController> _damagedControllers = {};
  String? _errorText;

  @override
  void initState() {
    super.initState();
    for (final item in widget.record.items) {
      _resalableControllers[item.returnItemId] = TextEditingController(
        text: item.formattedRequestedQuantity,
      );
      _damagedControllers[item.returnItemId] = TextEditingController(text: '0');
    }
  }

  @override
  void dispose() {
    for (final c in _resalableControllers.values) {
      c.dispose();
    }
    for (final c in _damagedControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _confirm() {
    final result = <ReturnItemModel>[];
    var totalApprovedMillis = 0;

    for (final item in widget.record.items) {
      final resText = _resalableControllers[item.returnItemId]!.text.trim();
      final dmgText = _damagedControllers[item.returnItemId]!.text.trim();

      final resNum = resText.isEmpty ? 0 : num.tryParse(resText);
      final dmgNum = dmgText.isEmpty ? 0 : num.tryParse(dmgText);
      if (resNum == null || dmgNum == null || resNum < 0 || dmgNum < 0) {
        setState(() {
          _errorText =
              'Enter valid non-negative quantities for ${item.productName}.';
        });
        return;
      }

      final int resMillis;
      final int dmgMillis;
      try {
        resMillis = quantityToMillis(resNum);
        dmgMillis = quantityToMillis(dmgNum);
      } on ArgumentError {
        setState(() {
          _errorText =
              'Quantities for ${item.productName} support at most 3 decimals.';
        });
        return;
      }

      final approvedMillis = resMillis + dmgMillis;
      if (approvedMillis > item.requestedQuantityMillis) {
        setState(() {
          _errorText =
              'Approved (${formatQuantityMillis(approvedMillis)}) exceeds '
              'requested (${item.formattedRequestedQuantity}) for '
              '${item.productName}.';
        });
        return;
      }

      totalApprovedMillis += approvedMillis;
      result.add(
        item.copyWith(
          approvedQuantityMillis: approvedMillis,
          resalableQuantityMillis: resMillis,
          damagedQuantityMillis: dmgMillis,
          isConditionInspected: true,
        ),
      );
    }

    if (totalApprovedMillis <= 0) {
      setState(() {
        _errorText =
            'Approve at least one item (> 0) or use Reject Return instead.';
      });
      return;
    }

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Approve & Inspect ${widget.record.returnNumber}'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Enter inspected Resalable and Damaged quantities per item. '
                'Their sum becomes the approved return quantity.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              if (_errorText != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorText!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ],
              const SizedBox(height: 14),
              for (final item in widget.record.items) ...[
                Text(
                  '${item.productName} (Requested: ${item.formattedRequestedQuantity} ${item.unit ?? ''})',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: Key('approve_resalable_${item.returnItemId}'),
                        controller: _resalableControllers[item.returnItemId],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Resalable Qty',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        key: Key('approve_damaged_${item.returnItemId}'),
                        controller: _damagedControllers[item.returnItemId],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Damaged Qty',
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _confirm,
          child: const Text('Confirm Approval'),
        ),
      ],
    );
  }
}

class _SettlementFormResult {
  final SettlementMethod method;
  final int amountPaise;
  final String? reference;
  final String? notes;

  const _SettlementFormResult({
    required this.method,
    required this.amountPaise,
    this.reference,
    this.notes,
  });
}

class _RecordSettlementDialog extends StatefulWidget {
  final ReturnRecordModel record;
  final int outstandingPaise;
  final List<SettlementMethod> allowedMethods;
  final SettlementMethod initialMethod;

  const _RecordSettlementDialog({
    required this.record,
    required this.outstandingPaise,
    required this.allowedMethods,
    required this.initialMethod,
  });

  @override
  State<_RecordSettlementDialog> createState() =>
      _RecordSettlementDialogState();
}

class _RecordSettlementDialogState extends State<_RecordSettlementDialog> {
  late SettlementMethod _method;
  late final TextEditingController _amountController;
  late final TextEditingController _referenceController;
  late final TextEditingController _notesController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _method = widget.initialMethod;
    _amountController = TextEditingController(
      text: (widget.outstandingPaise / 100).toStringAsFixed(2),
    );
    _referenceController = TextEditingController();
    _notesController = TextEditingController();
  }

  @override
  void dispose() {
    _amountController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _confirm() {
    final rawText = _amountController.text.trim();
    final parsed = num.tryParse(rawText);
    if (rawText.isEmpty || parsed == null || !parsed.isFinite || parsed <= 0) {
      setState(() {
        _errorText = 'Enter a valid positive settlement amount.';
      });
      return;
    }

    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(rawText)) {
      setState(() {
        _errorText = 'Amount supports at most 2 decimal places (paise).';
      });
      return;
    }

    final int paise;
    try {
      paise = rupeesToPaise(parsed);
    } on ArgumentError {
      setState(() {
        _errorText = 'Invalid rupee amount.';
      });
      return;
    }

    if (paise <= 0 || paise > widget.outstandingPaise) {
      setState(() {
        _errorText =
            'Amount cannot exceed outstanding '
            '${formatPaiseAsRupees(widget.outstandingPaise)}.';
      });
      return;
    }

    final ref = _referenceController.text.trim();
    final notes = _notesController.text.trim();
    Navigator.of(context).pop(
      _SettlementFormResult(
        method: _method,
        amountPaise: paise,
        reference: ref.isEmpty ? null : ref,
        notes: notes.isEmpty ? null : notes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Record Settlement • ${widget.record.returnNumber}'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Outstanding Balance: '
                '${formatPaiseAsRupees(widget.outstandingPaise)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<SettlementMethod>(
                initialValue: _method,
                decoration: const InputDecoration(
                  labelText: 'Settlement Method',
                ),
                items: widget.allowedMethods
                    .map(
                      (m) => DropdownMenuItem<SettlementMethod>(
                        value: m,
                        child: Text(m.label),
                      ),
                    )
                    .toList(growable: false),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _method = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('settlement_amount_field'),
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount (₹) *',
                  errorText: _errorText,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('settlement_reference_field'),
                controller: _referenceController,
                decoration: const InputDecoration(
                  labelText: 'Reference Number (Optional)',
                  hintText: 'NEFT / UPI / Credit Note / Debit Note #',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes (Optional)',
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _confirm,
          child: const Text('Save Settlement'),
        ),
      ],
    );
  }
}

class _RejectReturnDialog extends StatefulWidget {
  final String returnNumber;

  const _RejectReturnDialog({required this.returnNumber});

  @override
  State<_RejectReturnDialog> createState() => _RejectReturnDialogState();
}

class _RejectReturnDialogState extends State<_RejectReturnDialog> {
  final _reasonController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Reject ${widget.returnNumber}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Rejecting a pending return releases reserved quantities on '
            'the original invoice.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reasonController,
            maxLines: 2,
            decoration: InputDecoration(
              labelText: 'Rejection Reason *',
              hintText: 'Enter reason for rejecting this return',
              errorText: _errorText,
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: () {
            final trimmed = _reasonController.text.trim();
            if (trimmed.isEmpty) {
              setState(() => _errorText = 'Rejection reason is required');
              return;
            }
            Navigator.of(context).pop(trimmed);
          },
          child: const Text('Confirm Reject'),
        ),
      ],
    );
  }
}

class _CancelReturnDialog extends StatefulWidget {
  final String returnNumber;

  const _CancelReturnDialog({required this.returnNumber});

  @override
  State<_CancelReturnDialog> createState() => _CancelReturnDialogState();
}

class _CancelReturnDialogState extends State<_CancelReturnDialog> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Cancel ${widget.returnNumber}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Cancelling releases reserved quantities without modifying '
            'stock or financial settlements.',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reasonController,
            decoration: const InputDecoration(
              labelText: 'Cancellation Reason (Optional)',
              hintText: 'Optional remarks',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop((confirmed: false, reason: null)),
          child: const Text('Keep Return'),
        ),
        ElevatedButton(
          onPressed: () {
            final trimmed = _reasonController.text.trim();
            Navigator.of(
              context,
            ).pop((confirmed: true, reason: trimmed.isEmpty ? null : trimmed));
          },
          child: const Text('Confirm Cancel'),
        ),
      ],
    );
  }
}

class _SalesReceiptDialog extends StatefulWidget {
  final ReturnRecordModel record;

  const _SalesReceiptDialog({required this.record});

  @override
  State<_SalesReceiptDialog> createState() => _SalesReceiptDialogState();
}

class _SalesReceiptDialogState extends State<_SalesReceiptDialog> {
  final _receivedByController = TextEditingController(text: 'Warehouse Clerk');
  final _referenceController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _receivedByController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Record Physical Receipt'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Approved quantities will be added into stock '
              '(Resalable / Damaged):',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            for (final item in widget.record.items)
              if (item.approvedQuantityMillis > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• ${item.productName}: '
                    'Resalable ${item.formattedResalableQuantity}, '
                    'Damaged ${item.formattedDamagedQuantity} ${item.unit ?? ''}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            const SizedBox(height: 12),
            TextField(
              controller: _receivedByController,
              decoration: InputDecoration(
                labelText: 'Received By *',
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _referenceController,
              decoration: const InputDecoration(
                labelText: 'GRN / Receipt Reference (Optional)',
                hintText: 'e.g. GRN-2026-01',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final receivedBy = _receivedByController.text.trim();
            if (receivedBy.isEmpty) {
              setState(() => _errorText = 'Receiver name is required');
              return;
            }
            final ref = _referenceController.text.trim();
            Navigator.of(context).pop((
              receivedBy: receivedBy,
              reference: ref.isEmpty ? null : ref,
            ));
          },
          child: const Text('Confirm Receipt'),
        ),
      ],
    );
  }
}

class _PrepareDispatchDialog extends StatefulWidget {
  const _PrepareDispatchDialog();

  @override
  State<_PrepareDispatchDialog> createState() => _PrepareDispatchDialogState();
}

class _PrepareDispatchDialogState extends State<_PrepareDispatchDialog> {
  final _preparedByController = TextEditingController(text: 'Storekeeper');
  final _carrierController = TextEditingController();
  final _referenceController = TextEditingController();
  final _notesController = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _preparedByController.dispose();
    _carrierController.dispose();
    _referenceController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Prepare Purchase Return Dispatch'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Marks return as Ready for Dispatch without deducting '
              'stock yet.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _preparedByController,
              decoration: InputDecoration(
                labelText: 'Prepared By *',
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _carrierController,
              decoration: const InputDecoration(
                labelText: 'Carrier / Transport (Optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _referenceController,
              decoration: const InputDecoration(
                labelText: 'Challan / Dispatch Ref (Optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              decoration: const InputDecoration(
                labelText: 'Packing Notes (Optional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final preparedBy = _preparedByController.text.trim();
            if (preparedBy.isEmpty) {
              setState(() => _errorText = 'Prepared by is required');
              return;
            }
            final carrier = _carrierController.text.trim();
            final ref = _referenceController.text.trim();
            final notes = _notesController.text.trim();
            Navigator.of(context).pop((
              preparedBy: preparedBy,
              carrier: carrier.isEmpty ? null : carrier,
              reference: ref.isEmpty ? null : ref,
              notes: notes.isEmpty ? null : notes,
            ));
          },
          child: const Text('Prepare Dispatch'),
        ),
      ],
    );
  }
}

class _ConfirmDispatchDialog extends StatefulWidget {
  final ReturnRecordModel record;

  const _ConfirmDispatchDialog({required this.record});

  @override
  State<_ConfirmDispatchDialog> createState() => _ConfirmDispatchDialogState();
}

class _ConfirmDispatchDialogState extends State<_ConfirmDispatchDialog> {
  final _dispatchedByController = TextEditingController(
    text: 'Dispatch Supervisor',
  );
  late final TextEditingController _carrierController;
  late final TextEditingController _referenceController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _carrierController = TextEditingController(
      text: widget.record.dispatchCarrier ?? '',
    );
    _referenceController = TextEditingController(
      text: widget.record.dispatchReference ?? '',
    );
  }

  @override
  void dispose() {
    _dispatchedByController.dispose();
    _carrierController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm Physical Dispatch'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Deducts approved resalable and damaged quantities from '
              'stock:',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            for (final item in widget.record.items)
              if (item.approvedQuantityMillis > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    '• ${item.productName}: '
                    'Resalable ${item.formattedResalableQuantity}, '
                    'Damaged ${item.formattedDamagedQuantity} ${item.unit ?? ''}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
            const SizedBox(height: 12),
            TextField(
              controller: _dispatchedByController,
              decoration: InputDecoration(
                labelText: 'Dispatched By *',
                errorText: _errorText,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _carrierController,
              decoration: const InputDecoration(
                labelText: 'Carrier / Transport (Optional)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _referenceController,
              decoration: const InputDecoration(
                labelText: 'LR / Challan Reference (Optional)',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            final dispatchedBy = _dispatchedByController.text.trim();
            if (dispatchedBy.isEmpty) {
              setState(() => _errorText = 'Dispatched by is required');
              return;
            }
            final carrier = _carrierController.text.trim();
            final ref = _referenceController.text.trim();
            Navigator.of(context).pop((
              dispatchedBy: dispatchedBy,
              carrier: carrier.isEmpty ? null : carrier,
              reference: ref.isEmpty ? null : ref,
            ));
          },
          child: const Text('Mark Dispatched'),
        ),
      ],
    );
  }
}
