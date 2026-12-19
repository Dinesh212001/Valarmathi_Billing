
import 'dart:convert';
import 'dart:html' as html;
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:flutter/material.dart';
import '../../models/auth/app_user.dart';
import 'package:flutter/services.dart';

import '../sales_orders/sales_orders_screen.dart';
import '../invoices/invoices_screen.dart';
import '../quotations/quotations_screen.dart';
import '../../core/theme/app_colors.dart';
import '../../core/services/customer_api_service.dart';
import '../../services/payments/payments_api_services.dart';
import '../../core/network/api_client.dart';
import '../../services/sales_orders_service.dart';
import '../../services/invoices_service.dart';
import '../../services/quotations_service.dart';

String _formatAddedOn(DateTime? value) {
  if (value == null) return '-';
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')}/${local.month.toString().padLeft(2, '0')}/${local.year}';
}

class Customer {
  String databaseId;
  String customerId;
  String name;
  String type;
  String phone;
  String email;
  String gstNumber;
  String address;
  String city;
  String state;
  String deliveryAddress;
  String deliveryCity;
  String deliveryState;
  double creditLimit;
  double outstanding;
  double totalSales;
  String status;
  DateTime? createdAt;

  Customer({
    this.databaseId = '',
    required this.customerId,
    required this.name,
    required this.type,
    required this.phone,
    required this.email,
    required this.gstNumber,
    required this.address,
    required this.city,
    required this.state,
    this.deliveryAddress = '',
    this.deliveryCity = '',
    this.deliveryState = '',
    required this.creditLimit,
    required this.outstanding,
    required this.totalSales,
    required this.status,
    this.createdAt,
  });
}

class CustomersScreen extends StatefulWidget {
  final AppUser currentUser;

  const CustomersScreen({super.key, required this.currentUser});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String searchQuery = '';
  String selectedType = 'All';
  String selectedStatus = 'All';
  DateTimeRange? selectedAddedDateRange;
  bool outstandingOnly = false;
  bool noBalanceOnly = false;
  String sortBy = 'Name';
  bool sortAscending = true;

  bool _isLoadingCustomers = false;
  String? _customerLoadError;

  final List<Customer> customers = [];

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<void> _loadCustomers() async {
    if (!mounted) return;
    setState(() {
      _isLoadingCustomers = true;
      _customerLoadError = null;
    });

    try {
      final rows = await CustomerApiService.instance.list();
      double number(dynamic value) =>
          value == null ? 0 : (double.tryParse(value.toString()) ?? 0);

      final loadedCustomers = rows.map((row) {
        final id = (row['id'] ?? '').toString();
        final typeValue = (row['type'] ?? 'customer').toString().toLowerCase();
        final isActive = row['isActive'] == true ||
            row['isActive'].toString().toLowerCase() == 'true';

        return Customer(
          databaseId: id,
          customerId: 'CUS-$id',
          name: (row['name'] ?? '').toString(),
          type: typeValue == 'dealer' ? 'Dealer' : 'Customer',
          phone: (row['phone'] ?? '').toString(),
          email: (row['email'] ?? '').toString(),
          gstNumber: (row['gstin'] ?? '').toString(),
          address: (row['address'] ?? '').toString(),
          city: (row['city'] ?? '').toString(),
          state: (row['state'] ?? '').toString(),
          deliveryAddress: (row['deliveryAddress'] ?? '').toString(),
          deliveryCity: (row['deliveryCity'] ?? '').toString(),
          deliveryState: (row['deliveryState'] ?? '').toString(),
          creditLimit: number(row['creditLimit']),
          // Opening balance is the only balance field stored on parties.
          // Live sales/outstanding from invoices and payments will be derived
          // when those modules are connected.
          outstanding: number(row['outstanding'] ?? row['openingBalance']),
          totalSales: number(row['totalSales']),
          status: isActive ? 'Active' : 'Inactive',
          createdAt: DateTime.tryParse((row['createdAt'] ?? '').toString()),
        );
      }).toList();

      if (!mounted) return;
      setState(() {
        customers
          ..clear()
          ..addAll(loadedCustomers);
        _isLoadingCustomers = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoadingCustomers = false;
        _customerLoadError = error.toString();
      });
      _showMessage('Could not load customers: $error');
    }
  }


  List<Customer> get filteredCustomers {
    final result = customers.where((customer) {
      final query = searchQuery.toLowerCase().trim();

      final searchMatch =
          customer.name.toLowerCase().contains(query) ||
          customer.customerId.toLowerCase().contains(query) ||
          customer.phone.contains(query) ||
          customer.email.toLowerCase().contains(query) ||
          customer.gstNumber.toLowerCase().contains(query) ||
          customer.city.toLowerCase().contains(query) ||
          customer.address.toLowerCase().contains(query);

      final typeMatch =
          selectedType == 'All' || customer.type == selectedType;

      final statusMatch =
          selectedStatus == 'All' || customer.status == selectedStatus;

      final balanceMatch =
          (!outstandingOnly || customer.outstanding > 0) &&
          (!noBalanceOnly || customer.outstanding <= 0);

      final createdAt = customer.createdAt?.toLocal();
      final dateMatch = selectedAddedDateRange == null ||
          (createdAt != null &&
              !createdAt.isBefore(DateTime(
                selectedAddedDateRange!.start.year,
                selectedAddedDateRange!.start.month,
                selectedAddedDateRange!.start.day,
              )) &&
              createdAt.isBefore(DateTime(
                selectedAddedDateRange!.end.year,
                selectedAddedDateRange!.end.month,
                selectedAddedDateRange!.end.day,
              ).add(const Duration(days: 1))));

      return searchMatch &&
          typeMatch &&
          statusMatch &&
          balanceMatch &&
          dateMatch;
    }).toList();

    result.sort((a, b) {
      int comparison;
      switch (sortBy) {
        case 'Outstanding':
          comparison = a.outstanding.compareTo(b.outstanding);
          break;
        case 'Sales':
          comparison = a.totalSales.compareTo(b.totalSales);
          break;
        case 'Recent':
          comparison = b.customerId.compareTo(a.customerId);
          break;
        default:
          comparison = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      }
      return sortAscending ? comparison : -comparison;
    });

    return result;
  }

  int get totalCustomers =>
      customers.where((c) => c.type == 'Customer').length;

  int get totalDealers =>
      customers.where((c) => c.type == 'Dealer').length;

  double get totalOutstanding =>
      customers.fold(0, (sum, customer) => sum + customer.outstanding);

