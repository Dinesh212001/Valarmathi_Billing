import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../models/returns/return_enums.dart';
import '../../models/returns/return_record_model.dart';
import '../../providers/returns/returns_provider.dart';
import 'purchase_return_screen.dart';
import 'return_details_screen.dart';
import 'sales_return_screen.dart';
import 'widgets/return_formatters.dart';
import 'widgets/return_kpi_card.dart';
import 'widgets/return_list_item.dart';
import 'widgets/return_state_views.dart';
import 'widgets/return_status_badge.dart';

enum _ReturnsView { dashboard, salesCreate, purchaseCreate, details }

/// Product Return Management dashboard connected to [ReturnsProvider].
class ReturnsScreen extends StatefulWidget {
  /// Optional external [ReturnsProvider] (used primarily for tests).
  final ReturnsProvider? provider;
  final bool canCreate;
  final bool canEdit;

  const ReturnsScreen({
    super.key,
    this.provider,
    this.canCreate = true,
    this.canEdit = true,
  });

  @override
  State<ReturnsScreen> createState() => _ReturnsScreenState();
}

class _ReturnsScreenState extends State<ReturnsScreen> {
  late final ReturnsProvider _provider;
  late final bool _ownsProvider;
  late final TextEditingController _searchController;

  _ReturnsView _activeView = _ReturnsView.dashboard;
  ReturnRecordModel? _inspectingRecord;

