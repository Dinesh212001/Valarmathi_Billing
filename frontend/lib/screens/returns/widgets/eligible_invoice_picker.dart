import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/returns/return_enums.dart';
import '../../../models/returns/return_source_document.dart';
import 'return_formatters.dart';
import 'return_state_views.dart';

/// Searchable, filterable eligible invoice listing shared by Sales Return and
/// Purchase Return creation screens.
class EligibleInvoicePicker extends StatefulWidget {
  final ReturnType returnType;
  final List<ReturnSourceDocument> invoices;
  final bool isLoading;
  final bool isBusy;
  final Future<void> Function({
    String? search,
    DateTime? dateFrom,
    DateTime? dateTo,
    String? status,
  })
  onFilterChanged;
  final ValueChanged<ReturnSourceDocument> onInvoiceSelected;

  const EligibleInvoicePicker({
    super.key,
    required this.returnType,
    required this.invoices,
    required this.isLoading,
    required this.isBusy,
    required this.onFilterChanged,
    required this.onInvoiceSelected,
  });

  @override
  State<EligibleInvoicePicker> createState() => _EligibleInvoicePickerState();
}

class _EligibleInvoicePickerState extends State<EligibleInvoicePicker> {
  late final TextEditingController _searchController;
  DateTime? _dateFrom;
  DateTime? _dateTo;
  String? _statusFilter;

  bool get _isSales => widget.returnType == ReturnType.sales;
  String get _partyLabel => _isSales ? 'Customer' : 'Supplier';
  String get _eligibleStatusValue => _isSales ? 'issued' : 'received';
  String get _eligibleStatusLabel => _isSales ? 'Issued' : 'Received';

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _applyFilters() async {
    await widget.onFilterChanged(
      search: _searchController.text.trim(),
      dateFrom: _dateFrom,
      dateTo: _dateTo,
      status: _statusFilter,
    );
  }

  Future<void> _clearFilters() async {
    setState(() {
      _searchController.clear();
      _dateFrom = null;
      _dateTo = null;
      _statusFilter = null;
    });
    await _applyFilters();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom
        ? (_dateFrom ?? DateTime.now())
        : (_dateTo ?? _dateFrom ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (isFrom) {
        _dateFrom = picked;
        if (_dateTo != null && _dateTo!.isBefore(picked)) {
          _dateTo = picked;
        }
      } else {
        _dateTo = picked;
        if (_dateFrom != null && _dateFrom!.isAfter(picked)) {
          _dateFrom = picked;
        }
      }
    });
    await _applyFilters();
  }

  bool get _hasFilters =>
      _searchController.text.trim().isNotEmpty ||
      _dateFrom != null ||
      _dateTo != null ||
      _statusFilter != null;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _applyFilters(),
                        decoration: InputDecoration(
                          labelText:
                              'Search ${_isSales ? 'Sales' : 'Purchase'} Invoices',
                          hintText:
                              'Invoice number or ${_partyLabel.toLowerCase()} name',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    _applyFilters();
                                  },
                                  icon: const Icon(Icons.close),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: widget.isBusy ? null : _applyFilters,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primaryBlue,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                      ),
                      icon: const Icon(Icons.search, size: 18),
                      label: const Text('Search'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: widget.isBusy ? null : _applyFilters,
                      icon: const Icon(Icons.refresh, size: 18),
                      label: const Text('Refresh'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: widget.isBusy
                          ? null
                          : () => _pickDate(isFrom: true),
                      icon: const Icon(Icons.date_range, size: 16),
                      label: Text(
                        _dateFrom == null
                            ? 'From Date'
                            : 'From: ${formatReturnDate(_dateFrom!)}',
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: widget.isBusy
                          ? null
                          : () => _pickDate(isFrom: false),
                      icon: const Icon(Icons.date_range, size: 16),
                      label: Text(
                        _dateTo == null
                            ? 'To Date'
                            : 'To: ${formatReturnDate(_dateTo!)}',
                      ),
                    ),
                    SizedBox(
                      width: 220,
                      child: DropdownButtonFormField<String?>(
                        initialValue: _statusFilter,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Invoice Status',
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All Eligible'),
                          ),
                          DropdownMenuItem<String?>(
                            value: _eligibleStatusValue,
                            child: Text(_eligibleStatusLabel),
                          ),
                        ],
                        onChanged: widget.isBusy
                            ? null
                            : (val) {
                                setState(() => _statusFilter = val);
                                _applyFilters();
                              },
                      ),
                    ),
                    if (_hasFilters)
                      TextButton.icon(
                        onPressed: widget.isBusy ? null : _clearFilters,
                        icon: const Icon(Icons.filter_alt_off, size: 16),
                        label: const Text('Clear Filters'),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (widget.isLoading && widget.invoices.isEmpty)
          ReturnLoadingState(
            message:
                'Loading eligible ${_isSales ? 'sales' : 'purchase'} invoices...',
          )
        else if (!widget.isLoading && widget.invoices.isEmpty)
          ReturnEmptyState(
            icon: Icons.receipt_long_outlined,
            title:
                'No ${_isSales ? 'sales' : 'purchase'} invoices available',
            message: _hasFilters
                ? 'No eligible invoices match your current search or date filters.'
                : 'No returnable ${_isSales ? 'sales' : 'purchase'} invoices were found.',
            action: Wrap(
              spacing: 12,
              children: [
                if (_hasFilters)
                  OutlinedButton.icon(
                    onPressed: _clearFilters,
                    icon: const Icon(Icons.filter_alt_off),
                    label: const Text('Clear Filters'),
                  ),
                OutlinedButton.icon(
                  onPressed: _applyFilters,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reload Invoices'),
                ),
              ],
            ),
          )
        else
          RefreshIndicator(
            onRefresh: _applyFilters,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: widget.invoices.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final doc = widget.invoices[index];
                return _InvoiceCard(
                  doc: doc,
                  partyLabel: _partyLabel,
                  isBusy: widget.isBusy,
                  onSelect: () => widget.onInvoiceSelected(doc),
                );
              },
            ),
          ),
      ],
    );
  }
}

class _InvoiceCard extends StatelessWidget {
  final ReturnSourceDocument doc;
  final String partyLabel;
  final bool isBusy;
  final VoidCallback onSelect;

  const _InvoiceCard({
    required this.doc,
    required this.partyLabel,
    required this.isBusy,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final statusLabel = (doc.documentStatus ?? 'Eligible').toUpperCase();
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: isBusy ? null : onSelect,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= 680;
              final info = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        doc.documentNumber,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightBlueBackground,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusLabel,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                      ),
                      Text(
                        formatReturnDate(doc.documentDate),
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$partyLabel: ${doc.partyName} • ${doc.items.length} item(s)',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Total: ${formatPaiseAsRupees(doc.totalAmountPaise)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Paid: ${formatPaiseAsRupees(doc.paidAmountPaise)}',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.success,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        'Outstanding: ${formatPaiseAsRupees(doc.outstandingAmountPaise)}',
                        style: TextStyle(
                          fontSize: 13,
                          color: doc.outstandingAmountPaise > 0
                              ? AppColors.warning
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              );

              final action = ElevatedButton.icon(
                onPressed: isBusy ? null : onSelect,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
                icon: const Icon(Icons.arrow_forward, size: 16),
                label: const Text('Select'),
              );

              if (isWide) {
                return Row(
                  children: [
                    Expanded(child: info),
                    const SizedBox(width: 16),
                    action,
                  ],
                );
              }

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  info,
                  const SizedBox(height: 12),
                  Align(alignment: Alignment.centerRight, child: action),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
