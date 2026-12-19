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