  ReturnType? _selectedTypeFilter;
  ReturnStatus? _selectedStatusFilter;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _ownsProvider = widget.provider == null;
    _provider = widget.provider ?? ReturnsProvider();
    _searchController = TextEditingController();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _provider.loadInitialData();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (_ownsProvider) {
      _provider.dispose();
    }
    super.dispose();
  }

  bool get _hasActiveFilters =>
      _selectedTypeFilter != null ||
      _selectedStatusFilter != null ||
      _searchQuery.trim().isNotEmpty;

  void _clearFilters() {
    setState(() {
      _selectedTypeFilter = null;
      _selectedStatusFilter = null;
      _searchQuery = '';
      _searchController.clear();
    });
  }

  void _returnToDashboard() {
    setState(() {
      _activeView = _ReturnsView.dashboard;
      _inspectingRecord = null;
    });
    _provider.refreshReturns();
    _provider.fetchSalesInvoices();
    _provider.fetchPurchaseInvoices();
  }

  List<ReturnRecordModel> _applyFilters(List<ReturnRecordModel> records) {
    final query = _searchQuery.trim().toLowerCase();
    return records
        .where((record) {
          if (_selectedTypeFilter != null &&
              record.returnType != _selectedTypeFilter) {
            return false;
          }
          if (_selectedStatusFilter != null &&
              record.status != _selectedStatusFilter) {
            return false;
          }
          if (query.isNotEmpty) {
            final matchesNumber = record.returnNumber.toLowerCase().contains(
              query,
            );
            final matchesId = record.returnId.toLowerCase().contains(query);
            final matchesParty = record.partyName.toLowerCase().contains(query);
            final matchesSource = record.sourceDocumentNumber
                .toLowerCase()
                .contains(query);
            if (!matchesNumber &&
                !matchesId &&
                !matchesParty &&
                !matchesSource) {
              return false;
            }
          }
          return true;
        })
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    switch (_activeView) {
      case _ReturnsView.salesCreate:
        return SalesReturnScreen(
          onBack: _returnToDashboard,
          provider: _provider,
        );
      case _ReturnsView.purchaseCreate:
        return PurchaseReturnScreen(
          onBack: _returnToDashboard,
          provider: _provider,
        );
      case _ReturnsView.details:
        return ReturnDetailsScreen(
          returnId: _inspectingRecord!.returnId,
          returnType: _inspectingRecord!.returnType,
          onBack: _returnToDashboard,
          provider: _provider,
          canEdit: widget.canEdit,
        );
      case _ReturnsView.dashboard:
        return Scaffold(
          backgroundColor: AppColors.background,
          body: ListenableBuilder(
            listenable: _provider,
            builder: (context, _) {
              final allReturns = _provider.returns;
              final filteredReturns = _applyFilters(allReturns);

              return SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(context),
                    if (_provider.errorMessage != null) ...[
                      const SizedBox(height: 16),
                      ReturnErrorBanner(
                        message: _provider.errorMessage!,
                        onRetry: _provider.loadInitialData,
                        onDismiss: _provider.clearError,
                      ),
                    ],
                    const SizedBox(height: 24),
                    _buildKpiGrid(),
                    if (widget.canCreate) ...[
                      const SizedBox(height: 28),
                      const Text(
                        'Create Return',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _buildCreateActions(),
                    ],
                    const SizedBox(height: 28),
                    _buildFilterSection(
                      totalCount: allReturns.length,
                      filteredCount: filteredReturns.length,
                    ),
                    const SizedBox(height: 14),
                    _buildReturnsContent(
                      allReturns: allReturns,
                      filteredReturns: filteredReturns,
                    ),
                  ],
                ),
              );
            },
          ),
        );
    }
  }

  Widget _buildHeader(BuildContext context) {
    return Wrap(
      spacing: 16,
      runSpacing: 12,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Product Returns',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            const Text(
              'Manage customer and supplier product returns',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
            ),
          ],
        ),
        OutlinedButton.icon(
          onPressed: _provider.isBusy ? null : _provider.refreshReturns,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      ],
    );
  }

  Widget _buildKpiGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 1100
            ? 4
            : constraints.maxWidth >= 650
            ? 2
            : 1;

        return GridView.count(
          crossAxisCount: crossAxisCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: crossAxisCount == 1 ? 3.5 : 2.1,
          children: [
            ReturnKpiCard(
              title: 'Total Returns',
              value: '${_provider.totalReturnsCount}',
              subtitle: 'All return records',
              icon: Icons.assignment_return_outlined,
              color: AppColors.primaryBlue,
            ),
            ReturnKpiCard(
              title: 'Sales Returns',
              value: '${_provider.salesReturnsCount}',
              subtitle: 'Products returned by customers',
              icon: Icons.shopping_cart_outlined,
              color: AppColors.info,
            ),
            ReturnKpiCard(
              title: 'Purchase Returns',
              value: '${_provider.purchaseReturnsCount}',
              subtitle: 'Products returned to suppliers',
              icon: Icons.local_shipping_outlined,
              color: AppColors.brandGreen,
            ),
            ReturnKpiCard(
              title: 'Pending Returns',
              value: '${_provider.pendingReturnsCount}',
              subtitle: 'Awaiting approval',
              icon: Icons.pending_actions_outlined,
              color: AppColors.warning,
            ),
          ],
        );
      },
    );
  }

  Widget _buildCreateActions() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 650;

        final salesCard = _ReturnActionCard(
          title: 'Sales Return',
          description: 'Record products returned by customers.',
          icon: Icons.assignment_return_outlined,
          color: AppColors.primaryBlue,
          buttonText: 'Create Sales Return',
          onPressed: () {
            setState(() {
              _activeView = _ReturnsView.salesCreate;
            });
          },
        );

        final purchaseCard = _ReturnActionCard(
          title: 'Purchase Return',
          description: 'Record products returned to suppliers.',
          icon: Icons.local_shipping_outlined,
          color: AppColors.darkGreen,
          buttonText: 'Create Purchase Return',
          onPressed: () {
            setState(() {
              _activeView = _ReturnsView.purchaseCreate;
            });
          },
        );

        if (isWide) {
          return Row(
            children: [
              Expanded(child: salesCard),
              const SizedBox(width: 16),
              Expanded(child: purchaseCard),
            ],
          );
        }

        return Column(
          children: [salesCard, const SizedBox(height: 16), purchaseCard],
        );
      },
    );
  }

  Widget _buildFilterSection({
    required int totalCount,
    required int filteredCount,
  }) {
    final countLabel = _hasActiveFilters
        ? 'Showing $filteredCount of $totalCount returns'
        : 'Return Records ($totalCount)';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                countLabel,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            if (_hasActiveFilters)
              TextButton.icon(
                onPressed: _clearFilters,
                icon: const Icon(Icons.clear_all, size: 18),
                label: const Text('Clear Filters'),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: _selectedTypeFilter == null,
                      onSelected: (_) {
                        setState(() {
                          _selectedTypeFilter = null;
                        });
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Sales'),
                      selected: _selectedTypeFilter == ReturnType.sales,
                      onSelected: (_) {
                        setState(() {
                          _selectedTypeFilter = ReturnType.sales;
                        });
                      },
                    ),
                    ChoiceChip(
                      label: const Text('Purchase'),
                      selected: _selectedTypeFilter == ReturnType.purchase,
                      onSelected: (_) {
                        setState(() {
                          _selectedTypeFilter = ReturnType.purchase;
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final isWide = constraints.maxWidth >= 650;

                    final searchField = TextField(
                      controller: _searchController,
                      onChanged: (value) {
                        setState(() {
                          _searchQuery = value;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'Search by return no., ID, invoice, or customer/supplier...',
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                onPressed: () {
                                  setState(() {
                                    _searchQuery = '';
                                    _searchController.clear();
                                  });
                                },
                                icon: const Icon(Icons.close, size: 18),
                                tooltip: 'Clear search',
                              )
                            : null,
                      ),
                    );

                    final statusDropdown =
                        DropdownButtonFormField<ReturnStatus?>(
                          initialValue: _selectedStatusFilter,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                          ),
                          items: [
                            const DropdownMenuItem<ReturnStatus?>(
                              value: null,
                              child: Text('All Statuses'),
                            ),
                            for (final status in ReturnStatus.values)
                              DropdownMenuItem<ReturnStatus?>(
                                value: status,
                                child: Text(status.label),
                              ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _selectedStatusFilter = value;
                            });
                          },
                        );

                    if (isWide) {
                      return Row(
                        children: [
                          Expanded(flex: 3, child: searchField),
                          const SizedBox(width: 12),
                          Expanded(flex: 2, child: statusDropdown),
                        ],
                      );
                    }

                    return Column(
                      children: [
                        searchField,
                        const SizedBox(height: 12),
                        statusDropdown,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReturnsContent({
    required List<ReturnRecordModel> allReturns,
    required List<ReturnRecordModel> filteredReturns,
  }) {
    if (_provider.isLoading && allReturns.isEmpty) {
      return const ReturnLoadingState();
    }

    if (allReturns.isEmpty) {
      return const ReturnEmptyState(
        icon: Icons.assignment_return_outlined,
        title: 'No returns recorded yet',
        message: 'Create a Sales Return or Purchase Return above to track approvals, stock updates, and settlements.',
      );
    }

    if (filteredReturns.isEmpty) {
      return ReturnEmptyState(
        icon: Icons.filter_alt_off_outlined,
        title: 'No matching returns',
        message: 'No return records match the current type, status, or search filter.',
        action: OutlinedButton.icon(
          onPressed: _clearFilters,
          icon: const Icon(Icons.clear_all),
          label: const Text('Clear Filters'),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 820) {
          return Column(
            children: [
              for (final record in filteredReturns)
                ReturnListItemCard(
                  record: record,
                  onView: () => _openDetailPlaceholder(record),
                ),
            ],
          );
        }

        return Card(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: constraints.maxWidth),
              child: DataTable(
                dataRowMinHeight: 56,
                dataRowMaxHeight: 66,
                columns: const [
                  DataColumn(label: Text('Return # / ID')),
                  DataColumn(label: Text('Type')),
                  DataColumn(label: Text('Customer / Supplier')),
                  DataColumn(label: Text('Return Date')),
                  DataColumn(label: Text('Items')),
                  DataColumn(label: Text('Amount')),
                  DataColumn(label: Text('Status')),
                  DataColumn(label: Text('Action')),
                ],
                rows: [
                  for (final record in filteredReturns)
                    DataRow(
                      cells: [
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.returnNumber,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                record.returnId,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(ReturnStatusBadge.type(record.returnType)),
                        DataCell(
                          Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                record.partyName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                record.sourceDocumentNumber,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        DataCell(Text(formatReturnDate(record.returnDate))),
                        DataCell(
                          Text(
                            '${record.items.length} item${record.items.length == 1 ? '' : 's'}',
                          ),
                        ),
                        DataCell(
                          Text(
                            formatPaiseAsRupees(
                              returnDisplayAmountPaise(record),
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(ReturnStatusBadge.approval(record.status)),
                        DataCell(
                          IconButton(
                            onPressed: () => _openDetailPlaceholder(record),
                            icon: const Icon(Icons.visibility_outlined),
                            tooltip: 'View Return Details',
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openDetailPlaceholder(ReturnRecordModel record) {
    setState(() {
      _inspectingRecord = record;
      _activeView = _ReturnsView.details;
    });
  }
}

class _ReturnActionCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final String buttonText;
  final VoidCallback onPressed;

  const _ReturnActionCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.buttonText,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: ElevatedButton(
                      onPressed: onPressed,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: color,
                        foregroundColor: AppColors.textWhite,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Text(buttonText),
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
}