  double get totalSales =>
      customers.fold(0, (sum, customer) => sum + customer.totalSales);

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(MediaQuery.of(context).size.width < 600 ? 12 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 24),
          _buildStats(),
          const SizedBox(height: 14),
          _buildFilters(),
          const SizedBox(height: 14),
          _buildQuickTools(),
          const SizedBox(height: 20),
          _buildCustomerList(),
        ],
      ),
    );
  }

  // =====================================================
  // HEADER
  // =====================================================

  Widget _buildHeader() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 600) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _title(),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: _headerActions(isMobile: true),
              ),
            ],
          );
        }

        return Row(
          children: [
            Expanded(child: _title()),
            _headerActions(isMobile: false),
          ],
        );
      },
    );
  }

  Widget _title() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Customers & Dealers',
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: 6),
        Text(
          'Manage customers, dealers and their account details',
          style: TextStyle(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _headerActions({required bool isMobile}) {
    final exportButton = OutlinedButton.icon(
      onPressed: _exportCustomers,
      icon: const Icon(Icons.file_download_outlined),
      label: const Text('Export'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.woodBrown,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        side: BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );

    final addButton = ElevatedButton.icon(
      onPressed: _openCustomerForm,
      icon: const Icon(Icons.person_add_alt_1),
      label: const Text('Add Customer'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.woodBrown,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );

    if (isMobile) {
      return Row(
        children: [
          Expanded(child: exportButton),
          const SizedBox(width: 10),
          Expanded(child: addButton),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        exportButton,
        const SizedBox(width: 10),
        addButton,
      ],
    );
  }

  Future<void> _exportCustomers() async {
    final trackingFilterController = TextEditingController();
    String exportScope = 'Both';
    String exportStatus = 'All';
    String exportPeriod = 'Monthly';
    int exportYear = DateTime.now().year.clamp(2000, 2050).toInt();
    int exportMonth = DateTime.now().month;
    DateTime exportDate = DateTime.now();
    DateTime exportWeekStart = DateTime.now().subtract(
      Duration(days: DateTime.now().weekday - 1),
    );

    DateTime firstWeekStartForYear(int year) {
      final firstDay = DateTime(year, 1, 1);
      return firstDay.subtract(Duration(days: firstDay.weekday - 1));
    }

    List<DateTime> weeksForYear(int year) {
      final weeks = <DateTime>[];
      var weekStart = firstWeekStartForYear(year);
      final lastDay = DateTime(year, 12, 31);
      while (!weekStart.isAfter(lastDay)) {
        weeks.add(weekStart);
        weekStart = weekStart.add(const Duration(days: 7));
      }
      return weeks;
    }

    String weekLabel(DateTime start) {
      final end = start.add(const Duration(days: 6));
      final startText = '${start.day.toString().padLeft(2, '0')} ${DateFormatMonth.name(start.month).substring(0, 3)} ${start.year}';
      final endText = '${end.day.toString().padLeft(2, '0')} ${DateFormatMonth.name(end.month).substring(0, 3)} ${end.year}';
      return '$startText - $endText';
    }

    final exportOptions = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: const Row(
                children: [
                  Icon(Icons.table_view_rounded, color: AppColors.woodBrown),
                  SizedBox(width: 10),
                  Expanded(child: Text('Customer & Dealer Excel Report')),
                ],
              ),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('REPORT PERIOD', style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w800,
                        letterSpacing: 1, color: AppColors.textSecondary)),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        value: exportPeriod,
                        decoration: _formDecoration('Select report period').copyWith(
                          prefixIcon: const Icon(Icons.calendar_month_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Weekly', child: Text('Weekly')),
                          DropdownMenuItem(value: 'Monthly', child: Text('Monthly')),
                          DropdownMenuItem(value: 'Yearly', child: Text('Yearly')),
                          DropdownMenuItem(value: 'All Time', child: Text('All Time')),
                        ],
                        onChanged: (value) {
                          if (value != null) setDialogState(() => exportPeriod = value);
                        },
                      ),
                      if (exportPeriod == 'Weekly') ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          value: exportYear,
                          isExpanded: true,
                          decoration: _formDecoration('Select year').copyWith(
                            prefixIcon: const Icon(Icons.calendar_today_outlined),
                          ),
                          items: List.generate(51, (index) {
                            final year = 2000 + index;
                            return DropdownMenuItem<int>(
                              value: year,
                              child: Text('$year'),
                            );
                          }),
                          onChanged: (value) {
                            if (value == null) return;
                            setDialogState(() {
                              exportYear = value;
                              exportWeekStart = firstWeekStartForYear(value);
                              exportDate = exportWeekStart;
                            });
                          },
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<DateTime>(
                          value: weeksForYear(exportYear).contains(exportWeekStart)
                              ? exportWeekStart
                              : firstWeekStartForYear(exportYear),
                          isExpanded: true,
                          menuMaxHeight: 360,
                          decoration: _formDecoration('Select week').copyWith(
                            prefixIcon: const Icon(Icons.date_range_outlined),
                          ),
                          items: weeksForYear(exportYear).asMap().entries.map((entry) {
                            final weekNumber = entry.key + 1;
                            final weekStart = entry.value;
                            return DropdownMenuItem<DateTime>(
                              value: weekStart,
                              child: Text('Week $weekNumber  •  ${weekLabel(weekStart)}'),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value == null) return;
                            setDialogState(() {
                              exportWeekStart = value;
                              exportDate = value;
                            });
                          },
                        ),
                      ],
                      if (exportPeriod == 'Monthly') ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          value: exportMonth,
                          isExpanded: true,
                          decoration: _formDecoration('Select month').copyWith(
                            prefixIcon: const Icon(Icons.calendar_month_outlined),
                          ),
                          items: List.generate(12, (index) {
                            final month = index + 1;
                            return DropdownMenuItem<int>(
                              value: month,
                              child: Text(DateFormatMonth.name(month)),
                            );
                          }),
                          onChanged: (value) {
                            if (value != null) setDialogState(() => exportMonth = value);
                          },
                        ),
                        const SizedBox(height: 10),
                        DropdownButtonFormField<int>(
                          value: exportYear,
                          isExpanded: true,
                          decoration: _formDecoration('Select year').copyWith(
                            prefixIcon: const Icon(Icons.calendar_today_outlined),
                          ),
                          items: List.generate(51, (index) {
                            final year = 2000 + index;
                            return DropdownMenuItem<int>(
                              value: year,
                              child: Text('$year'),
                            );
                          }),
                          onChanged: (value) {
                            if (value != null) setDialogState(() => exportYear = value);
                          },
                        ),
                      ],
                      if (exportPeriod == 'Yearly') ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<int>(
                          value: exportYear,
                          isExpanded: true,
                          menuMaxHeight: 360,
                          decoration: _formDecoration('Select year').copyWith(
                            prefixIcon: const Icon(Icons.calendar_today_outlined),
                          ),
                          items: List.generate(51, (index) {
                            final year = 2000 + index;
                            return DropdownMenuItem<int>(
                              value: year,
                              child: Text('$year'),
                            );
                          }),
                          onChanged: (value) {
                            if (value != null) setDialogState(() => exportYear = value);
                          },
                        ),
                      ],
                      const SizedBox(height: 18),
                      const Text('RECORD TYPE', style: TextStyle(
                        fontSize: 11, fontWeight: FontWeight.w800,
                        letterSpacing: 1, color: AppColors.textSecondary)),
                      const SizedBox(height: 6),
                      RadioListTile<String>(
                        value: 'Customer', groupValue: exportScope,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Customers only'),
                        onChanged: (value) { if (value != null) setDialogState(() => exportScope = value); },
                      ),
                      RadioListTile<String>(
                        value: 'Dealer', groupValue: exportScope,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Dealers only'),
                        onChanged: (value) { if (value != null) setDialogState(() => exportScope = value); },
                      ),
                      RadioListTile<String>(
                        value: 'Both', groupValue: exportScope,
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Customers + Dealers (separate sheets)'),
                        onChanged: (value) { if (value != null) setDialogState(() => exportScope = value); },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: trackingFilterController,
                        decoration: _formDecoration('Search filter',
                          hint: 'Name, address, phone or customer ID').copyWith(
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: trackingFilterController.text.isEmpty ? null :
                            IconButton(icon: const Icon(Icons.clear), onPressed: () {
                              trackingFilterController.clear(); setDialogState(() {});
                            }),
                        ),
                        onChanged: (_) => setDialogState(() {}),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: exportStatus,
                        decoration: _formDecoration('Account status'),
                        items: const [
                          DropdownMenuItem(value: 'All', child: Text('All statuses')),
                          DropdownMenuItem(value: 'Active', child: Text('Active')),
                          DropdownMenuItem(value: 'Inactive', child: Text('Inactive')),
                        ],
                        onChanged: (value) { if (value != null) setDialogState(() => exportStatus = value); },
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: AppColors.woodBrown.withOpacity(.07),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Row(children: [
                          Icon(Icons.info_outline, size: 18, color: AppColors.woodBrown),
                          SizedBox(width: 8),
                          Expanded(child: Text(
                            'Weekly, monthly and yearly reports use the account creation date.',
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          )),
                        ]),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
                ElevatedButton.icon(
                  onPressed: () => Navigator.pop(dialogContext, {
                    'scope': exportScope,
                    'status': exportStatus,
                    'period': exportPeriod,
                    'year': exportYear.toString(),
                    'month': exportMonth.toString(),
                    'date': exportDate.toIso8601String().substring(0, 10),
                    'query': trackingFilterController.text.trim(),
                  }),
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Download Excel'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.woodBrown,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
    trackingFilterController.dispose();
    if (exportOptions == null) return;

    final scope = exportOptions['scope'] ?? 'Both';
    final status = exportOptions['status'] ?? 'All';
    final period = exportOptions['period'] ?? 'Monthly';
    final selectedYear = int.tryParse(exportOptions['year'] ?? '') ?? DateTime.now().year;
    final selectedMonthForLabel = int.tryParse(exportOptions['month'] ?? '') ?? DateTime.now().month;
    final selectedDateForLabel = DateTime.tryParse(exportOptions['date'] ?? '') ?? DateTime.now();
    final reportPeriodLabel = period == 'Yearly'
        ? 'Year $selectedYear'
        : period == 'Monthly'
            ? '${DateFormatMonth.name(selectedMonthForLabel)} $selectedYear'
            : period == 'Weekly'
                ? 'Week of ${selectedDateForLabel.day.toString().padLeft(2, '0')}-${DateFormatMonth.name(selectedDateForLabel.month).substring(0, 3)}-$selectedYear'
                : 'All Time';
    final query = (exportOptions['query'] ?? '').toLowerCase();

    // Fetch the selected report period from the backend so reports are not
    // limited to the records currently loaded on the screen.
    final reportRows = await CustomerApiService.instance.list(
      search: query,
      period: period == 'All Time' ? 'all' : period.toLowerCase(),
      year: (period == 'Yearly' || period == 'Monthly') ? selectedYear : null,
      month: period == 'Monthly' ? int.tryParse(exportOptions['month'] ?? '') : null,
      date: period == 'Weekly' ? DateTime.tryParse(exportOptions['date'] ?? '') : null,
      status: status == 'All' ? null : status.toLowerCase(),
    );

    double reportNumber(dynamic value) =>
        value == null ? 0 : (double.tryParse(value.toString()) ?? 0);

    final reportCustomers = reportRows.map((row) {
      final id = (row['id'] ?? '').toString();
      final typeValue = (row['type'] ?? 'customer').toString().toLowerCase();
      final activeValue = row['isActive'];
      final isActive = activeValue == true ||
          activeValue.toString().toLowerCase() == 'true';

      return Customer(
        databaseId: id,
        customerId: 'CUS-$id',
        name: (row['name'] ?? '').toString(),
        type: typeValue == 'dealer' ? 'Dealer' : 'Customer',
        phone: (row['phone'] ?? '').toString(),
        email: (row['email'] ?? '').toString(),
        gstNumber: (row['gstin'] ?? '').toString(),
        address: (row['address'] ?? '').toString(),
        city: (row['city'] ?? '').toString(),
        state: (row['state'] ?? '').toString(),
        deliveryAddress: (row['deliveryAddress'] ?? '').toString(),
        deliveryCity: (row['deliveryCity'] ?? '').toString(),
        deliveryState: (row['deliveryState'] ?? '').toString(),
        creditLimit: reportNumber(row['creditLimit']),
        outstanding: reportNumber(row['outstanding'] ?? row['openingBalance']),
        totalSales: reportNumber(row['totalSales']),
        status: isActive ? 'Active' : 'Inactive',
        createdAt: DateTime.tryParse((row['createdAt'] ?? '').toString()),
      );
    }).toList();

    final now = DateTime.now();
    final selectedDate = DateTime.tryParse(exportOptions['date'] ?? '') ?? now;
    final selectedMonth = int.tryParse(exportOptions['month'] ?? '') ?? now.month;
    final DateTime? fromDate;
    final DateTime? untilDate;
    if (period == 'Weekly') {
      final anchor = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);
      fromDate = anchor.subtract(Duration(days: anchor.weekday - 1));
      untilDate = fromDate.add(const Duration(days: 7));
    } else if (period == 'Monthly') {
      fromDate = DateTime(selectedYear, selectedMonth, 1);
      untilDate = DateTime(selectedYear, selectedMonth + 1, 1);
    } else if (period == 'Yearly') {
      fromDate = DateTime(selectedYear, 1, 1);
      untilDate = DateTime(selectedYear + 1, 1, 1);
    } else {
      fromDate = null;
      untilDate = null;
    }

    bool matches(Customer customer) {
      final statusMatch = status == 'All' || customer.status == status;
      final queryMatch = query.isEmpty ||
          customer.name.toLowerCase().contains(query) ||
          customer.customerId.toLowerCase().contains(query) ||
          customer.address.toLowerCase().contains(query) ||
          customer.phone.toLowerCase().contains(query);
      final created = customer.createdAt;
      final dateMatch = fromDate == null || (created != null &&
          !created.isBefore(fromDate) && created.isBefore(untilDate!));
      return statusMatch && queryMatch && dateMatch;
    }

    final customerRecords = reportCustomers.where((c) => c.type.toLowerCase() == 'customer' && matches(c)).toList()
      ..sort((a, b) => (a.createdAt ?? DateTime(1900)).compareTo(b.createdAt ?? DateTime(1900)));
    final dealerRecords = reportCustomers.where((c) => c.type.toLowerCase() == 'dealer' && matches(c)).toList()
      ..sort((a, b) => (a.createdAt ?? DateTime(1900)).compareTo(b.createdAt ?? DateTime(1900)));

    final hasRecords = scope == 'Customer' ? customerRecords.isNotEmpty
        : scope == 'Dealer' ? dealerRecords.isNotEmpty
        : customerRecords.isNotEmpty || dealerRecords.isNotEmpty;
    if (!hasRecords) {
      _showMessage('No records found for the selected $period report. Check that the backend returns createdAt.');
      return;
    }

    final workbook = xl.Excel.createExcel();
    final sheetNames = <String>[];
    if (scope == 'Customer' || scope == 'Both') {
      _appendTrackingSheet(workbook, 'Customers', customerRecords, reportPeriodLabel);
      sheetNames.add('Customers');
    }
    if (scope == 'Dealer' || scope == 'Both') {
      _appendTrackingSheet(workbook, 'Dealers', dealerRecords, reportPeriodLabel);
      sheetNames.add('Dealers');
    }
    workbook.setDefaultSheet(sheetNames.first);
    workbook.delete('Sheet1');

    final encoded = workbook.encode();
    if (encoded == null) {
      _showMessage('Could not create the Excel report.');
      return;
    }
    final fileBytes = Uint8List.fromList(encoded);
    final blob = html.Blob([fileBytes], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    final downloadUrl = html.Url.createObjectUrlFromBlob(blob);
    final stamp = DateTime.now().toIso8601String().substring(0, 10);
    final typeName = scope == 'Both' ? 'customers_dealers' : scope.toLowerCase();
    final fileName = '${typeName}_${reportPeriodLabel.toLowerCase().replaceAll(' ', '_')}_report_$stamp.xlsx';
    final anchor = html.AnchorElement(href: downloadUrl)
      ..download = fileName
      ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(downloadUrl);
    _showMessage('Excel downloaded: ${customerRecords.length} customers, ${dealerRecords.length} dealers ($reportPeriodLabel).');
  }

  void _appendTrackingSheet(
    xl.Excel workbook,
    String sheetName,
    List<Customer> records,
    String period,
  ) {
    final sheet = workbook[sheetName];
    final headers = <String>[
      'Customer ID', 'Name', 'Account Type', 'Added On', 'Phone Number',
      'Email', 'GST Number', 'Billing Address', 'City', 'State',
      'Delivery Address', 'Delivery City', 'Delivery State', 'Status',
      'Credit Limit', 'Outstanding', 'Total Sales',
    ];
    sheet.appendRow([xl.TextCellValue('VALARMATHI INDUSTRIES')]);
    sheet.appendRow([xl.TextCellValue('$sheetName REPORT  |  $period')]);
    sheet.appendRow([xl.TextCellValue('Generated: ${DateTime.now().toString().substring(0, 16)}  |  Total Records: ${records.length}')]);
    sheet.appendRow(headers.map((h) => xl.TextCellValue(h)).toList());

    for (final customer in records) {
      sheet.appendRow([
        xl.TextCellValue(customer.customerId),
        xl.TextCellValue(customer.name),
        xl.TextCellValue(customer.type),
        xl.TextCellValue(customer.createdAt == null ? '' : _formatAddedOn(customer.createdAt)),
        xl.TextCellValue(customer.phone),
        xl.TextCellValue(customer.email),
        xl.TextCellValue(customer.gstNumber),
        xl.TextCellValue(customer.address),
        xl.TextCellValue(customer.city),
        xl.TextCellValue(customer.state),
        xl.TextCellValue(customer.deliveryAddress),
        xl.TextCellValue(customer.deliveryCity),
        xl.TextCellValue(customer.deliveryState),
        xl.TextCellValue(customer.status),
        xl.DoubleCellValue(customer.creditLimit),
        xl.DoubleCellValue(customer.outstanding),
        xl.DoubleCellValue(customer.totalSales),
      ]);
    }

    // Consistent Valarmathi Industries Excel theme: blue + green + white.
    final brandBlue = xl.ExcelColor.fromHexString('#0757A6');
    final deepBlue = xl.ExcelColor.fromHexString('#123B68');
    final brandGreen = xl.ExcelColor.fromHexString('#75C82A');
    final white = xl.ExcelColor.fromHexString('#FFFFFF');
    final paleBlue = xl.ExcelColor.fromHexString('#EAF3FC');
    final paleGreen = xl.ExcelColor.fromHexString('#EEF9E7');
    final zebra = xl.ExcelColor.fromHexString('#F4F8FC');
    final grey = xl.ExcelColor.fromHexString('#61758A');
    final border = xl.Border(
      borderStyle: xl.BorderStyle.Thin,
      borderColorHex: xl.ExcelColor.fromHexString('#DCE7F2'),
    );
    final titleStyle = xl.CellStyle(
      bold: true,
      fontSize: 16,
      fontColorHex: white,
      backgroundColorHex: brandBlue,
      horizontalAlign: xl.HorizontalAlign.Center,
      verticalAlign: xl.VerticalAlign.Center,
    );
    final subtitleStyle = xl.CellStyle(
      bold: true,
      fontSize: 12,
      fontColorHex: deepBlue,
      backgroundColorHex: paleGreen,
      horizontalAlign: xl.HorizontalAlign.Center,
      verticalAlign: xl.VerticalAlign.Center,
    );
    final infoStyle = xl.CellStyle(
      fontColorHex: grey,
      backgroundColorHex: paleBlue,
      horizontalAlign: xl.HorizontalAlign.Center,
      verticalAlign: xl.VerticalAlign.Center,
    );
    final headerStyle = xl.CellStyle(
      bold: true,
      fontColorHex: white,
      backgroundColorHex: deepBlue,
      horizontalAlign: xl.HorizontalAlign.Center,
      verticalAlign: xl.VerticalAlign.Center,
      textWrapping: xl.TextWrapping.WrapText,
      leftBorder: border,
      rightBorder: border,
      topBorder: border,
      bottomBorder: xl.Border(
        borderStyle: xl.BorderStyle.Medium,
        borderColorHex: brandGreen,
      ),
    );
    final moneyStyle = xl.CellStyle(
      horizontalAlign: xl.HorizontalAlign.Right,
      verticalAlign: xl.VerticalAlign.Center,
      numberFormat: xl.NumFormat.custom(formatCode: '₹#,##,##0.00'),
      leftBorder: border,
      rightBorder: border,
      topBorder: border,
      bottomBorder: border,
    );
    final bodyStyle = xl.CellStyle(
      verticalAlign: xl.VerticalAlign.Center,
      leftBorder: border,
      rightBorder: border,
      topBorder: border,
      bottomBorder: border,
    );
    final zebraStyle = xl.CellStyle(
      backgroundColorHex: zebra,
      verticalAlign: xl.VerticalAlign.Center,
      leftBorder: border,
      rightBorder: border,
      topBorder: border,
      bottomBorder: border,
    );
    // Merge the three report heading rows across all columns so the text
    // is centered across the full Excel report width.
    final lastColumn = headers.length - 1;
    for (var row = 0; row < 3; row++) {
      sheet.merge(
        xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row),
        xl.CellIndex.indexByColumnRow(columnIndex: lastColumn, rowIndex: row),
      );
    }

    for (var col = 0; col < headers.length; col++) {
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 0)).cellStyle = titleStyle;
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 1)).cellStyle = subtitleStyle;
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 2)).cellStyle = infoStyle;
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 3)).cellStyle = headerStyle;
    }
    for (var row = 4; row < records.length + 4; row++) {
      for (var col = 0; col < headers.length; col++) {
        final cell = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row),
        );
        cell.cellStyle = row.isOdd ? zebraStyle : bodyStyle;
        if (col >= 14 && col <= 16) {
          cell.cellStyle = row.isOdd
              ? xl.CellStyle(
                  backgroundColorHex: zebra,
                  horizontalAlign: xl.HorizontalAlign.Right,
                  verticalAlign: xl.VerticalAlign.Center,
                  numberFormat: xl.NumFormat.custom(formatCode: '₹#,##,##0.00'),
                  leftBorder: border,
                  rightBorder: border,
                  topBorder: border,
                  bottomBorder: border,
                )
              : moneyStyle;
        }
      }
    }
    final widths = <int, double>{
      0: 16, 1: 24, 2: 15, 3: 15, 4: 17, 5: 28, 6: 18,
      7: 32, 8: 16, 9: 16, 10: 32, 11: 17, 12: 17, 13: 14,
      14: 16, 15: 16, 16: 16,
    };
    widths.forEach((column, width) => sheet.setColumnWidth(column, width));
    sheet.setRowHeight(0, 32);
    sheet.setRowHeight(1, 25);
    sheet.setRowHeight(2, 22);
    sheet.setRowHeight(3, 38);
    sheet.setColumnWidth(0, 18);
  }

  // =====================================================
  // STATISTICS
  // =====================================================

  Widget _buildStats() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.of(context).size.width;
        final columns = screenWidth >= 1100 ? 4 : 2;
        final isPhone = screenWidth < 600;

        return GridView.count(
          crossAxisCount: columns,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: isPhone ? 10 : 14,
          mainAxisSpacing: isPhone ? 10 : 14,
          childAspectRatio: screenWidth >= 1100 ? 4.0 : (isPhone ? 1.55 : 2.8),
          children: [
            _statCard(
              'Total Customers',
              totalCustomers.toString(),
              Icons.people_outline,
              AppColors.woodBrown,
            ),
            _statCard(
              'Total Dealers',
              totalDealers.toString(),
              Icons.store_outlined,
              AppColors.caramel,
            ),
            _statCard(
              'Outstanding',
              _currency(totalOutstanding),
              Icons.account_balance_wallet_outlined,
              AppColors.warning,
            ),
            _statCard(
              'Total Sales',
              _currency(totalSales),
              Icons.trending_up,
              AppColors.success,
            ),
          ],
        );
      },
    );
  }

  Widget _statCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    final isPhone = MediaQuery.of(context).size.width < 600;

    return Container(
      padding: EdgeInsets.all(isPhone ? 10 : 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Container(
            height: isPhone ? 34 : 38,
            width: isPhone ? 34 : 38,
            decoration: BoxDecoration(
              color: color.withOpacity(0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: isPhone ? 18 : 20),
          ),
          SizedBox(width: isPhone ? 8 : 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: isPhone ? 10 : 11,
                    height: 1.0,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isPhone ? 15 : 17,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                    height: 1.0,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // SEARCH AND FILTERS
  // =====================================================

  Widget _buildFilters() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < 650) {
            return Column(
              children: [
                _searchField(),
                const SizedBox(height: 12),
                _typeFilter(),
                const SizedBox(height: 12),
                _statusFilter(),
                const SizedBox(height: 12),
                _addedDateFilter(),
              ],
            );
          }

          return Row(
            children: [
              Expanded(flex: 2, child: _searchField()),
              const SizedBox(width: 12),
              Expanded(child: _typeFilter()),
              const SizedBox(width: 12),
              Expanded(child: _statusFilter()),
              const SizedBox(width: 12),
              Expanded(child: _addedDateFilter()),
            ],
          );
        },
      ),
    );
  }

  Widget _searchField() {
    return TextField(
      onChanged: (value) {
        setState(() {
          searchQuery = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Search by GSTIN, name, phone, ID or email...',
        prefixIcon: const Icon(Icons.search),
        filled: true,
        fillColor: AppColors.background,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }


  Widget _addedDateFilter() {
    final range = selectedAddedDateRange;
    final label = range == null
        ? 'All Added Dates'
        : '${_formatAddedOn(range.start)} - ${_formatAddedOn(range.end)}';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final now = DateTime.now();
        final picked = await showDateRangePicker(
          context: context,
          firstDate: DateTime(2000),
          lastDate: DateTime(now.year + 5, 12, 31),
          initialDateRange: selectedAddedDateRange,
          helpText: 'Filter customers by Added On date',
          saveText: 'APPLY',
        );
        if (!mounted) return;
        if (picked != null) {
          setState(() => selectedAddedDateRange = picked);
        }
      },
      child: InputDecorator(
        decoration: _filterDecoration('Added On Date').copyWith(
          prefixIcon: const Icon(Icons.date_range),
          suffixIcon: range == null
              ? const Icon(Icons.arrow_drop_down)
              : IconButton(
                  tooltip: 'Clear date filter',
                  icon: const Icon(Icons.close),
                  onPressed: () =>
                      setState(() => selectedAddedDateRange = null),
                ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: range == null ? Colors.black54 : Colors.black87,
          ),
        ),
      ),
    );
  }

  Widget _typeFilter() {
    return DropdownButtonFormField<String>(
      value: selectedType,
      decoration: _filterDecoration('Customer Type'),
      items: const [
        DropdownMenuItem(value: 'All', child: Text('All Types')),
        DropdownMenuItem(value: 'Customer', child: Text('Customer')),
        DropdownMenuItem(value: 'Dealer', child: Text('Dealer')),
      ],
      onChanged: (value) {
        setState(() {
          selectedType = value!;
        });
      },
    );
  }

  Widget _statusFilter() {
    return DropdownButtonFormField<String>(
      value: selectedStatus,
      decoration: _filterDecoration('Status'),
      items: const [
        DropdownMenuItem(value: 'All', child: Text('All Status')),
        DropdownMenuItem(value: 'Active', child: Text('Active')),
        DropdownMenuItem(value: 'Inactive', child: Text('Inactive')),
      ],
      onChanged: (value) {
        setState(() {
          selectedStatus = value!;
        });
      },
    );
  }

  InputDecoration _filterDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }

  // =====================================================
  // QUICK FILTERS AND SORT
  // =====================================================

  Widget _buildQuickTools() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 10,
        children: [
          const Text(
            'Quick view',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          FilterChip(
            label: const Text('All customers'),
            selected: !outstandingOnly && !noBalanceOnly,
            onSelected: (_) {
              setState(() {
                outstandingOnly = false;
                noBalanceOnly = false;
              });
            },
            selectedColor: AppColors.woodBrown.withOpacity(0.12),
            checkmarkColor: AppColors.woodBrown,
          ),
          FilterChip(
            label: const Text('With balance'),
            avatar: const Icon(Icons.account_balance_wallet_outlined, size: 17),
            selected: outstandingOnly,
            onSelected: (value) {
              setState(() {
                outstandingOnly = value;
                if (value) noBalanceOnly = false;
              });
            },
            selectedColor: AppColors.warning.withOpacity(0.14),
            checkmarkColor: AppColors.warning,
          ),
          FilterChip(
            label: const Text('Fully paid'),
            avatar: const Icon(Icons.check_circle_outline, size: 17),
            selected: noBalanceOnly,
            onSelected: (value) {
              setState(() {
                noBalanceOnly = value;
                if (value) outstandingOnly = false;
              });
            },
            selectedColor: AppColors.success.withOpacity(0.12),
            checkmarkColor: AppColors.success,
          ),
          FilterChip(
            label: const Text('Inactive'),
            avatar: const Icon(Icons.pause_circle_outline, size: 17),
            selected: selectedStatus == 'Inactive',
            onSelected: (value) {
              setState(() => selectedStatus = value ? 'Inactive' : 'All');
            },
            selectedColor: AppColors.textSecondary.withOpacity(0.12),
          ),
          const SizedBox(width: 4),
          const Text(
            'Sort by',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          SizedBox(
            width: 145,
            child: DropdownButtonFormField<String>(
              value: sortBy,
              isDense: true,
              isExpanded: true,
              menuMaxHeight: 320,
              decoration: InputDecoration(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                filled: true,
                fillColor: AppColors.background,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide(color: AppColors.border),
                ),
              ),
              items: const [
                DropdownMenuItem(value: 'Name', child: Text('Name')),
                DropdownMenuItem(
                  value: 'Outstanding',
                  child: Text('Outstanding', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                DropdownMenuItem(
                  value: 'Sales',
                  child: Text('Total sales', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                DropdownMenuItem(
                  value: 'Recent',
                  child: Text('Recent', maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => sortBy = value);
              },
            ),
          ),
          IconButton(
            tooltip: sortAscending ? 'Ascending' : 'Descending',
            onPressed: () => setState(() => sortAscending = !sortAscending),
            icon: Icon(
              sortAscending ? Icons.arrow_upward : Icons.arrow_downward,
              color: AppColors.woodBrown,
            ),
          ),
          TextButton.icon(
            onPressed: () {
              setState(() {
                searchQuery = '';
                selectedType = 'All';
                selectedStatus = 'All';
                selectedAddedDateRange = null;
                outstandingOnly = false;
                noBalanceOnly = false;
                sortBy = 'Name';
                sortAscending = true;
              });
            },
            icon: const Icon(Icons.restart_alt, size: 18),
            label: const Text('Reset'),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // CUSTOMER LIST
  // =====================================================

  Widget _buildCustomerList() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final count = Text(
                  '${filteredCustomers.length} of ${customers.length} records',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                );
                if (constraints.maxWidth < 360) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Customer List',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      count,
                    ],
                  );
                }
                return Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Customer List',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    count,
                  ],
                );
              },
            ),
          ),
          const Divider(height: 1),
          if (_isLoadingCustomers)
            const Padding(
              padding: EdgeInsets.all(35),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_customerLoadError != null && customers.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  const Text('Could not load customers from the server.'),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _loadCustomers,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (filteredCustomers.isEmpty)
            const Padding(
              padding: EdgeInsets.all(35),
              child: Text('No customers found'),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                if (constraints.maxWidth < 700) {
                  return _mobileCustomerList();
                }
                return _desktopCustomerTable(minWidth: constraints.maxWidth);
              },
            ),
        ],
      ),
    );
  }

  Widget _desktopCustomerTable({required double minWidth}) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: ConstrainedBox(
        constraints: BoxConstraints(minWidth: minWidth),
        child: DataTable(
          columnSpacing: 20,
          headingRowColor: WidgetStateProperty.all(AppColors.background),
          columns: const [
            DataColumn(label: Text('Customer')),
            DataColumn(label: Text('Type')),
            DataColumn(label: Text('Phone')),
            DataColumn(label: Text('GSTIN')),
            DataColumn(label: Text('Added On')),
            DataColumn(label: Text('Billing Address')),
            DataColumn(label: Text('Delivery Address')),
            DataColumn(label: Text('Total Sales')),
            DataColumn(label: Text('Outstanding')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Actions')),
          ],
          rows: filteredCustomers.map((customer) {
            return DataRow(
              cells: [
                DataCell(
                  SizedBox(
                    width: 230,
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: AppColors.caramel.withOpacity(0.14),
                          child: Text(
                            customer.name.trim().isEmpty
                                ? '?'
                                : customer.name.trim()[0].toUpperCase(),
                            style: const TextStyle(
                              color: AppColors.woodBrown,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                customer.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              Text(
                                customer.customerId,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                DataCell(_typeBadge(customer.type)),
                DataCell(Text(customer.phone.isEmpty ? '-' : customer.phone)),
                DataCell(
                  SizedBox(
                    width: 160,
                    child: Text(
                      customer.gstNumber.trim().isEmpty ? '-' : customer.gstNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(Text(_formatAddedOn(customer.createdAt))),
                DataCell(
                  SizedBox(
                    width: 190,
                    child: Text(
                      _billingAddress(customer),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(
                  SizedBox(
                    width: 190,
                    child: Text(
                      _deliveryAddress(customer),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                DataCell(Text(_currency(customer.totalSales))),
                DataCell(
                  Text(
                    _currency(customer.outstanding),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: customer.outstanding > 0
                          ? AppColors.warning
                          : AppColors.success,
                    ),
                  ),
                ),
                DataCell(_statusBadge(customer.status)),
                DataCell(_actions(customer)),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _mobileCustomerList() {
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: filteredCustomers.length,
      itemBuilder: (context, index) {
        final customer = filteredCustomers[index];

        return Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: AppColors.border),
            ),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 23,
                    backgroundColor: AppColors.caramel.withOpacity(0.15),
                    child: Text(
                      customer.name.isNotEmpty
                          ? customer.name[0].toUpperCase()
                          : '?',
                      style: const TextStyle(
                        color: AppColors.woodBrown,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          customer.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          customer.customerId,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _statusBadge(customer.status),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _typeBadge(customer.type),
                  const SizedBox(width: 8),
                  Expanded(child: Text(customer.phone.isEmpty ? 'Phone not added' : customer.phone)),
                ],
              ),
              const SizedBox(height: 12),
              _mobileAddressRow(
                'GSTIN',
                customer.gstNumber.trim().isEmpty ? '-' : customer.gstNumber,
              ),
              const SizedBox(height: 8),
              _mobileAddressRow('Added On', _formatAddedOn(customer.createdAt)),
              const SizedBox(height: 8),
              _mobileAddressRow('Billing Address', _billingAddress(customer)),
              const SizedBox(height: 8),
              _mobileAddressRow('Delivery Address', _deliveryAddress(customer)),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _mobileInfo(
                      'Total Sales',
                      _currency(customer.totalSales),
                    ),
                  ),
                  Expanded(
                    child: _mobileInfo(
                      'Outstanding',
                      _currency(customer.outstanding),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${customer.city}, ${customer.state}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  _actions(customer),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  String _billingAddress(Customer customer) {
    final parts = [customer.address, customer.city, customer.state]
        .where((part) => part.trim().isNotEmpty)
        .toList();
    return parts.isEmpty ? 'Not provided' : parts.join(', ');
  }

  String _deliveryAddress(Customer customer) {
    final parts = [
      customer.deliveryAddress,
      customer.deliveryCity,
      customer.deliveryState,
    ].where((part) => part.trim().isNotEmpty).toList();
    return parts.isEmpty ? 'Same as billing address' : parts.join(', ');
  }

  Widget _mobileAddressRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12),
            softWrap: true,
          ),
        ),
      ],
    );
  }

  Widget _mobileInfo(String title, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  // =====================================================
  // BADGES
  // =====================================================

  Widget _typeBadge(String type) {
    final color = type == 'Dealer'
        ? AppColors.caramel
        : AppColors.woodBrown;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        type,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _statusBadge(String status) {
    final color = status == 'Active'
        ? AppColors.success
        : AppColors.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _actions(Customer customer) {
    final isPhone = MediaQuery.of(context).size.width < 600;

    if (isPhone) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'View customer',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            onPressed: () => _showCustomerDetails(customer),
            icon: const Icon(Icons.visibility_outlined,
                color: AppColors.woodBrown, size: 18),
          ),
          IconButton(
            tooltip: 'Edit customer',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            onPressed: () => _openCustomerForm(customer: customer),
            icon: const Icon(Icons.edit_outlined,
                color: AppColors.caramel, size: 18),
          ),
          IconButton(
            tooltip: 'Permanently delete customer',
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints.tightFor(width: 34, height: 34),
            padding: EdgeInsets.zero,
            onPressed: () => _confirmPermanentDelete(customer),
            icon: const Icon(Icons.delete_forever_outlined,
                color: Colors.redAccent, size: 19),
          ),
          PopupMenuButton<String>(
            tooltip: 'More customer actions',
            padding: EdgeInsets.zero,
            icon: const Icon(Icons.more_vert, size: 20),
            onSelected: (action) => _handleCustomerAction(action, customer),
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'bill', child: Text('Create Bill')),
              const PopupMenuItem(value: 'quotation', child: Text('Create Quotation')),
              const PopupMenuItem(value: 'payment', child: Text('Receive Payment')),
              const PopupMenuItem(value: 'ledger', child: Text('View Ledger')),
              const PopupMenuItem(value: 'statement', child: Text('Download Statement')),
              PopupMenuItem(
                value: 'status',
                child: Text(customer.status == 'Active'
                    ? 'Deactivate Customer'
                    : 'Reactivate Customer'),
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'View customer',
          visualDensity: VisualDensity.compact,
          onPressed: () => _showCustomerDetails(customer),
          icon: const Icon(
            Icons.visibility_outlined,
            color: AppColors.woodBrown,
            size: 19,
          ),
        ),
        IconButton(
          tooltip: 'Edit customer',
          visualDensity: VisualDensity.compact,
          onPressed: () => _openCustomerForm(customer: customer),
          icon: const Icon(
            Icons.edit_outlined,
            color: AppColors.caramel,
            size: 19,
          ),
        ),
        IconButton(
          tooltip: 'Send payment reminder',
          visualDensity: VisualDensity.compact,
          onPressed: () => _showPaymentReminder(customer),
          icon: const Icon(
            Icons.notifications_active_outlined,
            color: Colors.deepOrange,
            size: 19,
          ),
        ),
        IconButton(
          tooltip: customer.status == 'Active'
              ? 'Deactivate customer'
              : 'Reactivate customer',
          visualDensity: VisualDensity.compact,
          onPressed: () => _confirmCustomerStatusChange(customer),
          icon: Icon(
            customer.status == 'Active'
                ? Icons.person_off_outlined
                : Icons.check_circle_outline,
            color: customer.status == 'Active'
                ? Colors.orangeAccent
                : AppColors.success,
            size: 19,
          ),
        ),
        IconButton(
          tooltip: 'Permanently delete customer',
          visualDensity: VisualDensity.compact,
          onPressed: () => _confirmPermanentDelete(customer),
          icon: const Icon(
            Icons.delete_forever_outlined,
            color: Colors.redAccent,
            size: 20,
          ),
        ),
        PopupMenuButton<String>(
          tooltip: 'More customer actions',
          icon: const Icon(Icons.more_vert, size: 20),
          onSelected: (action) => _handleCustomerAction(action, customer),
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'bill',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.receipt_long_outlined),
                title: Text('Create Bill'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'quotation',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.request_quote_outlined),
                title: Text('Create Quotation'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'payment',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.payments_outlined),
                title: Text('Receive Payment'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'ledger',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.menu_book_outlined),
                title: Text('View Ledger'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'statement',
              child: ListTile(
                dense: true,
                leading: Icon(Icons.download_outlined),
                title: Text('Download Statement'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuDivider(),
            PopupMenuItem(
              value: 'status',
              child: ListTile(
                dense: true,
                leading: Icon(
                  customer.status == 'Active'
                      ? Icons.person_off_outlined
                      : Icons.person_add_alt_1_outlined,
                ),
                title: Text(
                  customer.status == 'Active'
                      ? 'Deactivate Customer'
                      : 'Reactivate Customer',
                ),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ],
    );
  }

  void _handleCustomerAction(String action, Customer customer) {
    switch (action) {
      case 'bill':
        _startCustomerDocumentFlow(customer, createInvoice: true);
        break;
      case 'quotation':
        _startCustomerDocumentFlow(customer, createInvoice: false);
        break;
      case 'payment':
        _showCustomerEntryDialog(
          customer,
          title: 'Receive Payment',
          amountLabel: 'Payment Amount',
          actionType: 'payment',
        );
        break;
      case 'ledger':
        _showCustomerLedger(customer);
        break;
      case 'statement':
        _downloadCustomerStatement(customer);
        break;
      case 'status':
        _confirmCustomerStatusChange(customer);
        break;
    }
  }


  Future<void> _startCustomerDocumentFlow(
    Customer customer, {
    required bool createInvoice,
  }) async {
    try {
      final orders = await SalesOrdersService.fetchAll();
      var highestOrderNumber = 1000;
      for (final order in orders) {
        final number = int.tryParse(order.orderId.replaceAll('SO-', ''));
        if (number != null && number > highestOrderNumber) highestOrderNumber = number;
      }
      final orderNumber = 'SO-${highestOrderNumber + 1}';

      if (!mounted) return;
      final newOrder = await Navigator.push<SalesOrder>(
        context,
        MaterialPageRoute(
          builder: (_) => OrderForm(
            currentUser: widget.currentUser,
            orderNumber: orderNumber,
            onExport: (_, {required asPdf}) async {},
            onPrint: (_) async {},
          ),
        ),
      );
      if (newOrder == null || !mounted) return;

      // Persist the Sales Order in PostgreSQL, not browser SharedPreferences.
      final savedOrder = await SalesOrdersService.save(newOrder);
      orders.insert(0, savedOrder);

      if (createInvoice) {
        final existingInvoices = await InvoicesService.fetchAll(orders);
        var highestInvoiceNumber = 1000;
        for (final row in existingInvoices) {
          final number = int.tryParse(row.invoiceNo.replaceAll('INV-', ''));
          if (number != null && number > highestInvoiceNumber) highestInvoiceNumber = number;
        }
        if (!mounted) return;
        final invoice = await Navigator.push<InvoiceRecord>(
          context,
          MaterialPageRoute(
            builder: (_) => InvoiceFormPage(
              currentUser: widget.currentUser,
              lockedAccount: null,
              onExport: (_, {required asPdf, required showPrices}) async {},
              onPrint: (_, {required showPrices}) async {},
              salesOrders: orders,
              existing: null,
              invoiceNumber: 'INV-${highestInvoiceNumber + 1}',
            ),
          ),
        );
        if (invoice == null || !mounted) return;
        await InvoicesService.save(invoice, orders);
        if (mounted) _showMessage('Sales Order ${savedOrder.orderId} and Invoice saved to the backend.');
      } else {
        final existingQuotations = await QuotationsService.fetchAll(orders);
        var highestQuotationNumber = 1000;
        for (final row in existingQuotations) {
          final number = int.tryParse(row.quotationId.replaceAll('QT-', ''));
          if (number != null && number > highestQuotationNumber) highestQuotationNumber = number;
        }
        if (!mounted) return;
        final quotation = await Navigator.push<Quotation>(
          context,
          MaterialPageRoute(
            builder: (_) => QuotationFormPage(
              currentUser: widget.currentUser,
              salesOrders: orders,
              existing: null,
              quotationNumber: 'QT-${highestQuotationNumber + 1}',
              lockedAccount: null,
              onExport: (_, {required asPdf}) async {},
              onPrint: (_) async {},
              initialSalesOrderId: savedOrder.orderId,
            ),
          ),
        );
        if (quotation == null || !mounted) return;
        await QuotationsService.save(quotation, orders);
        if (mounted) _showMessage('Sales Order ${savedOrder.orderId} and Quotation saved to the backend.');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not save customer document to backend: $error');
    }
  }


  Future<void> _showCustomerEntryDialog(
    Customer customer, {
    required String title,
    required String amountLabel,
    required String actionType,
  }) async {
    if (actionType != 'payment') {
      _showMessage(
        actionType == 'bill'
            ? 'Create Bill must be completed and saved from the Invoices module.'
            : 'Create Quotation must be completed and saved from the Quotations module.',
      );
      return;
    }

    final partyId = int.tryParse(customer.databaseId);
    final accountId = ApiClient.instance.businessAccountId;
    if (partyId == null || partyId <= 0) {
      _showMessage('Customer ID is missing. Reload the customer list.');
      return;
    }
    if (accountId == null || accountId <= 0) {
      _showMessage('Select a business account before receiving a payment.');
      return;
    }

    final amountController = TextEditingController();
    final noteController = TextEditingController();
    final referenceController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var paymentMethod = 'cash';
    var saving = false;
    List<Map<String, dynamic>> invoices = [];
    String? invoiceLoadError;
    int? selectedInvoiceId;

    try {
      invoices = await PaymentsApiService.instance.getInvoices(
        businessAccountId: accountId,
        partyId: partyId,
      );
      invoices = invoices.where((row) {
        final balance = double.tryParse('${row['balance'] ?? 0}') ?? 0;
        return balance > 0;
      }).toList();
      if (invoices.isNotEmpty) {
        selectedInvoiceId = int.tryParse('${invoices.first['invoiceId']}');
      }
    } catch (error) {
      invoiceLoadError = error.toString();
    }

    if (!mounted) {
      amountController.dispose();
      noteController.dispose();
      referenceController.dispose();
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(customer.name,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 12),
                    if (invoiceLoadError != null)
                      Text('Could not load invoices: $invoiceLoadError',
                          style: const TextStyle(color: Colors.red)),
                    if (invoices.isEmpty)
                      const Text(
                        'No unpaid invoices are available for this customer in the selected business account. Create an invoice first.',
                        style: TextStyle(color: AppColors.textSecondary),
                      )
                    else
                      DropdownButtonFormField<int>(
                        value: selectedInvoiceId,
                        isExpanded: true,
                        decoration: _formDecoration('Select invoice'),
                        items: invoices.map((invoice) {
                          final id = int.tryParse('${invoice['invoiceId']}');
                          final balance = double.tryParse('${invoice['balance'] ?? 0}') ?? 0;
                          return DropdownMenuItem<int>(
                            value: id,
                            child: Text(
                              '${invoice['invoiceNo'] ?? 'Invoice'}  •  Balance ${_currency(balance)}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          );
                        }).where((item) => item.value != null).toList(),
                        onChanged: saving
                            ? null
                            : (value) => setDialogState(() => selectedInvoiceId = value),
                      ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: _formDecoration(amountLabel, hint: '0.00'),
                      validator: (value) {
                        final amount = double.tryParse((value ?? '').trim());
                        if (amount == null || !amount.isFinite || amount <= 0) {
                          return 'Enter a valid amount greater than zero';
                        }
                        final matchingInvoices = invoices.where((row) =>
                          int.tryParse('${row['invoiceId']}') == selectedInvoiceId).toList();
                        final invoice = matchingInvoices.isEmpty ? null : matchingInvoices.first;
                        final balance = invoice == null ? 0.0 :
                          (double.tryParse('${invoice['balance'] ?? 0}') ?? 0.0);
                        if (amount > balance + 0.001) {
                          return 'Payment cannot exceed invoice balance ${_currency(balance)}';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: paymentMethod,
                      decoration: _formDecoration('Payment method'),
                      items: const [
                        DropdownMenuItem(value: 'cash', child: Text('Cash')),
                        DropdownMenuItem(value: 'upi', child: Text('UPI')),
                        DropdownMenuItem(value: 'card', child: Text('Card')),
                        DropdownMenuItem(value: 'bank_transfer', child: Text('Bank transfer')),
                        DropdownMenuItem(value: 'cheque', child: Text('Cheque')),
                      ],
                      onChanged: saving ? null : (value) {
                        if (value != null) setDialogState(() => paymentMethod = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: referenceController,
                      decoration: _formDecoration('Reference number (optional)'),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: noteController,
                      maxLines: 2,
                      decoration: _formDecoration('Notes (optional)'),
                    ),
                    const SizedBox(height: 10),
                    Text('Current outstanding: ${_currency(customer.outstanding)}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    const Text(
                      'Payment is saved to PostgreSQL and allocated to the selected invoice.',
                      style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: saving ? null : () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: saving || invoices.isEmpty || selectedInvoiceId == null
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() => saving = true);
                      try {
                        final amount = double.parse(amountController.text.trim());
                        final result = await PaymentsApiService.instance.createPayment(
                          businessAccountId: accountId,
                          partyId: partyId,
                          invoiceId: selectedInvoiceId!,
                          paymentDate: DateTime.now(),
                          amount: amount,
                          method: paymentMethod,
                          referenceNo: referenceController.text.trim(),
                          notes: noteController.text.trim(),
                        );
                        if (!dialogContext.mounted) return;
                        Navigator.pop(dialogContext);
                        await _loadCustomers();
                        if (!mounted) return;
                        final receiptNo = (result['receipt_no'] ?? result['receiptNo'] ?? 'Saved').toString();
                        _showMessage('Payment saved successfully. Receipt: $receiptNo');
                        final refreshedRows = customers.where((c) => c.databaseId == customer.databaseId).toList();
                        final refreshed = refreshedRows.isEmpty ? null : refreshedRows.first;
                        _showReceiptTemplate(
                          refreshed ?? customer,
                          amount: amount,
                          receiptNumber: receiptNo,
                          note: noteController.text.trim(),
                        );
                      } catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(() => saving = false);
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(content: Text('Could not save payment: $error')),
                          );
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.woodBrown,
                foregroundColor: Colors.white,
              ),
              child: saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Save Payment'),
            ),
          ],
        ),
      ),
    );

    amountController.dispose();
    noteController.dispose();
    referenceController.dispose();
  }


  void _showQuotationTemplate(Customer customer) {
    final amountController = TextEditingController();
    final descriptionController =
        TextEditingController(text: 'Furniture / product supply');
    final validityController = TextEditingController(text: '15 days');
    final termsController = TextEditingController(
      text: 'Prices are subject to confirmation. Delivery and payment terms '
          'will be finalized with the customer.',
    );
    final formKey = GlobalKey<FormState>();

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create Quotation'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _quotationCustomerHeader(customer),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: descriptionController,
                    decoration: _formDecoration(
                      'Item / Description',
                      hint: 'Enter product or service',
                    ),
                    validator: (value) =>
                        (value ?? '').trim().isEmpty
                            ? 'Enter an item description'
                            : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: amountController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: _formDecoration(
                      'Quotation Amount (\u{20B9})',
                      hint: '0.00',
                    ),
                    validator: (value) {
                      final amount = double.tryParse((value ?? '').trim());
                      if (amount == null || amount <= 0) {
                        return 'Enter a valid quotation amount';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: validityController,
                    decoration: _formDecoration('Quotation Validity'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: termsController,
                    maxLines: 3,
                    decoration: _formDecoration('Terms & Conditions'),
                  ),
                  const SizedBox(height: 8),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Frontend template only. Quotation is not saved to backend.',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              if (!(formKey.currentState?.validate() ?? false)) return;
              final amount = double.parse(amountController.text.trim());
              final quoteNumber =
                  'QTN-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}';
              Navigator.pop(dialogContext);
              Future<void>.delayed(const Duration(milliseconds: 350), () {
                if (!mounted) return;
                _showQuotationPreview(
                  customer,
                quoteNumber: quoteNumber,
                description: descriptionController.text.trim(),
                amount: amount,
                validity: validityController.text.trim(),
                  terms: termsController.text.trim(),
                );
              });
            },
            icon: const Icon(Icons.preview_outlined),
            label: const Text('Preview Quotation'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.woodBrown,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _quotationCustomerHeader(Customer customer) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.caramel.withOpacity(0.10),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(customer.name,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            '${customer.address}, ${customer.city}, ${customer.state}',
            style: const TextStyle(
                color: AppColors.textSecondary, fontSize: 12),
          ),
          Text(
            'Phone: ${customer.phone}  \u2022  ID: ${customer.customerId}',
            style: const TextStyle(
                color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }

  void _showQuotationPreview(
    Customer customer, {
    required String quoteNumber,
    required String description,
    required double amount,
    required String validity,
    required String terms,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Quotation Preview'),
        content: SizedBox(
          width: 650,
          child: SingleChildScrollView(
            child: _documentPreview(
              heading: 'QUOTATION',
              documentNumber: quoteNumber,
              customer: customer,
              amount: amount,
              description: description,
              dateLabel: 'Quotation Date',
              validity: validity,
              terms: terms,
              footer: 'Thank you for considering Valarmathi Industries.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () => _printQuotation(
              customer,
              quoteNumber: quoteNumber,
              description: description,
              amount: amount,
              validity: validity,
              terms: terms,
            ),
            icon: const Icon(Icons.print_outlined),
            label: const Text('Print / Save PDF'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.woodBrown,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _showReceiptTemplate(
    Customer customer, {
    required double amount,
    required String receiptNumber,
    required String note,
  }) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Payment Receipt'),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: _documentPreview(
              heading: 'PAYMENT RECEIPT',
              documentNumber: receiptNumber,
              customer: customer,
              amount: amount,
              description: 'Payment received',
              dateLabel: 'Receipt Date',
              validity: '',
              terms: note.isEmpty ? 'Received with thanks.' : note,
              footer: 'Thank you for your payment.',
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () => _printReceipt(
              customer,
              amount: amount,
              receiptNumber: receiptNumber,
              note: note,
            ),
            icon: const Icon(Icons.print_outlined),
            label: const Text('Print / Save PDF'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.woodBrown,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _documentPreview({
    required String heading,
    required String documentNumber,
    required Customer customer,
    required double amount,
    required String description,
    required String dateLabel,
    required String validity,
    required String terms,
    required String footer,
  }) {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    return Container(
      padding: EdgeInsets.all(MediaQuery.of(context).size.width < 600 ? 14 : 20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: DefaultTextStyle(
        style: const TextStyle(color: Colors.black87, fontSize: 13),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'VALARMATHI INDUSTRIES',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.woodBrown,
              ),
            ),
            const Text('Quotes crafting quality, building comfort'),
            const Divider(height: 24),
            Center(
              child: Text(
                heading,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.2,
                ),
              ),
            ),
            const SizedBox(height: 16),
            _documentInfoRow('Document No.', documentNumber),
            _documentInfoRow(dateLabel, today),
            if (validity.isNotEmpty)
              _documentInfoRow('Valid For', validity),
            const Divider(height: 22),
            const Text('BILL TO',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(customer.name,
                style: const TextStyle(fontWeight: FontWeight.bold)),
            Text(customer.address),
            Text('${customer.city}, ${customer.state}'),
            Text('Phone: ${customer.phone}'),
            if (customer.gstNumber.isNotEmpty)
              Text('GSTIN: ${customer.gstNumber}'),
            const SizedBox(height: 18),
            Table(
              border: TableBorder.all(color: Colors.black12),
              columnWidths: const {
                0: FlexColumnWidth(4),
                1: FlexColumnWidth(1.5),
              },
              children: [
                const TableRow(
                  decoration: BoxDecoration(color: Color(0xFFF3F0EC)),
                  children: [
                    Padding(
                      padding: EdgeInsets.all(9),
                      child: Text('Description',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                    Padding(
                      padding: EdgeInsets.all(9),
                      child: Text(
                        'Amount',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                TableRow(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(9),
                      child: Text(description),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(9),
                      child: Text(_currency(amount), textAlign: TextAlign.right),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: Text(
                'TOTAL: ${_currency(amount)}',
                style: const TextStyle(
                    fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Notes / Terms',
                style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 5),
            Text(terms.isEmpty ? 'â€”' : terms),
            const SizedBox(height: 24),
            Text(footer),
            const SizedBox(height: 22),
            const Align(
              alignment: Alignment.centerRight,
              child: Text('Authorized Signature: __________________'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _documentInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 115,
            child: Text(label,
                style: const TextStyle(color: Colors.black54)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  String _escapeHtml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#39;');
  }

  void _printQuotation(
    Customer customer, {
    required String quoteNumber,
    required String description,
    required double amount,
    required String validity,
    required String terms,
  }) {
    _openPrintableDocument(
      title: 'Quotation',
      documentNumber: quoteNumber,
      customer: customer,
      amount: amount,
      description: description,
      validity: validity,
      terms: terms,
      heading: 'QUOTATION',
    );
  }

  void _printReceipt(
    Customer customer, {
    required double amount,
    required String receiptNumber,
    required String note,
  }) {
    _openPrintableDocument(
      title: 'Payment Receipt',
      documentNumber: receiptNumber,
      customer: customer,
      amount: amount,
      description: 'Payment received',
      validity: '',
      terms: note.isEmpty ? 'Received with thanks.' : note,
      heading: 'PAYMENT RECEIPT',
    );
  }

  void _openPrintableDocument({
    required String title,
    required String documentNumber,
    required Customer customer,
    required double amount,
    required String description,
    required String validity,
    required String terms,
    required String heading,
  }) {
    final today = DateTime.now().toIso8601String().substring(0, 10);
    final htmlContent = '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8">
<title>${_escapeHtml(title)} - ${_escapeHtml(documentNumber)}</title>
<style>
body{font-family:Arial,sans-serif;color:#222;margin:36px}
.header{color:#79512f;font-size:25px;font-weight:bold}
.tagline{color:#666;margin-top:5px}
h2{text-align:center;margin:30px 0 20px}
.row{display:flex;justify-content:space-between;margin:8px 0}
.box{border:1px solid #ddd;padding:14px;margin:18px 0}
table{width:100%;border-collapse:collapse;margin-top:18px}
th,td{border:1px solid #ddd;padding:12px;text-align:left}
th{background:#f3f0ec}
.amount{text-align:right;font-weight:bold;font-size:18px;margin-top:16px}
.terms{margin-top:24px;white-space:pre-wrap}
.signature{text-align:right;margin-top:55px}
@media print{body{margin:15mm}.no-print{display:none}}
</style>
</head>
<body>
<div class="header">VALARMATHI INDUSTRIES</div>
<div class="tagline">Quotes crafting quality, building comfort</div>
<hr>
<h2>${_escapeHtml(heading)}</h2>
<div class="row"><span>Document No.</span><strong>${_escapeHtml(documentNumber)}</strong></div>
<div class="row"><span>Date</span><strong>$today</strong></div>
${validity.isEmpty ? '' : '<div class="row"><span>Valid For</span><strong>${_escapeHtml(validity)}</strong></div>'}
<div class="box">
<strong>Customer / Dealer</strong><br>
${_escapeHtml(customer.name)}<br>
${_escapeHtml(customer.address)}, ${_escapeHtml(customer.city)}, ${_escapeHtml(customer.state)}<br>
Phone: ${_escapeHtml(customer.phone)}<br>
${customer.gstNumber.isEmpty ? '' : 'GSTIN: ${_escapeHtml(customer.gstNumber)}'}
</div>
<table>
<thead><tr><th>Description</th><th style="text-align:right">Amount (INR)</th></tr></thead>
<tbody><tr><td>${_escapeHtml(description)}</td><td style="text-align:right">${_currency(amount)}</td></tr></tbody>
</table>
<div class="amount">TOTAL: ${_currency(amount)}</div>
<div class="terms"><strong>Notes / Terms</strong><br>${_escapeHtml(terms)}</div>
<p style="margin-top:35px">Thank you for choosing Valarmathi Industries.</p>
<div class="signature">Authorized Signature: __________________</div>
<div class="no-print" style="margin-top:30px">
<button onclick="window.print()">Print / Save PDF</button>
</div>
<script>window.onload=function(){window.print();}</script>
</body>
</html>
''';

    // Open the printable HTML through a Blob URL. This avoids accessing
    // WindowBase.document, which is not exposed by dart:html's window.open().
    final blob = html.Blob([htmlContent], 'text/html');
    final documentUrl = html.Url.createObjectUrlFromBlob(blob);
    final printWindow = html.window.open(documentUrl, '_blank');
    if (printWindow == null) {
      html.Url.revokeObjectUrl(documentUrl);
      _showMessage('Please allow pop-ups to print or save the document.');
      return;
    }
  }

  Future<void> _showCustomerLedger(Customer customer) async {
    final partyId = int.tryParse(customer.databaseId);
    final accountId = ApiClient.instance.businessAccountId;
    if (partyId == null || accountId == null) {
      _showMessage('Select a business account and reload the customer before opening the ledger.');
      return;
    }

    try {
      final allPayments = await PaymentsApiService.instance.getPayments(
        businessAccountId: accountId,
      );
      final entries = allPayments.where((row) =>
        int.tryParse('${row['partyId']}') == partyId &&
        '${row['status']}'.toLowerCase() == 'success').toList();
      final paidTotal = entries.fold<double>(0, (sum, row) =>
        sum + (double.tryParse('${row['amount'] ?? 0}') ?? 0));
      if (!mounted) return;

      showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Customer Ledger'),
          content: SizedBox(
            width: 620,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${customer.name} • ${customer.customerId}',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 12),
                  _ledgerSummaryRow('Total Sales', customer.totalSales),
                  _ledgerSummaryRow('Payments received', paidTotal),
                  const Divider(),
                  _ledgerSummaryRow('Current Outstanding', customer.outstanding, emphasize: true),
                  _ledgerSummaryRow('Credit Limit', customer.creditLimit),
                  _ledgerSummaryRow(
                    'Available Credit',
                    (customer.creditLimit - customer.outstanding).clamp(0.0, double.infinity).toDouble(),
                  ),
                  const SizedBox(height: 16),
                  const Text('Payment history', style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (entries.isEmpty)
                    const Text('No successful payments recorded for this customer.',
                        style: TextStyle(color: AppColors.textSecondary))
                  else
                    ...entries.map((row) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.receipt_long_outlined, color: AppColors.woodBrown),
                      title: Text('${row['receiptNo'] ?? 'Receipt'} • ${_currency(double.tryParse('${row['amount'] ?? 0}') ?? 0)}'),
                      subtitle: Text([
                        '${row['paymentDate'] ?? ''}',
                        '${row['method'] ?? ''}',
                        if ((row['invoiceNo'] ?? '').toString().isNotEmpty) 'Invoice ${row['invoiceNo']}',
                      ].where((v) => v.trim().isNotEmpty).join(' • ')),
                    )),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Close')),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(dialogContext);
                _downloadCustomerStatement(customer);
              },
              icon: const Icon(Icons.download_outlined),
              label: const Text('Download Statement'),
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.woodBrown, foregroundColor: Colors.white),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) _showMessage('Could not load customer ledger: $error');
    }
  }


  Widget _ledgerSummaryRow(
    String label,
    double amount, {
    bool emphasize = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: emphasize ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            _currency(amount),
            style: TextStyle(
              fontWeight: emphasize ? FontWeight.bold : FontWeight.w600,
              color: emphasize ? AppColors.warning : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  void _downloadCustomerStatement(Customer customer) {
    final workbook = xl.Excel.createExcel();
    final sheet = workbook['Customer Statement'];
    workbook.setDefaultSheet('Customer Statement');

    sheet.appendRow([
      xl.TextCellValue('Customer Statement'),
      xl.TextCellValue(''),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Customer ID'),
      xl.TextCellValue(customer.customerId),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Customer Name'),
      xl.TextCellValue(customer.name),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Customer Type'),
      xl.TextCellValue(customer.type),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Phone'),
      xl.TextCellValue(customer.phone),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Email'),
      xl.TextCellValue(customer.email),
    ]);
    sheet.appendRow([
      xl.TextCellValue('GSTIN'),
      xl.TextCellValue(customer.gstNumber),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Address'),
      xl.TextCellValue('${customer.address}, ${customer.city}, ${customer.state}'),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Statement Generated'),
      xl.TextCellValue(DateTime.now().toIso8601String().substring(0, 10)),
    ]);
    sheet.appendRow([xl.TextCellValue('')]);
    sheet.appendRow([
      xl.TextCellValue('Account Summary'),
      xl.TextCellValue('Amount (INR)'),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Total Sales (summary)'),
      xl.DoubleCellValue(customer.totalSales),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Current Outstanding'),
      xl.DoubleCellValue(customer.outstanding),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Credit Limit'),
      xl.DoubleCellValue(customer.creditLimit),
    ]);
    sheet.appendRow([
      xl.TextCellValue('Available Credit'),
      xl.DoubleCellValue(
        (customer.creditLimit - customer.outstanding)
            .clamp(0.0, double.infinity)
            .toDouble(),
      ),
    ]);
    sheet.appendRow([xl.TextCellValue('')]);
    sheet.appendRow([
      xl.TextCellValue('Note'),
      xl.TextCellValue(
        'Summary based on frontend sample data; not an actual transaction ledger.',
      ),
    ]);

    // Apply the same company theme used by all other Excel exports.
    final blue = xl.ExcelColor.fromHexString('#0757A6');
    final deepBlue = xl.ExcelColor.fromHexString('#123B68');
    final green = xl.ExcelColor.fromHexString('#75C82A');
    final white = xl.ExcelColor.fromHexString('#FFFFFF');
    final paleBlue = xl.ExcelColor.fromHexString('#EAF3FC');
    final paleGreen = xl.ExcelColor.fromHexString('#EEF9E7');
    final line = xl.ExcelColor.fromHexString('#DCE7F2');
    final thinBorder = xl.Border(
      borderStyle: xl.BorderStyle.Thin,
      borderColorHex: line,
    );
    final titleStyle = xl.CellStyle(
      bold: true,
      fontSize: 16,
      fontColorHex: white,
      backgroundColorHex: blue,
      verticalAlign: xl.VerticalAlign.Center,
    );
    final sectionStyle = xl.CellStyle(
      bold: true,
      fontColorHex: white,
      backgroundColorHex: deepBlue,
      verticalAlign: xl.VerticalAlign.Center,
      bottomBorder: xl.Border(
        borderStyle: xl.BorderStyle.Medium,
        borderColorHex: green,
      ),
    );
    final labelStyle = xl.CellStyle(
      bold: true,
      fontColorHex: deepBlue,
      backgroundColorHex: paleGreen,
      leftBorder: thinBorder,
      rightBorder: thinBorder,
      topBorder: thinBorder,
      bottomBorder: thinBorder,
    );
    final valueStyle = xl.CellStyle(
      backgroundColorHex: paleBlue,
      leftBorder: thinBorder,
      rightBorder: thinBorder,
      topBorder: thinBorder,
      bottomBorder: thinBorder,
    );
    sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 0)).cellStyle = titleStyle;
    sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 0)).cellStyle = titleStyle;
    for (var row = 1; row <= 8; row++) {
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).cellStyle = labelStyle;
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).cellStyle = valueStyle;
    }
    for (var col = 0; col < 2; col++) {
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: 10)).cellStyle = sectionStyle;
    }
    for (var row = 11; row <= 14; row++) {
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: row)).cellStyle = labelStyle;
      sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: row)).cellStyle = valueStyle;
    }
    sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: 16)).cellStyle = labelStyle;
    sheet.cell(xl.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: 16)).cellStyle = valueStyle;
    sheet.setRowHeight(0, 30);
    sheet.setRowHeight(10, 24);
    sheet.setColumnWidth(0, 28);
    sheet.setColumnWidth(1, 58);

    final encoded = workbook.encode();
    if (encoded == null) {
      _showMessage('Could not create the customer statement.');
      return;
    }

    final blob = html.Blob(
      [Uint8List.fromList(encoded)],
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    final downloadUrl = html.Url.createObjectUrlFromBlob(blob);
    final anchor = html.AnchorElement(href: downloadUrl)
      ..download =
          'statement_${customer.customerId}_${DateTime.now().toIso8601String().substring(0, 10)}.xlsx'
      ..style.display = 'none';
    html.document.body?.children.add(anchor);
    anchor.click();
    anchor.remove();
    html.Url.revokeObjectUrl(downloadUrl);

    _showMessage('Customer statement downloaded.');
  }

  void _confirmCustomerStatusChange(Customer customer) {
    final isActive = customer.status == 'Active';
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(isActive ? 'Deactivate Customer?' : 'Reactivate Customer?'),
        content: Text(
          isActive
              ? 'Deactivate ${customer.name}? The record and account history will be preserved.'
              : 'Reactivate ${customer.name}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              try {
                await CustomerApiService.instance.setActive(
                  customer.databaseId,
                  !isActive,
                );
                await _loadCustomers();
                if (mounted) {
                  _showMessage(isActive
                      ? 'Customer deactivated successfully'
                      : 'Customer reactivated successfully');
                }
              } catch (error) {
                if (mounted) _showMessage('Could not update status: $error');
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: isActive ? Colors.redAccent : AppColors.success,
              foregroundColor: Colors.white,
            ),
            child: Text(isActive ? 'Deactivate' : 'Reactivate'),
          ),
        ],
      ),
    );
  }


  Future<void> _confirmPermanentDelete(Customer customer) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Permanently delete customer?'),
        content: Text(
          'Delete ${customer.name} permanently? This cannot be undone. '
          'Customers linked to invoices, orders, quotations or payments cannot be deleted; deactivate those records instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Delete permanently'),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      await CustomerApiService.instance.delete(customer.databaseId);
      await _loadCustomers();
      if (mounted) {
        _showMessage('${customer.name} deleted permanently.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Could not delete ${customer.name}: $error');
      }
    }
  }

  void _showPaymentReminder(Customer customer) {
    final message =
        'Dear ${customer.name}, this is a payment reminder from Valarmathi Industries. '
        'Your outstanding balance is ${_currency(customer.outstanding)}. '
        'Please arrange payment at your earliest convenience. Thank you.';

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Payment Reminder'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(customer.name,
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('Outstanding: ${_currency(customer.outstanding)}',
                style: TextStyle(
                  color: customer.outstanding > 0
                      ? AppColors.warning
                      : AppColors.success,
                  fontWeight: FontWeight.bold,
                )),
            const SizedBox(height: 14),
            SelectableText(message),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: message));
              Navigator.pop(dialogContext);
              _showMessage('Payment reminder copied to clipboard');
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy Reminder'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.woodBrown,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }


  // =====================================================
  // ADD / EDIT CUSTOMER
  // =====================================================

  Future<void> _openCustomerForm({Customer? customer}) async {
    final result = await Navigator.of(context).push<Customer>(
      MaterialPageRoute<Customer>(
        fullscreenDialog: false,
        builder: (_) => CustomerFormScreen(customer: customer),
      ),
    );

    if (result == null || !mounted) return;

    final payload = <String, dynamic>{
      'type': result.type.toLowerCase(),
      'name': result.name,
      'phone': result.phone,
      'email': result.email,
      'gstin': result.gstNumber,
      'address': result.address,
      'city': result.city,
      'state': result.state,
      'deliveryAddress': result.deliveryAddress,
      'deliveryCity': result.deliveryCity,
      'deliveryState': result.deliveryState,
      'creditLimit': result.creditLimit,
      'createdAt': result.createdAt?.toIso8601String().substring(0, 10),
      'isActive': result.status == 'Active',
    };

    // Opening balance is an input only when creating a party. During edit,
    // the displayed outstanding amount is calculated from invoices/payments;
    // sending it back as openingBalance would overwrite the ledger balance.
    if (customer == null) {
      payload['openingBalance'] = result.outstanding;
    }

    try {
      if (customer == null) {
        await CustomerApiService.instance.create(payload);
      } else {
        await CustomerApiService.instance.update(customer.databaseId, payload);
      }
      await _loadCustomers();
      if (mounted) {
        _showMessage(customer == null
            ? 'Customer added successfully'
            : 'Customer updated successfully');
      }
    } catch (error) {
      if (mounted) _showMessage('Could not save customer: $error');
    }
  }


  // =====================================================
  // CUSTOMER DETAILS
  // =====================================================

  void _showCustomerDetails(Customer customer) {
    showDialog(
      context: context,
      builder: (dialogContext) {
        final screenSize = MediaQuery.of(dialogContext).size;
        final isCompact = screenSize.width < 600;
        return Dialog(
          insetPadding: EdgeInsets.symmetric(
            horizontal: isCompact ? 12 : 32,
            vertical: 20,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 650,
              maxHeight: screenSize.height * 0.90,
            ),
            child: SizedBox(
              width: isCompact ? screenSize.width - 24 : 650,
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isCompact ? 16 : 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor:
                            AppColors.caramel.withOpacity(0.15),
                        child: Text(
                          customer.name[0].toUpperCase(),
                          style: const TextStyle(
                            fontSize: 22,
                            color: AppColors.woodBrown,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              customer.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: MediaQuery.of(dialogContext).size.width < 600 ? 19 : 22,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(customer.customerId),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  Wrap(
                    spacing: 8,
                    children: [
                      _typeBadge(customer.type),
                      _statusBadge(customer.status),
                    ],
                  ),

                  const SizedBox(height: 24),

                  _detailRow('Added On', _formatAddedOn(customer.createdAt)),
                  _detailRow('Mobile', customer.phone),
                  _detailRow('Email', customer.email),
                  _detailRow('GSTIN', customer.gstNumber.isEmpty
                      ? 'Not provided'
                      : customer.gstNumber),
                  _detailRow(
                    'Billing Address',
                    [customer.address, customer.city, customer.state]
                        .where((part) => part.trim().isNotEmpty)
                        .join(', '),
                  ),
                  _detailRow(
                    'Delivery Address',
                    [
                      customer.deliveryAddress.isEmpty
                          ? customer.address
                          : customer.deliveryAddress,
                      customer.deliveryCity.isEmpty
                          ? customer.city
                          : customer.deliveryCity,
                      customer.deliveryState.isEmpty
                          ? customer.state
                          : customer.deliveryState,
                    ].where((part) => part.trim().isNotEmpty).join(', '),
                  ),

                  const SizedBox(height: 20),

                  Row(
                    children: [
                      Expanded(
                        child: _detailCard(
                          'Total Sales',
                          _currency(customer.totalSales),
                          AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _detailCard(
                          'Outstanding',
                          _currency(customer.outstanding),
                          AppColors.warning,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  _detailCard(
                    'Credit Limit',
                    _currency(customer.creditLimit),
                    AppColors.woodBrown,
                  ),

                  const SizedBox(height: 12),
                  _detailCard(
                    'Available Credit',
                    _currency(
                      (customer.creditLimit - customer.outstanding)
                          .clamp(0.0, double.infinity)
                          .toDouble(),
                    ),
                    AppColors.success,
                  ),

                  const SizedBox(height: 14),
                  _creditUsagePanel(customer),

                  const SizedBox(height: 24),

                  const Text(
                    'Account History',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),

                  _historyRow(
                    Icons.request_quote_outlined,
                    'Quotations',
                    'Open quotation action from customer menu',
                  ),
                  _historyRow(
                    Icons.receipt_long_outlined,
                    'Invoices',
                    'Create bill from customer menu',
                  ),
                  _historyRow(
                    Icons.payments_outlined,
                    'Payments',
                    'Receive payment from customer menu',
                  ),
                  _historyRow(
                    Icons.shopping_cart_outlined,
                    'Sales Orders',
                    'View order history',
                  ),

                  const SizedBox(height: 20),

                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          Future<void>.microtask(() {
                            if (mounted) {
                              _showCustomerEntryDialog(
                                customer,
                                title: 'Create Bill',
                                amountLabel: 'Bill Amount',
                                actionType: 'bill',
                              );
                            }
                          });
                        },
                        icon: const Icon(Icons.receipt_long_outlined),
                        label: const Text('Create Bill'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.woodBrown,
                          foregroundColor: Colors.white,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          Future<void>.microtask(() {
                            if (mounted) _showQuotationTemplate(customer);
                          });
                        },
                        icon: const Icon(Icons.request_quote_outlined),
                        label: const Text('Create Quotation'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          Future<void>.microtask(() {
                            if (mounted) {
                              _showCustomerEntryDialog(
                                customer,
                                title: 'Receive Payment',
                                amountLabel: 'Payment Amount',
                                actionType: 'payment',
                              );
                            }
                          });
                        },
                        icon: const Icon(Icons.payments_outlined),
                        label: const Text('Receive Payment'),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          _openCustomerForm(customer: customer);
                        },
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit Customer'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          ),
        );
      },
    );
  }

  Widget _creditUsagePanel(Customer customer) {
    final limit = customer.creditLimit;
    final ratio = limit <= 0
        ? (customer.outstanding > 0 ? 1.0 : 0.0)
        : (customer.outstanding / limit).clamp(0.0, 1.0).toDouble();
    final percent = (ratio * 100).round();
    final color = percent >= 90
        ? Colors.redAccent
        : percent >= 70
            ? AppColors.warning
            : AppColors.success;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Credit utilization',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text(
                '$percent%',
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 8,
              backgroundColor: AppColors.border,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '${_currency(customer.outstanding)} used of ${_currency(customer.creditLimit)}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          if (percent >= 90)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text(
                'High credit usage â€” review this account before extending credit.',
                style: TextStyle(
                  color: Colors.redAccent,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _detailRow(String title, String value) {
    final canCopy = value.trim().isNotEmpty &&
        (title == 'Mobile' || title == 'Email' || title == 'GSTIN');

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 420;
        final displayValue = value.isEmpty ? '-' : value;

        Widget copyButton() => IconButton(
              tooltip: 'Copy $title',
              visualDensity: VisualDensity.compact,
              constraints: const BoxConstraints.tightFor(width: 36, height: 36),
              padding: EdgeInsets.zero,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: value));
                _showMessage('$title copied');
              },
              icon: const Icon(Icons.copy_outlined, size: 18),
            );

        if (compact) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: SelectableText(
                        displayValue,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    if (canCopy) copyButton(),
                  ],
                ),
              ],
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 100,
                child: Text(
                  title,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
              Expanded(
                child: SelectableText(
                  displayValue,
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
              ),
              if (canCopy) copyButton(),
            ],
          ),
        );
      },
    );
  }

  Widget _detailCard(String title, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _historyRow(
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(color: AppColors.border),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.woodBrown),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.arrow_forward_ios,
            size: 14,
          ),
        ],
      ),
    );
  }

  // =====================================================
  // HELPERS
  // =====================================================

  InputDecoration _formDecoration(
    String label, {
    String? hint,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: AppColors.background,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }

  String _currency(double amount) {
    return '\u{20B9}${amount.toStringAsFixed(0)}';
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}


/// Full-page customer form. It returns the completed customer to CustomersScreen
/// instead of displaying a modal dialog.
class CustomerFormScreen extends StatefulWidget {
  final Customer? customer;

  const CustomerFormScreen({super.key, this.customer});

  @override
  State<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends State<CustomerFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _gstController;
  late final TextEditingController _addressController;
  late final TextEditingController _cityController;
  late final TextEditingController _stateController;
  late final TextEditingController _deliveryAddressController;
  late final TextEditingController _deliveryCityController;
  late final TextEditingController _deliveryStateController;
  late final TextEditingController _creditController;
  late final TextEditingController _totalSalesController;
  late final TextEditingController _outstandingController;

  late String _type;
  late String _status;
  late DateTime _addedOn;
  bool _sameAsBillingAddress = true;

  bool get _isEdit => widget.customer != null;

  @override
  void initState() {
    super.initState();
    final customer = widget.customer;
    _addedOn = customer?.createdAt ?? DateTime.now();
    _nameController = TextEditingController(text: customer?.name ?? '');
    _phoneController = TextEditingController(text: customer?.phone ?? '');
    _emailController = TextEditingController(text: customer?.email ?? '');
    _gstController = TextEditingController(text: customer?.gstNumber ?? '');
    _addressController = TextEditingController(text: customer?.address ?? '');
    _cityController = TextEditingController(text: customer?.city ?? '');
    _stateController = TextEditingController(text: customer?.state ?? '');
    _deliveryAddressController = TextEditingController(
      text: customer?.deliveryAddress.isNotEmpty == true
          ? customer!.deliveryAddress
          : customer?.address ?? '',
    );
    _deliveryCityController = TextEditingController(
      text: customer?.deliveryCity.isNotEmpty == true
          ? customer!.deliveryCity
          : customer?.city ?? '',
    );
    _deliveryStateController = TextEditingController(
      text: customer?.deliveryState.isNotEmpty == true
          ? customer!.deliveryState
          : customer?.state ?? '',
    );
    _sameAsBillingAddress = customer == null ||
        ((customer.deliveryAddress.isEmpty ||
                customer.deliveryAddress == customer.address) &&
            (customer.deliveryCity.isEmpty ||
                customer.deliveryCity == customer.city) &&
            (customer.deliveryState.isEmpty ||
                customer.deliveryState == customer.state));
    _creditController = TextEditingController(
      text: customer?.creditLimit.toString() ?? '0',
    );
    _totalSalesController = TextEditingController(
      text: customer?.totalSales.toString() ?? '0',
    );
    _outstandingController = TextEditingController(
      text: customer?.outstanding.toString() ?? '0',
    );
    _type = customer?.type ?? 'Customer';
    _status = customer?.status ?? 'Active';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _gstController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _deliveryAddressController.dispose();
    _deliveryCityController.dispose();
    _deliveryStateController.dispose();
    _creditController.dispose();
    _totalSalesController.dispose();
    _outstandingController.dispose();
    super.dispose();
  }

  void _saveCustomer() {
    if (!_formKey.currentState!.validate()) return;

    final existing = widget.customer;
    final creditLimit = double.parse(_creditController.text.trim());
    final totalSales = double.parse(_totalSalesController.text.trim());
    final outstanding = double.parse(_outstandingController.text.trim());

    Navigator.of(context).pop(
      Customer(
        databaseId: existing?.databaseId ?? '',
        customerId: existing?.customerId ?? '',
        name: _nameController.text.trim(),
        type: _type,
        phone: _phoneController.text.trim(),
        email: _emailController.text.trim(),
        gstNumber: _gstController.text.trim().toUpperCase(),
        address: _addressController.text.trim(),
        city: _cityController.text.trim(),
        state: _stateController.text.trim(),
        deliveryAddress: _sameAsBillingAddress
            ? _addressController.text.trim()
            : _deliveryAddressController.text.trim(),
        deliveryCity: _sameAsBillingAddress
            ? _cityController.text.trim()
            : _deliveryCityController.text.trim(),
        deliveryState: _sameAsBillingAddress
            ? _stateController.text.trim()
            : _deliveryStateController.text.trim(),
        creditLimit: creditLimit,
        outstanding: outstanding,
        totalSales: totalSales,
        status: _status,
        createdAt: _addedOn,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        title: Text(_isEdit ? 'Edit Customer' : 'Add Customer'),
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back),
        ),
        actions: const [],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: AppColors.border),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 14 : 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1050),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildFormHero(isMobile),
                  const SizedBox(height: 22),
                  _buildSectionCard(
                    title: 'Basic information',
                    subtitle: 'Add the customer name and account type.',
                    icon: Icons.person_outline,
                    child: _responsiveFields(
                      isMobile,
                      [
                        _textField(
                          _nameController,
                          'Customer / Business Name',
                          'Enter full name',
                          requiredField: true,
                          icon: Icons.badge_outlined,
                        ),
                        _dropdownField(
                          label: 'Customer Type',
                          value: _type,
                          items: const ['Customer', 'Dealer'],
                          icon: Icons.storefront_outlined,
                          onChanged: (value) => setState(() => _type = value),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildSectionCard(
                    title: 'Added On',
                    subtitle: 'Select the customer or dealer account date.',
                    icon: Icons.event_available_outlined,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: _addedOn,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (picked != null && mounted) {
                          setState(() => _addedOn = DateTime(picked.year, picked.month, picked.day));
                        }
                      },
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(10),
                          color: Colors.white,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.calendar_month_outlined, color: AppColors.woodBrown),
                            const SizedBox(width: 12),
                            Expanded(child: Text(_formatAddedOn(_addedOn), style: const TextStyle(fontWeight: FontWeight.w600))),
                            const Icon(Icons.edit_calendar_outlined, color: AppColors.textSecondary),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    title: 'Contact details',
                    subtitle: 'How can your team contact this customer?',
                    icon: Icons.contact_phone_outlined,
                    child: _responsiveFields(
                      isMobile,
                      [
                        _textField(
                          _phoneController,
                          'Mobile Number',
                          'Enter mobile number',
                          requiredField: true,
                          icon: Icons.phone_outlined,
                          keyboardType: TextInputType.phone,
                          validator: (value) {
                            final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                            if (digits.length < 10) {
                              return 'Enter a valid mobile number';
                            }
                            return null;
                          },
                        ),
                        _textField(
                          _emailController,
                          'Email Address',
                          'name@example.com',
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                          validator: (value) {
                            final email = (value ?? '').trim();
                            if (email.isNotEmpty &&
                                !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                                    .hasMatch(email)) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        _textField(
                          _gstController,
                          'GSTIN',
                          'GST number (optional)',
                          icon: Icons.receipt_long_outlined,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    title: 'Billing Address',
                    subtitle: 'Enter the address used for billing and invoices.',
                    icon: Icons.receipt_long_outlined,
                    child: Column(
                      children: [
                        _textField(
                          _addressController,
                          'Billing Address',
                          'Door number, street, area',
                          icon: Icons.home_outlined,
                          maxLines: 2,
                        ),
                        const SizedBox(height: 14),
                        _responsiveFields(
                          isMobile,
                          [
                            _textField(
                              _cityController,
                              'Billing City',
                              'Enter city',
                              icon: Icons.location_city_outlined,
                            ),
                            _textField(
                              _stateController,
                              'Billing State',
                              'Enter state',
                              icon: Icons.map_outlined,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    title: 'Delivery Address',
                    subtitle: 'Where should the products be delivered?',
                    icon: Icons.local_shipping_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: _sameAsBillingAddress,
                          activeColor: AppColors.woodBrown,
                          title: const Text(
                            'Same as billing address',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Use the billing address as the delivery location',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          onChanged: (value) {
                            setState(() {
                              _sameAsBillingAddress = value ?? false;
                              if (_sameAsBillingAddress) {
                                _deliveryAddressController.text =
                                    _addressController.text;
                                _deliveryCityController.text =
                                    _cityController.text;
                                _deliveryStateController.text =
                                    _stateController.text;
                              }
                            });
                          },
                        ),
                        if (!_sameAsBillingAddress) ...[
                          const SizedBox(height: 12),
                          _textField(
                            _deliveryAddressController,
                            'Delivery Address',
                            'Door number, street, area',
                            icon: Icons.local_shipping_outlined,
                            maxLines: 2,
                          ),
                          const SizedBox(height: 14),
                          _responsiveFields(
                            isMobile,
                            [
                              _textField(
                                _deliveryCityController,
                                'Delivery City',
                                'Enter delivery city',
                                icon: Icons.location_city_outlined,
                              ),
                              _textField(
                                _deliveryStateController,
                                'Delivery State',
                                'Enter delivery state',
                                icon: Icons.map_outlined,
                              ),
                            ],
                          ),
                        ] else
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.background,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: const Text(
                              'Delivery address will automatically use the billing address.',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildSectionCard(
                    title: 'Account settings',
                    subtitle: 'Set the credit limit and account status.',
                    icon: Icons.account_balance_wallet_outlined,
                    child: _responsiveFields(
                      isMobile,
                      [
                        _textField(
                          _creditController,
                          'Credit Limit (\u{20B9})',
                          '0.00',
                          icon: Icons.currency_rupee,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (value) {
                            final amount = double.tryParse((value ?? '').trim());
                            if (amount == null || amount < 0) {
                              return 'Enter a valid credit limit';
                            }
                            return null;
                          },
                        ),
                        _textField(
                          _totalSalesController,
                          'Total Sales (\u{20B9})',
                          'Enter total sales',
                          icon: Icons.trending_up,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (value) {
                            final amount = double.tryParse((value ?? '').trim());
                            if (amount == null || amount < 0) {
                              return 'Enter a valid total sales amount';
                            }
                            return null;
                          },
                        ),
                        _textField(
                          _outstandingController,
                          'Outstanding (\u{20B9})',
                          'Enter outstanding balance',
                          icon: Icons.account_balance_wallet_outlined,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          validator: (value) {
                            final amount = double.tryParse((value ?? '').trim());
                            if (amount == null || amount < 0) {
                              return 'Enter a valid outstanding amount';
                            }
                            return null;
                          },
                        ),
                        _dropdownField(
                          label: 'Account Status',
                          value: _status,
                          items: const ['Active', 'Inactive'],
                          icon: Icons.toggle_on_outlined,
                          onChanged: (value) => setState(() => _status = value),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.woodBrown.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.woodBrown.withOpacity(0.16),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.info_outline, color: AppColors.woodBrown),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Required fields: customer name and mobile number. '
                            'You can add the remaining details later.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _saveCustomer,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(_isEdit ? 'Save Changes' : 'Save Customer'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.woodBrown,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 52),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 16,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFormHero(bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 18 : 24),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.woodBrown,
            AppColors.woodBrown.withOpacity(0.82),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: isMobile ? 46 : 58,
            height: isMobile ? 46 : 58,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              _isEdit ? Icons.edit_outlined : Icons.person_add_alt_1,
              color: Colors.white,
              size: isMobile ? 24 : 30,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _isEdit ? 'Update customer account' : 'Create a customer account',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isMobile ? 17 : 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Organize contact, billing and credit details in one place.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.woodBrown.withOpacity(0.09),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: AppColors.woodBrown, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          child,
        ],
      ),
    );
  }

  Widget _responsiveFields(bool isMobile, List<Widget> fields) {
    if (isMobile || fields.length == 1) {
      return Column(
        children: [
          for (var i = 0; i < fields.length; i++) ...[
            fields[i],
            if (i != fields.length - 1) const SizedBox(height: 14),
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < fields.length; i++) ...[
          Expanded(child: fields[i]),
          if (i != fields.length - 1) const SizedBox(width: 16),
        ],
      ],
    );
  }

  Widget _textField(
    TextEditingController controller,
    String label,
    String hint, {
    bool requiredField = false,
    IconData? icon,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      validator: validator ??
          (requiredField
              ? (value) {
                  if ((value ?? '').trim().isEmpty) {
                    return '$label is required';
                  }
                  return null;
                }
              : null),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon, size: 19),
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
      ),
    );
  }

  Widget _dropdownField({
    required String label,
    required String value,
    required List<String> items,
    required IconData icon,
    required ValueChanged<String> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 19),
        filled: true,
        fillColor: AppColors.background,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppColors.border),
        ),
      ),
      items: items
          .map(
            (item) => DropdownMenuItem(
              value: item,
              child: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    );
  }
}







/// Month labels used by the customer report period selector.
class DateFormatMonth {
  static const List<String> _names = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static String name(int month) =>
      month >= 1 && month <= 12 ? _names[month - 1] : 'Month';
}
