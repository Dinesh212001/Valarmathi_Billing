// import 'dart:convert';

// import 'package:flutter/material.dart';

// import 'record_payment_screen.dart';
// import '../../core/theme/app_colors.dart';
// import '../../core/utils/web_download.dart';

// // ==========================================================
// // PAYMENT MODEL
// // ==========================================================

// class Payment {
//   String receiptNumber;
//   String customer;
//   String invoiceNumber;
//   String branch;
//   DateTime paymentDate;
//   String method;
//   double amount;
//   double invoiceTotal;
//   double additionalRent;
//   double gstPercent;
//   String referenceNumber;
//   String notes;

//   Payment({
//     required this.receiptNumber,
//     required this.customer,
//     required this.invoiceNumber,
//     required this.branch,
//     required this.paymentDate,
//     required this.method,
//     required this.amount,
//     this.invoiceTotal = 0,
//     this.additionalRent = 0,
//     this.gstPercent = 0,
//     this.referenceNumber = '',
//     this.notes = '',
//   });

//   double get taxableAmount => invoiceTotal + additionalRent;
//   double get gstAmount => taxableAmount * gstPercent / 100;
//   double get grandTotal => taxableAmount + gstAmount;
//   double get totalPaid => amount;

//   double get pendingBalance =>
//       (grandTotal - totalPaid).clamp(0, double.infinity).toDouble();

//   String get paymentStatus {
//     if (pendingBalance <= 0) return 'Paid';
//     if (totalPaid <= 0) return 'Pending';
//     return 'Partially Paid';
//   }

//   Color get statusColor {
//     switch (paymentStatus) {
//       case 'Paid':
//         return AppColors.success;
//       case 'Partially Paid':
//         return AppColors.warning;
//       default:
//         return AppColors.error;
//     }
//   }
// }

// // ==========================================================
// // PAYMENTS SCREEN
// // ==========================================================

// class PaymentsScreen extends StatefulWidget {
//   const PaymentsScreen({super.key});

//   @override
//   State<PaymentsScreen> createState() => _PaymentsScreenState();
// }

// class _PaymentsScreenState extends State<PaymentsScreen> {
//   final searchController = TextEditingController();
//   final paymentsVerticalController = ScrollController();
//   final paymentsHorizontalController = ScrollController();

//   String selectedMethod = 'All';
//   String selectedMonth = 'All Months';
//   String selectedBranch = 'All Branches';

//   final List<String> methods = [
//     'All',
//     'Cash',
//     'UPI',
//     'Bank Transfer',
//     'Cheque',
//     'Card',
//   ];

//   final List<String> months = [
//     'All Months',
//     'January',
//     'February',
//     'March',
//     'April',
//     'May',
//     'June',
//     'July',
//     'August',
//     'September',
//     'October',
//     'November',
//     'December',
//   ];

//   final List<String> branches = [
//     'All Branches',
//     'Coimbatore Branch',
//     'Salem Branch',
//     'Chennai Branch',
//   ];

//   final List<Payment> payments = [
//     // 1. PAID
//     Payment(
//       receiptNumber: 'PAY-2026-001',
//       customer: 'Sri Lakshmi Furniture',
//       invoiceNumber: 'INV-2026-001',
//       branch: 'Salem Branch',
//       paymentDate: DateTime(2026, 11, 25),
//       method: 'UPI',
//       amount: 50010,
//       invoiceTotal: 50010,
//       referenceNumber: 'UPI-458921',
//     ),

//     // 2. PARTIALLY PAID
//     Payment(
//       receiptNumber: 'PAY-2026-002',
//       customer: 'Modern Home Dealers',
//       invoiceNumber: 'INV-2026-003',
//       branch: 'Coimbatore Branch',
//       paymentDate: DateTime(2026, 11, 24),
//       method: 'Bank Transfer',
//       amount: 59000,
//       invoiceTotal: 100000,
//       referenceNumber: 'NEFT-987654',
//     ),

//     // 3. PAID
//     Payment(
//       receiptNumber: 'PAY-2026-003',
//       customer: 'Royal Interiors',
//       invoiceNumber: 'INV-2026-002',
//       branch: 'Chennai Branch',
//       paymentDate: DateTime(2026, 11, 23),
//       method: 'Cheque',
//       amount: 40000,
//       invoiceTotal: 40000,
//       referenceNumber: 'CHQ-100245',
//     ),

//     // 4. PAID
//     Payment(
//       receiptNumber: 'PAY-2026-004',
//       customer: 'Kumar Furniture',
//       invoiceNumber: 'INV-2026-004',
//       branch: 'Salem Branch',
//       paymentDate: DateTime(2026, 11, 21),
//       method: 'Cash',
//       amount: 30000,
//       invoiceTotal: 30000,
//     ),

//     // 5. PENDING
//     Payment(
//       receiptNumber: 'PAY-2026-005',
//       customer: 'Anand Home Needs',
//       invoiceNumber: 'INV-2026-005',
//       branch: 'Chennai Branch',
//       paymentDate: DateTime(2026, 11, 27),
//       method: 'UPI',
//       amount: 0,
//       invoiceTotal: 25001,
//       referenceNumber: 'UPI-FAILED-771',
//     ),
//   ];

//   // ========================================================
//   // COMMON HELPERS
//   // ========================================================

//   String money(double amount) => '₹${amount.toStringAsFixed(2)}';

//   String date(DateTime value) =>
//       '${value.day.toString().padLeft(2, '0')}/'
//       '${value.month.toString().padLeft(2, '0')}/'
//       '${value.year}';

//   void showMessage(String message) {
//     ScaffoldMessenger.of(context)
//         .showSnackBar(SnackBar(content: Text(message)));
//   }

//   Map<String, dynamic> paymentToMap(Payment payment) {
//     return {
//       'customer': payment.customer,
//       'invoiceNumber': payment.invoiceNumber,
//       'branch': payment.branch,
//       'paymentDate': payment.paymentDate,
//       'method': payment.method,
//       'amount': payment.amount,
//       'invoiceTotal': payment.invoiceTotal,
//       'additionalRent': payment.additionalRent,
//       'gstPercent': payment.gstPercent,
//       'gstAmount': payment.gstAmount,
//       'grandTotal': payment.grandTotal,
//       'referenceNumber': payment.referenceNumber,
//       'notes': payment.notes,
//     };
//   }

//   // ========================================================
//   // RECEIPT NUMBER
//   // ========================================================

//   String generateReceiptNumber() {
//     final nextNumber = payments.length + 1;
//     return 'PAY-${DateTime.now().year}-'
//         '${nextNumber.toString().padLeft(3, '0')}';
//   }

//   void renumberReceipts() {
//     for (int i = 0; i < payments.length; i++) {
//       payments[i].receiptNumber =
//           'PAY-${DateTime.now().year}-${(i + 1).toString().padLeft(3, '0')}';
//     }
//   }

//   // ========================================================
//   // ADD PAYMENT
//   // ========================================================

//   Future<void> addPayment() async {
//     final result = await Navigator.push(
//       context,
//       MaterialPageRoute(builder: (context) => const RecordPaymentScreen()),
//     );

//     if (!mounted || result == null || result is! Map) return;

//     setState(() {
//       payments.add(
//         Payment(
//           receiptNumber: generateReceiptNumber(),
//           customer: result['customer'].toString(),
//           invoiceNumber: result['invoiceNumber'].toString(),
//           branch: result['branch'].toString(),
//           paymentDate: result['paymentDate'] as DateTime,
//           method: result['method'].toString(),
//           amount: (result['amount'] as num).toDouble(),
//           invoiceTotal: (result['invoiceTotal'] as num).toDouble(),
//           additionalRent: (result['additionalRent'] as num?)?.toDouble() ?? 0,
//           gstPercent: (result['gstPercent'] as num?)?.toDouble() ?? 0,
//           referenceNumber: result['referenceNumber']?.toString() ?? '',
//           notes: result['notes']?.toString() ?? '',
//         ),
//       );

//       renumberReceipts();
//     });

//     showMessage('Payment saved successfully');
//   }

//   // / ========================================================
//   // VIEW PAYMENT - FULL SCREEN
//   // ========================================================

//   Future<void> viewPayment(Payment payment) async {
//     await Navigator.push(
//       context,
//       MaterialPageRoute(
//         builder: (context) => PaymentDetailsScreen(payment: payment),
//       ),
//     );
//   }

//   // ========================================================
//   // EDIT PAYMENT
//   // ========================================================

//   Future<void> editPayment(Payment payment) async {
//     final result = await Navigator.push(
//       context,
//       MaterialPageRoute(
//         builder: (context) => RecordPaymentScreen(
//           initialData: paymentToMap(payment),
//           readOnly: false,
//         ),
//       ),
//     );

//     if (!mounted || result == null || result is! Map) return;

//     setState(() {
//       payment.customer = result['customer'].toString();
//       payment.invoiceNumber = result['invoiceNumber'].toString();
//       payment.branch = result['branch'].toString();
//       payment.paymentDate = result['paymentDate'] as DateTime;
//       payment.method = result['method'].toString();
//       payment.amount = (result['amount'] as num).toDouble();
//       payment.invoiceTotal = (result['invoiceTotal'] as num).toDouble();

//       payment.additionalRent =
//           (result['additionalRent'] as num?)?.toDouble() ?? 0;

//       payment.gstPercent = (result['gstPercent'] as num?)?.toDouble() ?? 0;

//       payment.referenceNumber = result['referenceNumber']?.toString() ?? '';
//       payment.notes = result['notes']?.toString() ?? '';
//     });

//     showMessage('Payment updated successfully');
//   }

//   // ========================================================
//   // DELETE PAYMENT
//   // ========================================================

//   Future<void> deletePayment(Payment payment) async {
//     final confirm = await showDialog<bool>(
//       context: context,
//       builder: (dialogContext) {
//         return AlertDialog(
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(14),
//           ),
//           title: const Row(
//             children: [
//               Icon(Icons.delete_outline, color: AppColors.error),
//               SizedBox(width: 10),
//               Text('Delete Payment'),
//             ],
//           ),
//           content: Text(
//             'Are you sure you want to delete receipt '
//             '${payment.receiptNumber}?',
//           ),
//           actions: [
//             TextButton(
//               onPressed: () => Navigator.pop(dialogContext, false),
//               child: const Text('Cancel'),
//             ),
//             FilledButton.icon(
//               style: FilledButton.styleFrom(backgroundColor: AppColors.error),
//               onPressed: () => Navigator.pop(dialogContext, true),
//               icon: const Icon(Icons.delete_outline, size: 18),
//               label: const Text('Delete'),
//             ),
//           ],
//         );
//       },
//     );

//     if (confirm == true && mounted) {
//       setState(() {
//         payments.remove(payment);
//         renumberReceipts();
//       });

//       showMessage('Deleted. Receipt numbers updated successfully');
//     }
//   }

//   // ========================================================
//   // PRINT RECEIPT
//   // ========================================================

//   String escapeHtml(String value) {
//     return value
//         .replaceAll('&', '&amp;')
//         .replaceAll('<', '&lt;')
//         .replaceAll('>', '&gt;')
//         .replaceAll('"', '&quot;')
//         .replaceAll("'", '&#39;');
//   }

//   void printReceipt(Payment payment) {
//     final statusColor = payment.paymentStatus == 'Paid'
//         ? '#16803d'
//         : payment.paymentStatus == 'Partially Paid'
//         ? '#c27803'
//         : '#c62828';

//     final receiptHtml =
//         '''
// <!DOCTYPE html>
// <html>
// <head>
// <meta charset="UTF-8">
// <title>Payment Receipt - ${escapeHtml(payment.receiptNumber)}</title>

// <style>
// * {
//   box-sizing: border-box;
//   -webkit-print-color-adjust: exact !important;
//   print-color-adjust: exact !important;
// }

// body {
//   font-family: Arial, sans-serif;
//   padding: 35px;
//   color: #333;
//   background: #fff;
// }

// .receipt {
//   max-width: 650px;
//   margin: auto;
//   border: 1px solid #ddd;
//   padding: 30px;
//   background: #fff;
// }

// h2 {
//   text-align: center;
//   color: #16803d;
//   margin-bottom: 5px;
// }

// .subtitle {
//   text-align: center;
//   color: #777;
//   letter-spacing: 2px;
// }

// hr {
//   border: 0;
//   border-top: 1px solid #ddd;
//   margin: 22px 0;
// }

// .line {
//   display: flex;
//   justify-content: space-between;
//   gap: 20px;
//   padding: 11px 0;
//   border-bottom: 1px solid #eee;
// }

// .line span {
//   color: #666;
// }

// .line strong {
//   text-align: right;
// }

// .status {
//   color: $statusColor !important;
// }

// .amount {
//   font-size: 21px;
//   font-weight: bold;
//   color: #16803d;
//   margin-top: 22px;
//   text-align: right;
// }

// .thanks {
//   text-align: center;
//   margin-top: 35px;
//   color: #777;
// }

// @media print {
//   body {
//     padding: 0;
//     -webkit-print-color-adjust: exact !important;
//     print-color-adjust: exact !important;
//   }

//   .receipt {
//     border: none;
//     max-width: 100%;
//   }
// }
// </style>
// </head>

// <body>

// <div class="receipt">

//   <h2>VALARMATHI INDUSTRIES</h2>
//   <div class="subtitle">PAYMENT RECEIPT</div>
//   <hr>

//   <div class="line">
//     <span>Receipt Number</span>
//     <strong>${escapeHtml(payment.receiptNumber)}</strong>
//   </div>

//   <div class="line">
//     <span>Customer</span>
//     <strong>${escapeHtml(payment.customer)}</strong>
//   </div>

//   <div class="line">
//     <span>Invoice Number</span>
//     <strong>${escapeHtml(payment.invoiceNumber)}</strong>
//   </div>

//   <div class="line">
//     <span>Branch</span>
//     <strong>${escapeHtml(payment.branch)}</strong>
//   </div>

//   <div class="line">
//     <span>Payment Date</span>
//     <strong>${date(payment.paymentDate)}</strong>
//   </div>

//   <div class="line">
//     <span>Payment Method</span>
//     <strong>${escapeHtml(payment.method)}</strong>
//   </div>

//   <div class="line">
//     <span>Payment Status</span>
//     <strong class="status">${escapeHtml(payment.paymentStatus)}</strong>
//   </div>

//   <div class="line">
//     <span>Reference Number</span>
//     <strong>${escapeHtml(payment.referenceNumber.isEmpty ? '-' : payment.referenceNumber)}</strong>
//   </div>

//   <hr>

//   <div class="line">
//     <span>Invoice Amount</span>
//     <strong>${money(payment.invoiceTotal)}</strong>
//   </div>

//   <div class="line">
//     <span>Additional Rent</span>
//     <strong>${money(payment.additionalRent)}</strong>
//   </div>

//   <div class="line">
//     <span>Taxable Amount</span>
//     <strong>${money(payment.taxableAmount)}</strong>
//   </div>

//   <div class="line">
//     <span>GST (${payment.gstPercent.toStringAsFixed(2)}%)</span>
//     <strong>${money(payment.gstAmount)}</strong>
//   </div>

//   <div class="line">
//     <span>Grand Total</span>
//     <strong>${money(payment.grandTotal)}</strong>
//   </div>

//   <div class="line">
//     <span>Amount Received</span>
//     <strong>${money(payment.totalPaid)}</strong>
//   </div>

//   <div class="line">
//     <span>Balance Amount</span>
//     <strong>${money(payment.pendingBalance)}</strong>
//   </div>

//   <div class="amount">
//     Amount Received: ${money(payment.amount)}
//   </div>

//   ${payment.notes.isNotEmpty ? '<hr><div class="line"><span>Notes</span><strong>${escapeHtml(payment.notes)}</strong></div>' : ''}

//   <hr>

//   <div class="thanks">
//     Thank you for your payment.
//   </div>

// </div>

// <script>
// window.onload = function() {
//   window.focus();

//   setTimeout(function() {
//     window.print();
//   }, 500);
// };
// </script>

// </body>
// </html>
// ''';

//     final opened = openWebHtmlInNewTab(
//       utf8.encode(receiptHtml),
//       'text/html;charset=utf-8',
//       revokeAfter: const Duration(seconds: 30),
//     );

//     if (!opened) {
//       showMessage(
//         'Print window blocked. Please allow pop-ups in your browser.',
//       );
//     }
//   }

//   // ========================================================
//   // FILTERED PAYMENTS
//   // ========================================================

//   List<Payment> get filteredPayments {
//     final query = searchController.text.trim().toLowerCase();

//     return payments.where((payment) {
//       final matchesSearch =
//           payment.receiptNumber.toLowerCase().contains(query) ||
//           payment.customer.toLowerCase().contains(query) ||
//           payment.invoiceNumber.toLowerCase().contains(query) ||
//           payment.referenceNumber.toLowerCase().contains(query);

//       final matchesMethod =
//           selectedMethod == 'All' || payment.method == selectedMethod;

//       final monthName = months[payment.paymentDate.month];

//       final matchesMonth =
//           selectedMonth == 'All Months' || monthName == selectedMonth;

//       final matchesBranch =
//           selectedBranch == 'All Branches' || payment.branch == selectedBranch;

//       return matchesSearch && matchesMethod && matchesMonth && matchesBranch;
//     }).toList();
//   }

//   // ========================================================
//   // DASHBOARD TOTALS
//   // ========================================================

//   double get totalInvoiceAmount =>
//       payments.fold(0, (sum, payment) => sum + payment.grandTotal);

//   double get totalReceived =>
//       payments.fold(0, (sum, payment) => sum + payment.totalPaid);

//   double get totalBalance =>
//       payments.fold(0, (sum, payment) => sum + payment.pendingBalance);

//   // ========================================================
//   // DISPOSE
//   // ========================================================

//   @override
//   void dispose() {
//     searchController.dispose();
//     paymentsVerticalController.dispose();
//     paymentsHorizontalController.dispose();
//     super.dispose();
//   }

//   // ========================================================
//   // BUILD
//   // ========================================================

//   @override
//   Widget build(BuildContext context) {
//     final theme = Theme.of(context);
//     final width = MediaQuery.of(context).size.width;
//     final isMobile = width < 600;
//     final columns = width >= 800 ? 4 : 2;
//     final statWidth = (width - 20 * (columns - 1) - 40) / columns;

//     return SafeArea(
//       child: SingleChildScrollView(
//         padding: const EdgeInsets.all(20),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               mainAxisAlignment: MainAxisAlignment.spaceBetween,
//               crossAxisAlignment: CrossAxisAlignment.center,
//               children: [
//                 SizedBox(
//                   width: width < 700 ? width - 40 : 520,
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       Text(
//                         'Payments',
//                         style: theme.textTheme.headlineMedium?.copyWith(
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
//                       const SizedBox(height: 5),
//                       Text(
//                         'Track customer payments, receipts and payment methods',
//                         style: theme.textTheme.bodyMedium?.copyWith(
//                           color: Colors.grey,
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//                 FilledButton.icon(
//                   onPressed: addPayment,
//                   icon: const Icon(Icons.add, color: Colors.white),
//                   label: const Text(
//                     'Record Payment',
//                     style: TextStyle(
//                       color: Colors.white,
//                       fontWeight: FontWeight.w600,
//                     ),
//                   ),
//                   style: FilledButton.styleFrom(
//                     backgroundColor: AppColors.brandGreen,
//                     padding: const EdgeInsets.symmetric(
//                       horizontal: 18,
//                       vertical: 14,
//                     ),
//                     shape: RoundedRectangleBorder(
//                       borderRadius: BorderRadius.circular(9),
//                     ),
//                   ),
//                 ),
//               ],
//             ),

//             const SizedBox(height: 18),

//             Wrap(
//               spacing: 20,
//               runSpacing: 12,
//               children: [
//                 _statCard(
//                   'Total Payments',
//                   '${payments.length}',
//                   Icons.receipt_long,
//                   AppColors.primaryBlue,
//                   statWidth,
//                 ),
//                 _statCard(
//                   'Grand Total Value',
//                   money(totalInvoiceAmount),
//                   Icons.receipt_outlined,
//                   AppColors.primaryBlue,
//                   statWidth,
//                 ),
//                 _statCard(
//                   'Total Received',
//                   money(totalReceived),
//                   Icons.check_circle_outline,
//                   AppColors.success,
//                   statWidth,
//                 ),
//                 _statCard(
//                   'Total Balance',
//                   money(totalBalance),
//                   Icons.account_balance_wallet_outlined,
//                   AppColors.warning,
//                   statWidth,
//                 ),
//               ],
//             ),

//             const SizedBox(height: 18),

//             Wrap(
//               spacing: 12,
//               runSpacing: 12,
//               children: [
//                 SizedBox(
//                   width: width < 600 ? width - 40 : 300,
//                   child: TextField(
//                     controller: searchController,
//                     onChanged: (_) => setState(() {}),
//                     decoration: InputDecoration(
//                       prefixIcon: const Icon(Icons.search),
//                       hintText: 'Search receipt, customer, invoice...',
//                       border: OutlineInputBorder(
//                         borderRadius: BorderRadius.circular(12),
//                       ),
//                     ),
//                   ),
//                 ),
//                 _filterDropdown(
//                   width: width < 600 ? (width - 52) / 2 : 180,
//                   label: 'Payment Method',
//                   value: selectedMethod,
//                   items: methods,
//                   onChanged: (value) {
//                     setState(() => selectedMethod = value ?? 'All');
//                   },
//                 ),
//                 _filterDropdown(
//                   width: width < 600 ? (width - 52) / 2 : 160,
//                   label: 'Month',
//                   value: selectedMonth,
//                   items: months,
//                   onChanged: (value) {
//                     setState(() {
//                       selectedMonth = value ?? 'All Months';
//                     });
//                   },
//                 ),
//                 _filterDropdown(
//                   width: width < 600 ? (width - 52) / 2 : 190,
//                   label: 'Branch',
//                   value: selectedBranch,
//                   items: branches,
//                   onChanged: (value) {
//                     setState(() {
//                       selectedBranch = value ?? 'All Branches';
//                     });
//                   },
//                 ),
//               ],
//             ),

//             const SizedBox(height: 16),

//             SizedBox(
//               height: isMobile ? 480 : 410,
//               child: LayoutBuilder(
//                 builder: (context, box) {
//                   if (box.maxWidth < 750) {
//                     if (filteredPayments.isEmpty) {
//                       return const Center(child: Text('No payments found'));
//                     }

//                     return ListView.builder(
//                       itemCount: filteredPayments.length,
//                       itemBuilder: (context, index) {
//                         return _paymentCard(filteredPayments[index]);
//                       },
//                     );
//                   }

//                   return Card(
//                     clipBehavior: Clip.antiAlias,
//                     child: Scrollbar(
//                       controller: paymentsVerticalController,
//                       thumbVisibility: true,
//                       child: SingleChildScrollView(
//                         controller: paymentsVerticalController,
//                         child: Scrollbar(
//                           controller: paymentsHorizontalController,
//                           thumbVisibility: true,
//                           notificationPredicate: (n) => n.depth == 1,
//                           child: SingleChildScrollView(
//                             controller: paymentsHorizontalController,
//                             scrollDirection: Axis.horizontal,
//                             child: DataTable(
//                               columnSpacing: 22,
//                               headingRowColor: WidgetStateProperty.all(
//                                 AppColors.lightBlueBackground,
//                               ),
//                               columns: const [
//                                 DataColumn(label: Text('Receipt No.')),
//                                 DataColumn(label: Text('Customer')),
//                                 DataColumn(label: Text('Invoice')),
//                                 DataColumn(label: Text('Branch')),
//                                 DataColumn(label: Text('Date')),
//                                 DataColumn(label: Text('Method')),
//                                 DataColumn(label: Text('Invoice Amount')),
//                                 DataColumn(label: Text('Additional Rent')),
//                                 DataColumn(label: Text('GST')),
//                                 DataColumn(label: Text('Grand Total')),
//                                 DataColumn(label: Text('Amount Received')),
//                                 DataColumn(label: Text('Balance')),
//                                 DataColumn(label: Text('Status')),
//                                 DataColumn(label: Text('Actions')),
//                               ],
//                               rows: filteredPayments.map((payment) {
//                                 return DataRow(
//                                   cells: [
//                                     DataCell(Text(payment.receiptNumber)),
//                                     DataCell(Text(payment.customer)),
//                                     DataCell(Text(payment.invoiceNumber)),
//                                     DataCell(Text(payment.branch)),
//                                     DataCell(Text(date(payment.paymentDate))),
//                                     DataCell(Text(payment.method)),
//                                     DataCell(Text(money(payment.invoiceTotal))),
//                                     DataCell(
//                                       Text(money(payment.additionalRent)),
//                                     ),
//                                     DataCell(
//                                       Text(
//                                         '${payment.gstPercent.toStringAsFixed(2)}% '
//                                         '(${money(payment.gstAmount)})',
//                                       ),
//                                     ),
//                                     DataCell(
//                                       Text(
//                                         money(payment.grandTotal),
//                                         style: const TextStyle(
//                                           fontWeight: FontWeight.bold,
//                                         ),
//                                       ),
//                                     ),
//                                     DataCell(
//                                       Text(
//                                         money(payment.amount),
//                                         style: const TextStyle(
//                                           color: AppColors.success,
//                                           fontWeight: FontWeight.w600,
//                                         ),
//                                       ),
//                                     ),
//                                     DataCell(
//                                       Text(
//                                         money(payment.pendingBalance),
//                                         style: TextStyle(
//                                           color: payment.pendingBalance > 0
//                                               ? AppColors.warning
//                                               : AppColors.success,
//                                           fontWeight: FontWeight.bold,
//                                         ),
//                                       ),
//                                     ),
//                                     DataCell(_statusChip(payment)),
//                                     DataCell(_actionButtons(payment)),
//                                   ],
//                                 );
//                               }).toList(),
//                             ),
//                           ),
//                         ),
//                       ),
//                     ),
//                   );
//                 },
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   // ========================================================
//   // FILTER DROPDOWN
//   // ========================================================

//   Widget _filterDropdown({
//     required double width,
//     required String label,
//     required String value,
//     required List<String> items,
//     required ValueChanged<String?> onChanged,
//   }) {
//     return SizedBox(
//       width: width,
//       child: DropdownButtonFormField<String>(
//         value: value,
//         isExpanded: true,
//         decoration: InputDecoration(
//           labelText: label,
//           border: const OutlineInputBorder(),
//         ),
//         items: items.map((item) {
//           return DropdownMenuItem(
//             value: item,
//             child: Text(item, overflow: TextOverflow.ellipsis),
//           );
//         }).toList(),
//         onChanged: onChanged,
//       ),
//     );
//   }

//   // ========================================================
//   // STAT CARD
//   // ========================================================

//   Widget _statCard(
//     String title,
//     String value,
//     IconData icon,
//     Color color,
//     double width,
//   ) {
//     return SizedBox(
//       width: width,
//       child: Card(
//         margin: EdgeInsets.zero,
//         child: Padding(
//           padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
//           child: Row(
//             children: [
//               Container(
//                 padding: const EdgeInsets.all(9),
//                 decoration: BoxDecoration(
//                   color: color.withOpacity(.12),
//                   borderRadius: BorderRadius.circular(10),
//                 ),
//                 child: Icon(icon, color: color, size: 20),
//               ),
//               const SizedBox(width: 9),
//               Expanded(
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Text(
//                       title,
//                       style: const TextStyle(color: Colors.grey, fontSize: 11),
//                     ),
//                     const SizedBox(height: 4),
//                     Text(
//                       value,
//                       style: const TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.bold,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ),
//     );
//   }

//   // ========================================================
//   // STATUS CHIP
//   // ========================================================

//   Widget _statusChip(Payment payment) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
//       decoration: BoxDecoration(
//         color: payment.statusColor.withOpacity(.12),
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Text(
//         payment.paymentStatus,
//         style: TextStyle(
//           color: payment.statusColor,
//           fontWeight: FontWeight.w600,
//           fontSize: 12,
//         ),
//       ),
//     );
//   }

//   // ========================================================
//   // ACTION BUTTONS
//   // ========================================================

//   Widget _actionButtons(Payment payment) {
//     return Row(
//       mainAxisSize: MainAxisSize.min,
//       children: [
//         IconButton(
//           tooltip: 'View Details',
//           icon: const Icon(
//             Icons.visibility_outlined,
//             color: AppColors.primaryBlue,
//           ),
//           onPressed: () => viewPayment(payment),
//         ),
//         IconButton(
//           tooltip: 'Edit',
//           icon: const Icon(Icons.edit_outlined, color: AppColors.warning),
//           onPressed: () => editPayment(payment),
//         ),
//         IconButton(
//           tooltip: 'Print',
//           icon: const Icon(Icons.print_outlined, color: AppColors.success),
//           onPressed: () => printReceipt(payment),
//         ),
//         IconButton(
//           tooltip: 'Delete',
//           icon: const Icon(Icons.delete_outline, color: AppColors.error),
//           onPressed: () => deletePayment(payment),
//         ),
//       ],
//     );
//   }

//   // ========================================================
//   // MOBILE PAYMENT CARD
//   // ========================================================

//   Widget _paymentCard(Payment payment) {
//     return Card(
//       margin: const EdgeInsets.only(bottom: 12),
//       child: Padding(
//         padding: const EdgeInsets.all(14),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             Row(
//               children: [
//                 Expanded(
//                   child: Text(
//                     payment.receiptNumber,
//                     style: const TextStyle(fontWeight: FontWeight.bold),
//                   ),
//                 ),
//                 _statusChip(payment),
//               ],
//             ),
//             const SizedBox(height: 8),
//             Text(
//               payment.customer,
//               style: const TextStyle(fontWeight: FontWeight.w600),
//             ),
//             Text(
//               '${payment.invoiceNumber} • ${payment.branch}',
//               style: const TextStyle(color: Colors.grey),
//             ),
//             const Divider(height: 20),
//             Wrap(
//               spacing: 20,
//               runSpacing: 9,
//               children: [
//                 Text('Invoice Amount: ${money(payment.invoiceTotal)}'),
//                 Text('Additional Rent: ${money(payment.additionalRent)}'),
//                 Text(
//                   'GST: ${money(payment.gstAmount)} '
//                   '(${payment.gstPercent.toStringAsFixed(2)}%)',
//                 ),
//                 Text(
//                   'Grand Total: ${money(payment.grandTotal)}',
//                   style: const TextStyle(fontWeight: FontWeight.bold),
//                 ),
//                 Text('Amount Received: ${money(payment.amount)}'),
//                 Text('Method: ${payment.method}'),
//                 Text('Date: ${date(payment.paymentDate)}'),
//                 Text(
//                   'Balance Amount: ${money(payment.pendingBalance)}',
//                   style: TextStyle(
//                     color: payment.pendingBalance > 0
//                         ? AppColors.warning
//                         : AppColors.success,
//                     fontWeight: FontWeight.bold,
//                   ),
//                 ),
//               ],
//             ),
//             const SizedBox(height: 8),
//             Align(
//               alignment: Alignment.centerRight,
//               child: _actionButtons(payment),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }

// // ==========================================================
// // PAYMENT DETAILS - FULL SCREEN
// // ==========================================================

// class PaymentDetailsScreen extends StatelessWidget {
//   final Payment payment;

//   const PaymentDetailsScreen({super.key, required this.payment});

//   String money(double amount) => '₹${amount.toStringAsFixed(2)}';

//   String date(DateTime value) =>
//       '${value.day.toString().padLeft(2, '0')}/'
//       '${value.month.toString().padLeft(2, '0')}/'
//       '${value.year}';

//   @override
//   Widget build(BuildContext context) {
//     final width = MediaQuery.of(context).size.width;

//     return Scaffold(
//       backgroundColor: const Color(0xFFF7F8FA),
//       appBar: AppBar(
//         backgroundColor: AppColors.primaryBlue,
//         foregroundColor: Colors.white,
//         elevation: 0,
//         surfaceTintColor: Colors.transparent,
//         iconTheme: const IconThemeData(color: Colors.white),
//         title: const Text(
//           'Payment Details',
//           style: TextStyle(
//             color: Colors.white,
//             fontSize: 22,
//             fontWeight: FontWeight.w500,
//           ),
//         ),
//         actions: [
//           Padding(
//             padding: const EdgeInsets.only(right: 16),
//             child: Center(
//               child: Text(
//                 payment.receiptNumber,
//                 style: const TextStyle(
//                   color: Colors.white,
//                   fontWeight: FontWeight.w600,
//                 ),
//               ),
//             ),
//           ),
//         ],
//       ),

//       body: SingleChildScrollView(
//         padding: EdgeInsets.symmetric(
//           horizontal: width < 600 ? 16 : 32,
//           vertical: 24,
//         ),
//         child: Center(
//           child: ConstrainedBox(
//             constraints: const BoxConstraints(maxWidth: 850),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 // HEADER CARD

//                 Card(
//                   elevation: 1,
//                   color: Colors.white,
//                   shape: RoundedRectangleBorder(
//                     borderRadius: BorderRadius.circular(15),
//                   ),
//                   child: Padding(
//                     padding: const EdgeInsets.all(22),
//                     child: Row(
//                       children: [
//                         CircleAvatar(
//                           radius: 30,
//                           backgroundColor: AppColors.caramel.withOpacity(0.15),
//                           child: const Icon(
//                             Icons.receipt_long,
//                             color: AppColors.woodBrown,
//                             size: 30,
//                           ),
//                         ),
//                         const SizedBox(width: 16),
//                         Expanded(
//                           child: Column(
//                             crossAxisAlignment: CrossAxisAlignment.start,
//                             children: [
//                               Text(
//                                 payment.customer,
//                                 style: const TextStyle(
//                                   fontSize: 21,
//                                   fontWeight: FontWeight.bold,
//                                 ),
//                               ),
//                               const SizedBox(height: 5),
//                               Text(
//                                 payment.receiptNumber,
//                                 style: const TextStyle(
//                                   color: Colors.grey,
//                                   fontSize: 13,
//                                 ),
//                               ),
//                             ],
//                           ),
//                         ),
//                         if (width >= 450) _statusBadge(),
//                       ],
//                     ),
//                   ),
//                 ),

//                 const SizedBox(height: 12),

//                 if (width < 450)
//                   Row(
//                     children: [
//                       _statusBadge(),
//                       const SizedBox(width: 8),
//                       _methodBadge(),
//                     ],
//                   )
//                 else
//                   Align(alignment: Alignment.centerLeft, child: _methodBadge()),

//                 const SizedBox(height: 24),

//                 // RECEIPT HEADING
//                 Center(
//                   child: Column(
//                     children: [
//                       const Text(
//                         'VALARMATHI INDUSTRIES',
//                         style: TextStyle(
//                           color: AppColors.primaryBlue,
//                           fontSize: 20,
//                           fontWeight: FontWeight.bold,
//                         ),
//                       ),
//                       const SizedBox(height: 5),
//                       const Text(
//                         'PAYMENT RECEIPT',
//                         style: TextStyle(
//                           color: Colors.grey,
//                           letterSpacing: 2,
//                           fontSize: 12,
//                         ),
//                       ),
//                       const SizedBox(height: 12),
//                       Container(
//                         width: 70,
//                         height: 3,
//                         decoration: BoxDecoration(
//                           color: AppColors.brandGreen,
//                           borderRadius: BorderRadius.circular(10),
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),

//                 const SizedBox(height: 25),

//                 // CUSTOMER INFORMATION
//                 _detailsCard(
//                   title: 'Customer Information',
//                   icon: Icons.person_outline,
//                   children: [
//                     _detailRow('Customer Name', payment.customer),
//                     _detailRow('Invoice Number', payment.invoiceNumber),
//                     _detailRow('Branch', payment.branch),
//                   ],
//                 ),

//                 const SizedBox(height: 18),

//                 // PAYMENT INFORMATION
//                 _detailsCard(
//                   title: 'Payment Information',
//                   icon: Icons.payments_outlined,
//                   children: [
//                     _detailRow('Receipt Number', payment.receiptNumber),
//                     _detailRow('Payment Date', date(payment.paymentDate)),
//                     _detailRow('Payment Method', payment.method),
//                     _detailRow(
//                       'Reference Number',
//                       payment.referenceNumber.isEmpty
//                           ? '-'
//                           : payment.referenceNumber,
//                     ),
//                   ],
//                 ),

//                 const SizedBox(height: 18),

//                 // AMOUNT SUMMARY
//                 _detailsCard(
//                   title: 'Amount Summary',
//                   icon: Icons.account_balance_wallet_outlined,
//                   children: [
//                     _detailRow('Invoice Amount', money(payment.invoiceTotal)),
//                     _detailRow(
//                       'Additional Rent',
//                       money(payment.additionalRent),
//                     ),
//                     _detailRow('Taxable Amount', money(payment.taxableAmount)),
//                     _detailRow(
//                       'GST (${payment.gstPercent.toStringAsFixed(2)}%)',
//                       money(payment.gstAmount),
//                     ),
//                     const Divider(height: 24),
//                     _detailRow(
//                       'Grand Total',
//                       money(payment.grandTotal),
//                       bold: true,
//                     ),
//                     _detailRow(
//                       'Amount Received',
//                       money(payment.totalPaid),
//                       valueColor: AppColors.success,
//                     ),
//                     const Divider(height: 24),
//                     _detailRow(
//                       'Balance Amount',
//                       money(payment.pendingBalance),
//                       valueColor: payment.pendingBalance > 0
//                           ? AppColors.warning
//                           : AppColors.success,
//                       bold: true,
//                     ),
//                   ],
//                 ),

//                 // ADDITIONAL NOTES
//                 if (payment.notes.isNotEmpty) ...[
//                   const SizedBox(height: 18),
//                   _detailsCard(
//                     title: 'Additional Notes',
//                     icon: Icons.notes,
//                     children: [
//                       Text(
//                         payment.notes,
//                         style: const TextStyle(
//                           fontSize: 14,
//                           color: Colors.black87,
//                         ),
//                       ),
//                     ],
//                   ),
//                 ],

//                 const SizedBox(height: 28),

//                 // BACK BUTTON
//                 Center(
//                   child: SizedBox(
//                     height: 46,
//                     child: FilledButton.icon(
//                       onPressed: () => Navigator.pop(context),
//                       icon: const Icon(Icons.arrow_back, size: 18),
//                       label: const Text('Back to Payments'),
//                       style: FilledButton.styleFrom(
//                         backgroundColor: AppColors.brandGreen,
//                         padding: const EdgeInsets.symmetric(
//                           horizontal: 28,
//                           vertical: 12,
//                         ),
//                         shape: RoundedRectangleBorder(
//                           borderRadius: BorderRadius.circular(9),
//                         ),
//                       ),
//                     ),
//                   ),
//                 ),

//                 const SizedBox(height: 20),
//               ],
//             ),
//           ),
//         ),
//       ),
//     );
//   }

//   // ========================================================
//   // STATUS BADGE
//   // ========================================================

//   Widget _statusBadge() {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
//       decoration: BoxDecoration(
//         color: payment.statusColor.withOpacity(0.12),
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Text(
//         payment.paymentStatus,
//         style: TextStyle(
//           color: payment.statusColor,
//           fontWeight: FontWeight.w600,
//           fontSize: 12,
//         ),
//       ),
//     );
//   }

//   // ========================================================
//   // METHOD BADGE
//   // ========================================================

//   Widget _methodBadge() {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
//       decoration: BoxDecoration(
//         color: AppColors.primaryBlue.withOpacity(0.10),
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Text(
//         payment.method,
//         style: const TextStyle(
//           color: AppColors.primaryBlue,
//           fontWeight: FontWeight.w600,
//           fontSize: 12,
//         ),
//       ),
//     );
//   }

//   // ========================================================
//   // DETAILS CARD
//   // ========================================================

//   Widget _detailsCard({
//     required String title,
//     required IconData icon,
//     required List<Widget> children,
//   }) {
//     return Container(
//       width: double.infinity,
//       padding: const EdgeInsets.all(20),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(14),
//         border: Border.all(color: Colors.grey.shade200),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               Icon(icon, color: AppColors.primaryBlue, size: 21),
//               const SizedBox(width: 10),
//               Text(
//                 title,
//                 style: const TextStyle(
//                   color: AppColors.primaryBlue,
//                   fontSize: 16,
//                   fontWeight: FontWeight.bold,
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 18),
//           ...children,
//         ],
//       ),
//     );
//   }

//   // ========================================================
//   // DETAIL ROW
//   // ========================================================

//   Widget _detailRow(
//     String label,
//     String value, {
//     Color? valueColor,
//     bool bold = false,
//   }) {
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 14),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Expanded(
//             child: Text(
//               label,
//               style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
//             ),
//           ),
//           const SizedBox(width: 15),
//           Flexible(
//             child: Text(
//               value,
//               textAlign: TextAlign.right,
//               style: TextStyle(
//                 color: valueColor ?? Colors.black87,
//                 fontWeight: bold ? FontWeight.bold : FontWeight.w600,
//                 fontSize: 13,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }


import 'package:flutter/material.dart';
import 'package:valarmathi_industries/services/payments/payments_api_services.dart';

import 'record_payment_screen.dart';
import '../../core/theme/app_colors.dart';

// ==========================================================
// PAYMENT MODEL
// ==========================================================

class Payment {
  int id;
  int businessAccountId;
  int partyId;
  int invoiceId;
  String receiptNumber;
  String customer;
  String invoiceNumber;
  String partyType;
  String businessAccount;
  DateTime paymentDate;
  String method;
  double amount;
  double invoiceTotal;
  double additionalRent;
  double gstAmountValue;
  double invoiceGrandTotal;
  double paidAmount;
  double gstPercent;
  String referenceNumber;
  String notes;

  Payment({
    this.id = 0,
    this.businessAccountId = 0,
    this.partyId = 0,
    this.invoiceId = 0,
    required this.receiptNumber,
    required this.customer,
    this.partyType = '',
    required this.invoiceNumber,
    required this.businessAccount,
    required this.paymentDate,
    required this.method,
    required this.amount,
    this.invoiceTotal = 0,
    this.additionalRent = 0,
    this.gstAmountValue = 0,
    this.invoiceGrandTotal = 0,
    this.paidAmount = 0,
    this.gstPercent = 0,
    this.referenceNumber = '',
    this.notes = '',
  });

  double get taxableAmount => invoiceTotal + additionalRent;

  double get gstAmount => gstAmountValue;

  double get grandTotal =>
      invoiceGrandTotal > 0 ? invoiceGrandTotal : taxableAmount + gstAmount;

  double get totalPaid => amount;

  double get pendingBalance =>
      (grandTotal - paidAmount).clamp(0, double.infinity).toDouble();

  String get partyTypeLabel {
    switch (partyType.toLowerCase()) {
      case 'customer':
        return 'Customer';
      case 'dealer':
        return 'Dealer';
      default:
        return partyType.isEmpty ? '-' : partyType;
    }
  }

  String get paymentStatus {
    if (pendingBalance <= 0) return 'Paid';
    if (paidAmount <= 0) return 'Pending';
    return 'Partially Paid';
  }

  Color get statusColor {
    switch (paymentStatus) {
      case 'Paid':
        return AppColors.success;
      case 'Partially Paid':
        return AppColors.warning;
      default:
        return AppColors.error;
    }
  }
}

// ==========================================================
// PAYMENTS SCREEN
// ==========================================================

class PaymentsScreen extends StatefulWidget {
  const PaymentsScreen({super.key});

  @override
  State<PaymentsScreen> createState() => _PaymentsScreenState();
}

class _PaymentsScreenState extends State<PaymentsScreen> {
  final searchController = TextEditingController();
  final paymentsVerticalController = ScrollController();
  final paymentsHorizontalController = ScrollController();

  String selectedMethod = 'All';
  String selectedMonth = 'All Months';
  String selectedBusinessAccount = 'All Business Accounts';
  String selectedType = 'All';

  final List<String> methods = [
    'All',
    'Cash',
    'UPI',
    'Bank Transfer',
    'Cheque',
    'Card',
  ];

  final List<String> months = [
    'All Months',
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  final List<String> businessAccounts = [
    'All Business Accounts',
    'Valarmathi Industries',
    'Sri Valarmathi Industries',
    'Sri Valarmathi Furnitures and Appliances',
  ];

  final List<String> types = ['All', 'Invoice'];

  final List<Payment> payments = [];
  final List<DashboardInvoice> dashboardInvoices = [];
  

  @override
  void initState() {
    super.initState();
    _loadPayments();
    _loadDashboardInvoices();
  }

  int? _getSelectedBusinessAccountId() {
    switch (selectedBusinessAccount) {
      case 'Valarmathi Industries':
        return 1;
      case 'Sri Valarmathi Industries':
        return 2;
      case 'Sri Valarmathi Furnitures and Appliances':
        return 3;
      default:
        return null;
    }
  }

  double _toDouble(dynamic value) {
    if (value == null) return 0;
    return double.tryParse(value.toString()) ?? 0;
  }

  Future<void> _loadPayments() async {
    try {
      final data = await PaymentsApiService.instance.getPayments(
        businessAccountId: _getSelectedBusinessAccountId(),
        search: searchController.text.trim(),
      );

      final loadedPayments = data.map((item) {
        final gst =
            _toDouble(item['cgstAmount']) +
            _toDouble(item['sgstAmount']) +
            _toDouble(item['igstAmount']);

        return Payment(
          id: int.tryParse(item['id'].toString()) ?? 0,
          businessAccountId:
              int.tryParse(item['businessAccountId']?.toString() ?? '') ?? 0,
          partyId: int.tryParse(item['partyId']?.toString() ?? '') ?? 0,
          invoiceId: int.tryParse(item['invoiceId']?.toString() ?? '') ?? 0,
          receiptNumber: item['receiptNo']?.toString() ?? '',
          customer: item['customerName']?.toString() ?? '',
          partyType: item['partyType']?.toString() ?? '',
          invoiceNumber: item['invoiceNo']?.toString() ?? '',
          businessAccount: (item['account'] ?? item['businessAccount'] ?? '')
              .toString(),
          paymentDate:
              DateTime.tryParse(item['paymentDate']?.toString() ?? '') ??
              DateTime.now(),
          method: item['method']?.toString() ?? '',
          amount: _toDouble(item['amount']),
          invoiceTotal: _toDouble(item['invoiceSubtotal']),
          additionalRent: _toDouble(item['additionalRent']),
          gstAmountValue: gst,
          invoiceGrandTotal: _toDouble(item['invoiceTotal']),
          paidAmount: _toDouble(item['paidAmount']),
          referenceNumber: item['referenceNo']?.toString() ?? '',
          notes: item['notes']?.toString() ?? '',
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        payments
          ..clear()
          ..addAll(loadedPayments);
      });
    } catch (e) {
      if (!mounted) return;
      showMessage('Unable to load payments: $e');
    }
  }

  // ========================================================
  // LOAD ALL ISSUED INVOICES FOR DASHBOARD
  // ========================================================

  Future<void> _loadDashboardInvoices() async {
    try {
      final data = await PaymentsApiService.instance.getDashboardInvoices(
        businessAccountId: _getSelectedBusinessAccountId(),
        search: searchController.text.trim(),
      );

      final loadedInvoices = data.map((item) {
        final gst =
            _toDouble(item['cgstAmount']) +
            _toDouble(item['sgstAmount']) +
            _toDouble(item['igstAmount']);

        return DashboardInvoice(
          id: int.tryParse(item['invoiceId']?.toString() ?? '') ?? 0,
          businessAccountId:
              int.tryParse(item['businessAccountId']?.toString() ?? '') ?? 0,
          partyId: int.tryParse(item['partyId']?.toString() ?? '') ?? 0,
          invoiceNumber: item['invoiceNo']?.toString() ?? '',
          customer: item['customerName']?.toString() ?? '',
          businessAccount: item['businessAccount']?.toString() ?? '',
          invoiceDate:
              DateTime.tryParse(item['invoiceDate']?.toString() ?? '') ??
              DateTime.now(),
          subtotal: _toDouble(item['subtotal']),
          additionalRent: _toDouble(item['additionalRent']),
          gstAmount: gst,
          grandTotal: _toDouble(item['grandTotal']),
          advanceAdjusted: _toDouble(item['advanceAdjusted']),
          paidAmount: _toDouble(item['paidAmount']),
          balance: _toDouble(item['balance']),
        );
      }).toList();

      if (!mounted) return;

      setState(() {
        dashboardInvoices
          ..clear()
          ..addAll(loadedInvoices);
      });
    } catch (e) {
      if (!mounted) return;
      showMessage('Unable to load invoices: $e');
    }
  }

   // ========================================================
  // COMMON HELPERS
  // ========================================================

  String money(double amount) => '₹${amount.toStringAsFixed(2)}';

  String date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/'
      '${value.year}';

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Map<String, dynamic> paymentToMap(Payment payment) {
    return {
      'id': payment.id,
      'businessAccountId': payment.businessAccountId,
      'partyId': payment.partyId,
      'invoiceId': payment.invoiceId,
      'customer': payment.customer,
      'invoiceNumber': payment.invoiceNumber,
      'businessAccount': payment.businessAccount,
      'paymentDate': payment.paymentDate,
      'method': payment.method,
      'amount': payment.amount,
      'invoiceTotal': payment.invoiceTotal,
      'additionalRent': payment.additionalRent,
      'gstPercent': payment.gstPercent,
      'gstAmount': payment.gstAmount,
      'grandTotal': payment.grandTotal,
      'referenceNumber': payment.referenceNumber,
      'notes': payment.notes,
    };
  }

  // ========================================================
  // RECEIPT NUMBER
  // ========================================================

  String generateReceiptNumber() {
    final nextNumber = payments.length + 1;
    return 'PAY-${DateTime.now().year}-'
        '${nextNumber.toString().padLeft(3, '0')}';
  }

  void renumberReceipts() {
    for (int i = 0; i < payments.length; i++) {
      payments[i].receiptNumber =
          'PAY-${DateTime.now().year}-${(i + 1).toString().padLeft(3, '0')}';
    }
  }

  // ========================================================
  // ADD PAYMENT
  // ========================================================

  Future<void> addPayment() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RecordPaymentScreen()),
    );

    if (!mounted || result == null) return;

    await _loadPayments();
    await _loadDashboardInvoices();

    if (!mounted) return;

    showMessage('Payment saved successfully');
  }

  // / ========================================================
  // VIEW PAYMENT - FULL SCREEN
  // ========================================================

  Future<void> viewPayment(Payment payment) async {
    try {
      final data = await PaymentsApiService.instance.getPaymentById(
        paymentId: payment.id,
        businessAccountId: payment.businessAccountId,
      );

      if (!mounted) return;

      final gst =
          _toDouble(data['cgstAmount']) +
          _toDouble(data['sgstAmount']) +
          _toDouble(data['igstAmount']);

      final freshPayment = Payment(
        id: int.tryParse(data['id'].toString()) ?? payment.id,
        businessAccountId:
            int.tryParse(data['businessAccountId']?.toString() ?? '') ??
            payment.businessAccountId,
        receiptNumber: data['receiptNo']?.toString() ?? '',
        customer: data['customerName']?.toString() ?? '',
        partyType: data['partyType']?.toString() ?? '',
        invoiceNumber: data['invoiceNo']?.toString() ?? '',
        businessAccount: data['account']?.toString() ?? '',
        paymentDate:
            DateTime.tryParse(data['paymentDate']?.toString() ?? '') ??
            DateTime.now(),
        method: data['method']?.toString() ?? '',
        amount: _toDouble(data['amount']),
        invoiceTotal: _toDouble(data['invoiceSubtotal']),
        additionalRent: _toDouble(data['additionalRent']),
        gstAmountValue: gst,
        invoiceGrandTotal: _toDouble(data['invoiceTotal']),
        paidAmount: _toDouble(data['paidAmount']),
        referenceNumber: data['referenceNo']?.toString() ?? '',
        notes: data['notes']?.toString() ?? '',
      );

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => PaymentDetailsScreen(payment: freshPayment),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      showMessage('Unable to load payment details: $e');
    }
  }

  // ========================================================
  // EDIT PAYMENT
  // ========================================================

  Future<void> editPayment(Payment payment) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => RecordPaymentScreen(
          initialData: paymentToMap(payment),
          readOnly: false,
        ),
      ),
    );

    if (!mounted || result == null || result is! Map) return;

    await _loadPayments();
    await _loadDashboardInvoices();

    if (!mounted) return;

    showMessage('Payment updated successfully');
  }

  // ========================================================
  // DELETE PAYMENT
  // ========================================================

  Future<void> deletePayment(Payment payment) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: const Row(
            children: [
              Icon(Icons.delete_outline, color: AppColors.error),
              SizedBox(width: 10),
              Text('Delete Payment'),
            ],
          ),
          content: Text(
            'Are you sure you want to delete receipt '
            '${payment.receiptNumber}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (confirm != true || !mounted) return;

    try {
      await PaymentsApiService.instance.deletePayment(
        paymentId: payment.id,
        businessAccountId: payment.businessAccountId,
      );

      if (!mounted) return;

      await _loadPayments();
      await _loadDashboardInvoices();

      if (!mounted) return;

      showMessage('Payment deleted successfully');
    } catch (e) {
      if (!mounted) return;
      showMessage('Failed to delete payment: $e');
    }
  }
  // ========================================================
  // FILTERED PAYMENTS
  // ========================================================

  List<Payment> get filteredPayments {
    final query = searchController.text.trim().toLowerCase();

    return payments.where((payment) {
      final matchesSearch =
          payment.receiptNumber.toLowerCase().contains(query) ||
          payment.customer.toLowerCase().contains(query) ||
          payment.invoiceNumber.toLowerCase().contains(query) ||
          payment.referenceNumber.toLowerCase().contains(query);

      final matchesMethod =
          selectedMethod == 'All' || payment.method == selectedMethod;

      final monthName = months[payment.paymentDate.month];

      final matchesMonth =
          selectedMonth == 'All Months' || monthName == selectedMonth;

      final matchesBusinessAccount =
          selectedBusinessAccount == 'All Business Accounts' ||
          payment.businessAccount == selectedBusinessAccount;
      return matchesSearch &&
          matchesMethod &&
          matchesMonth &&
          matchesBusinessAccount;
    }).toList();
  }

  // ========================================================
  // FILTERED DASHBOARD INVOICES
  // ========================================================

  List<DashboardInvoice> get filteredDashboardInvoices {
    final query = searchController.text.trim().toLowerCase();

    return dashboardInvoices.where((invoice) {
      final matchesSearch =
          invoice.invoiceNumber.toLowerCase().contains(query) ||
          invoice.customer.toLowerCase().contains(query);

      final matchesMonth =
          selectedMonth == 'All Months' ||
          months[invoice.invoiceDate.month] == selectedMonth;

      final matchesBusinessAccount =
          selectedBusinessAccount == 'All Business Accounts' ||
          invoice.businessAccount == selectedBusinessAccount;

      return matchesSearch && matchesMonth && matchesBusinessAccount;
    }).toList();
  }

  // ========================================================
  // DASHBOARD TOTALS
  // ========================================================

  double get totalInvoiceAmount =>
      payments.fold(0, (sum, payment) => sum + payment.grandTotal);

  double get totalReceived =>
      payments.fold(0, (sum, payment) => sum + payment.totalPaid);

  double get totalBalance =>
      payments.fold(0, (sum, payment) => sum + payment.pendingBalance);

  // ========================================================
  // INVOICE DASHBOARD TOTALS
  // ========================================================

  double get totalDashboardInvoiceAmount => filteredDashboardInvoices.fold(
    0,
    (sum, invoice) => sum + invoice.grandTotal,
  );

  double get totalDashboardInvoicePaid => filteredDashboardInvoices.fold(
    0,
    (sum, invoice) => sum + invoice.paidAmount,
  );

  double get totalDashboardInvoiceBalance => filteredDashboardInvoices.fold(
    0,
    (sum, invoice) => sum + invoice.balance,
  );

  // ========================================================
  // DISPOSE
  // ========================================================

  @override
  void dispose() {
    searchController.dispose();
    paymentsVerticalController.dispose();
    paymentsHorizontalController.dispose();
    super.dispose();
  }

  // ========================================================
  // BUILD
  // ========================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;
    final horizontalPadding = width < 600
        ? 12.0
        : width < 1050
        ? 16.0
        : 24.0;
    final statSpacing = width < 1050 ? 10.0 : 20.0;
    final columns = width >= 1050 ? 4 : 2;
    final statWidth =
        (width - horizontalPadding * 2 - statSpacing * (columns - 1)) / columns;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(horizontalPadding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isMobile) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Payments',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Track customer payments, receipts and payment methods',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: addPayment,
                      icon: const Icon(Icons.add, color: Colors.white),
                      label: const Text('Record Payment'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.brandGreen,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payments',
                          style: theme.textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          'Track customer payments, receipts and payment methods',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: addPayment,
                    icon: const Icon(Icons.add, color: Colors.white),
                    label: const Text('Record Payment'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.brandGreen,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 18),

            Wrap(
              spacing: statSpacing,
              runSpacing: 10,
              children: selectedType == 'Invoice'
                  ? [
                      _statCard(
                        'Total Invoices',
                        '${filteredDashboardInvoices.length}',
                        Icons.receipt_long,
                        AppColors.primaryBlue,
                        statWidth,
                      ),
                      _statCard(
                        'Grand Total Value',
                        money(totalDashboardInvoiceAmount),
                        Icons.receipt_outlined,
                        AppColors.primaryBlue,
                        statWidth,
                      ),
                      _statCard(
                        'Total Paid',
                        money(totalDashboardInvoicePaid),
                        Icons.check_circle_outline,
                        AppColors.success,
                        statWidth,
                      ),
                      _statCard(
                        'Total Balance',
                        money(totalDashboardInvoiceBalance),
                        Icons.account_balance_wallet_outlined,
                        AppColors.warning,
                        statWidth,
                      ),
                    ]
                  : [
                      _statCard(
                        'Total Payments',
                        '${payments.length}',
                        Icons.receipt_long,
                        AppColors.primaryBlue,
                        statWidth,
                      ),
                      _statCard(
                        'Grand Total Value',
                        money(totalInvoiceAmount),
                        Icons.receipt_outlined,
                        AppColors.primaryBlue,
                        statWidth,
                      ),
                      _statCard(
                        'Total Received',
                        money(totalReceived),
                        Icons.check_circle_outline,
                        AppColors.success,
                        statWidth,
                      ),
                      _statCard(
                        'Total Balance',
                        money(totalBalance),
                        Icons.account_balance_wallet_outlined,
                        AppColors.warning,
                        statWidth,
                      ),
                    ],
            ),

            const SizedBox(height: 18),

            LayoutBuilder(
              builder: (context, constraints) {
                final filterWidth = constraints.maxWidth;
                final mobile = filterWidth < 600;
                final tablet = filterWidth >= 600 && filterWidth < 900;
                final gap = 12.0;
                final halfWidth = (filterWidth - gap) / 2;

                final searchField = SizedBox(
                  width: mobile || tablet ? filterWidth : 300,
                  child: TextField(
                    controller: searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      prefixIcon: const Icon(Icons.search),
                      hintText: 'Search receipt, customer, invoice...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                );

                final methodFilter = _filterDropdown(
                  width: mobile
                      ? filterWidth
                      : tablet
                      ? halfWidth
                      : 180,
                  label: 'Payment Method',
                  value: selectedMethod,
                  items: methods,
                  onChanged: (value) {
                    setState(() => selectedMethod = value ?? 'All');
                  },
                );

                final monthFilter = _filterDropdown(
                  width: mobile
                      ? filterWidth
                      : tablet
                      ? halfWidth
                      : 160,
                  label: 'Month',
                  value: selectedMonth,
                  items: months,
                  onChanged: (value) {
                    setState(() {
                      selectedMonth = value ?? 'All Months';
                    });
                  },
                );

                final accountFilter = _filterDropdown(
                  width: mobile || tablet ? filterWidth : 190,
                  label: 'Business Account',
                  value: selectedBusinessAccount,
                  items: businessAccounts,
                  onChanged: (value) {
                    setState(() {
                      selectedBusinessAccount =
                          value ?? 'All Business Accounts';
                    });
                  },
                );

                final typeFilter = _filterDropdown(
                  width: mobile
                      ? filterWidth
                      : tablet
                      ? halfWidth
                      : 160,
                  label: 'Type',
                  value: selectedType,
                  items: types,
                  onChanged: (value) {
                    setState(() {
                      selectedType = value ?? 'All';
                    });

                    if (selectedType == 'All' || selectedType == 'Invoice') {
                      _loadDashboardInvoices();
                    }

                   
                    if (selectedType == 'All') {
                      _loadPayments();
                    }
                  },
                );

                if (mobile) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 12),
                      methodFilter,
                      const SizedBox(height: 12),
                      monthFilter,
                      const SizedBox(height: 12),
                      accountFilter,
                      const SizedBox(height: 12),
                      typeFilter,
                    ],
                  );
                }

                if (tablet) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      searchField,
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: methodFilter),
                          const SizedBox(width: 12),
                          Expanded(child: monthFilter),
                        ],
                      ),
                      const SizedBox(height: 12),
                      accountFilter,

                      const SizedBox(height: 12),
                      typeFilter,
                    ],
                  );
                }

                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    searchField,
                    methodFilter,
                    monthFilter,
                    accountFilter,
                    typeFilter,
                  ],
                );
              },
            ),

            const SizedBox(height: 16),

            LayoutBuilder(
              builder: (context, box) {
                final isNarrow = box.maxWidth < 850;

                // ========================================================
                // ALL VIEW - INVOICES  + PAYMENTS
                // ========================================================

                if (selectedType == 'All') {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // ==================================================
                      // 1. INVOICES TABLE
                      // ==================================================

                      const Text(
                        'Invoices',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),

                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: filteredDashboardInvoices.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child: Center(child: Text('No invoices found')),
                              )
                            : SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: DataTable(
                                  columnSpacing: 22,
                                  headingRowColor: WidgetStateProperty.all(
                                    AppColors.lightBlueBackground,
                                  ),
                                  columns: const [
                                    DataColumn(label: Text('Invoice No.')),
                                    DataColumn(label: Text('Customer')),
                                    DataColumn(label: Text('Business Account')),
                                    DataColumn(label: Text('Date')),
                                    DataColumn(label: Text('Invoice Amount')),
                                    DataColumn(label: Text('Additional Rent')),
                                    DataColumn(label: Text('GST')),
                                    DataColumn(label: Text('Grand Total')),
                                    DataColumn(label: Text('Paid Amount')),
                                    DataColumn(label: Text('Balance')),
                                    DataColumn(label: Text('Status')),
                                  ],
                                  rows: filteredDashboardInvoices.map((
                                    invoice,
                                  ) {
                                    final statusColor = invoice.balance <= 0
                                        ? AppColors.success
                                        : invoice.paidAmount > 0
                                        ? AppColors.warning
                                        : AppColors.error;

                                    return DataRow(
                                      cells: [
                                        DataCell(Text(invoice.invoiceNumber)),
                                        DataCell(Text(invoice.customer)),
                                        DataCell(Text(invoice.businessAccount)),
                                        DataCell(
                                          Text(date(invoice.invoiceDate)),
                                        ),
                                        DataCell(Text(money(invoice.subtotal))),
                                        DataCell(
                                          Text(money(invoice.additionalRent)),
                                        ),
                                        DataCell(
                                          Text(money(invoice.gstAmount)),
                                        ),
                                        DataCell(
                                          Text(
                                            money(invoice.grandTotal),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Text(money(invoice.paidAmount)),
                                        ),
                                        DataCell(
                                          Text(
                                            money(invoice.balance),
                                            style: TextStyle(
                                              color: statusColor,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            invoice.paymentStatus,
                                            style: TextStyle(
                                              color: statusColor,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  }).toList(),
                                ),
                              ),
                      ),

                      const SizedBox(height: 24),

                     
                      // ==================================================
                      // 2. RECORD PAYMENTS TABLE
                      // ==================================================
                      const Text(
                        'Record Payments',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 10),

                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: filteredPayments.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(20),
                                child: Center(child: Text('No payments found')),
                              )
                            : SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: DataTable(
                                  columnSpacing: 22,
                                  headingRowColor: WidgetStateProperty.all(
                                    AppColors.lightBlueBackground,
                                  ),
                                  columns: const [
                                    DataColumn(label: Text('S.No')),
                                    DataColumn(label: Text('Receipt No.')),
                                    DataColumn(label: Text('Customer')),
                                    DataColumn(label: Text('Invoice')),
                                    DataColumn(label: Text('Business Account')),
                                    DataColumn(label: Text('Date')),
                                    DataColumn(label: Text('Method')),
                                    DataColumn(label: Text('Invoice Amount')),
                                    DataColumn(label: Text('Additional Rent')),
                                    DataColumn(label: Text('GST')),
                                    DataColumn(label: Text('Grand Total')),
                                    DataColumn(label: Text('Amount Received')),
                                    DataColumn(label: Text('Balance')),
                                    DataColumn(label: Text('Status')),
                                    DataColumn(label: Text('Actions')),
                                  ],
                                  rows: filteredPayments.asMap().entries.map((
                                    entry,
                                  ) {
                                    final index = entry.key;
                                    final payment = entry.value;

                                    return DataRow(
                                      cells: [
                                        DataCell(Text('${index + 1}')),
                                        DataCell(Text(payment.receiptNumber)),
                                        DataCell(Text(payment.customer)),
                                        DataCell(Text(payment.invoiceNumber)),
                                        DataCell(Text(payment.businessAccount)),
                                        DataCell(
                                          Text(date(payment.paymentDate)),
                                        ),
                                        DataCell(Text(payment.method)),
                                        DataCell(
                                          Text(money(payment.invoiceTotal)),
                                        ),
                                        DataCell(
                                          Text(money(payment.additionalRent)),
                                        ),
                                        DataCell(
                                          Text(
                                            '${payment.gstPercent.toStringAsFixed(2)}% '
                                            '(${money(payment.gstAmount)})',
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            money(payment.grandTotal),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            money(payment.amount),
                                            style: const TextStyle(
                                              color: AppColors.success,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        DataCell(
                                          Text(
                                            money(payment.pendingBalance),
                                            style: TextStyle(
                                              color: payment.pendingBalance > 0
                                                  ? AppColors.warning
                                                  : AppColors.success,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        DataCell(_statusChip(payment)),
                                        DataCell(_actionButtons(payment)),
                                      ],
                                    );
                                  }).toList(),
                                ),
                              ),
                      ),
                    ],
                  );
                }

                // INVOICE VIEW
                if (selectedType == 'Invoice') {
                  if (filteredDashboardInvoices.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('No invoices found'),
                      ),
                    );
                  }

                  if (isNarrow) {
                    return Column(
                      children: filteredDashboardInvoices.map((invoice) {
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        invoice.invoiceNumber,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      invoice.paymentStatus,
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: invoice.balance <= 0
                                            ? AppColors.success
                                            : invoice.paidAmount > 0
                                            ? AppColors.warning
                                            : AppColors.error,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(),
                                Text('Customer: ${invoice.customer}'),
                                Text(
                                  'Business Account: ${invoice.businessAccount}',
                                ),
                                Text('Date: ${date(invoice.invoiceDate)}'),
                                Text(
                                  'Invoice Amount: ${money(invoice.subtotal)}',
                                ),
                                Text(
                                  'Additional Rent: ${money(invoice.additionalRent)}',
                                ),
                                Text('GST: ${money(invoice.gstAmount)}'),
                                Text(
                                  'Grand Total: ${money(invoice.grandTotal)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text('Paid: ${money(invoice.paidAmount)}'),
                                Text(
                                  'Balance: ${money(invoice.balance)}',
                                  style: TextStyle(
                                    color: invoice.balance > 0
                                        ? AppColors.warning
                                        : AppColors.success,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  }

                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: DataTable(
                        columnSpacing: 22,
                        headingRowColor: WidgetStateProperty.all(
                          AppColors.lightBlueBackground,
                        ),
                        columns: const [
                          DataColumn(label: Text('Invoice No.')),
                          DataColumn(label: Text('Customer')),
                          DataColumn(label: Text('Business Account')),
                          DataColumn(label: Text('Date')),
                          DataColumn(label: Text('Invoice Amount')),
                          DataColumn(label: Text('Additional Rent')),
                          DataColumn(label: Text('GST')),
                          DataColumn(label: Text('Grand Total')),
                          DataColumn(label: Text('Paid Amount')),
                          DataColumn(label: Text('Balance')),
                          DataColumn(label: Text('Status')),
                        ],
                        rows: filteredDashboardInvoices.map((invoice) {
                          final statusColor = invoice.balance <= 0
                              ? AppColors.success
                              : invoice.paidAmount > 0
                              ? AppColors.warning
                              : AppColors.error;

                          return DataRow(
                            cells: [
                              DataCell(Text(invoice.invoiceNumber)),
                              DataCell(Text(invoice.customer)),
                              DataCell(Text(invoice.businessAccount)),
                              DataCell(Text(date(invoice.invoiceDate))),
                              DataCell(Text(money(invoice.subtotal))),
                              DataCell(Text(money(invoice.additionalRent))),
                              DataCell(Text(money(invoice.gstAmount))),
                              DataCell(
                                Text(
                                  money(invoice.grandTotal),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              DataCell(Text(money(invoice.paidAmount))),
                              DataCell(
                                Text(
                                  money(invoice.balance),
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  invoice.paymentStatus,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                    ),
                  );
                }

                // EXISTING PAYMENT VIEW
                if (isNarrow) {
                  if (filteredPayments.isEmpty) {
                    return const Center(child: Text('No payments found'));
                  }

                  return Column(
                    children: filteredPayments.map((payment) {
                      return _paymentCard(payment);
                    }).toList(),
                  );
                }

                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: Scrollbar(
                    controller: paymentsVerticalController,
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      controller: paymentsVerticalController,
                      child: Scrollbar(
                        controller: paymentsHorizontalController,
                        thumbVisibility: true,
                        notificationPredicate: (n) => n.depth == 1,
                        child: SingleChildScrollView(
                          controller: paymentsHorizontalController,
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            columnSpacing: 22,
                            headingRowColor: WidgetStateProperty.all(
                              AppColors.lightBlueBackground,
                            ),
                            columns: const [
                              DataColumn(label: Text('S.No')),
                              DataColumn(label: Text('Receipt No.')),
                              DataColumn(label: Text('Customer')),
                              DataColumn(label: Text('Invoice')),
                              DataColumn(label: Text('Business Account')),
                              DataColumn(label: Text('Date')),
                              DataColumn(label: Text('Method')),
                              DataColumn(label: Text('Invoice Amount')),
                              DataColumn(label: Text('Additional Rent')),
                              DataColumn(label: Text('GST')),
                              DataColumn(label: Text('Grand Total')),
                              DataColumn(label: Text('Amount Received')),
                              DataColumn(label: Text('Balance')),
                              DataColumn(label: Text('Status')),
                              DataColumn(label: Text('Actions')),
                            ],
                            rows: filteredPayments.asMap().entries.map((entry) {
                              final index = entry.key;
                              final payment = entry.value;

                              return DataRow(
                                cells: [
                                  DataCell(Text('${index + 1}')),
                                  DataCell(Text(payment.receiptNumber)),
                                  DataCell(Text(payment.customer)),
                                  DataCell(Text(payment.invoiceNumber)),
                                  DataCell(Text(payment.businessAccount)),
                                  DataCell(Text(date(payment.paymentDate))),
                                  DataCell(Text(payment.method)),
                                  DataCell(Text(money(payment.invoiceTotal))),
                                  DataCell(Text(money(payment.additionalRent))),
                                  DataCell(
                                    Text(
                                      '${payment.gstPercent.toStringAsFixed(2)}% '
                                      '(${money(payment.gstAmount)})',
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      money(payment.grandTotal),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      money(payment.amount),
                                      style: const TextStyle(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  DataCell(
                                    Text(
                                      money(payment.pendingBalance),
                                      style: TextStyle(
                                        color: payment.pendingBalance > 0
                                            ? AppColors.warning
                                            : AppColors.success,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                  DataCell(_statusChip(payment)),
                                  DataCell(_actionButtons(payment)),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  // ========================================================
  // FILTER DROPDOWN
  // ========================================================

  Widget _filterDropdown({
    required double width,
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return SizedBox(
      width: width,
      child: DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
        items: items.map((item) {
          return DropdownMenuItem(
            value: item,
            child: Text(item, overflow: TextOverflow.ellipsis),
          );
        }).toList(),
        onChanged: onChanged,
      ),
    );
  }

  // ========================================================
  // STAT CARD
  // ========================================================

  Widget _statCard(
    String title,
    String value,
    IconData icon,
    Color color,
    double width,
  ) {
    return SizedBox(
      width: width,
      child: Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 13),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: color.withOpacity(.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: Colors.grey, fontSize: 11),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========================================================
  // STATUS CHIP
  // ========================================================

  Widget _statusChip(Payment payment) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: payment.statusColor.withOpacity(.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        payment.paymentStatus,
        style: TextStyle(
          color: payment.statusColor,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  // ========================================================
  // ACTION BUTTONS
  // ========================================================

  Widget _actionButtons(Payment payment) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: 'View Details',
          icon: const Icon(
            Icons.visibility_outlined,
            color: AppColors.primaryBlue,
          ),
          onPressed: () => viewPayment(payment),
        ),
        IconButton(
          tooltip: 'Edit',
          icon: const Icon(Icons.edit_outlined, color: AppColors.warning),
          onPressed: () => editPayment(payment),
        ),

        IconButton(
          tooltip: 'Delete',
          icon: const Icon(Icons.delete_outline, color: AppColors.error),
          onPressed: () => deletePayment(payment),
        ),
      ],
    );
  }
  // ========================================================
  // MOBILE PAYMENT CARD
  // ========================================================

  Widget _paymentCard(Payment payment) {
    Widget detailItem(
      String label,
      String value, {
      Color? valueColor,
      bool bold = false,
    }) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 11),
            ),
            const SizedBox(height: 5),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: valueColor ?? Colors.black87,
                fontSize: 13,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 1,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.withOpacity(.15)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.primaryBlue,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    payment.receiptNumber,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _statusChip(payment),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              payment.customer,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),

            const SizedBox(height: 4),
            
            const SizedBox(height: 5),
            Text(
              '${payment.invoiceNumber} • ${payment.businessAccount}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: Colors.grey,
                ),
                const SizedBox(width: 5),
                Text(
                  date(payment.paymentDate),
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(width: 14),
                const Icon(
                  Icons.payments_outlined,
                  size: 14,
                  color: Colors.grey,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    payment.method,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ),
              ],
            ),
            const Divider(height: 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: itemWidth,
                      child: detailItem(
                        'Invoice Amount',
                        money(payment.invoiceTotal),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: detailItem(
                        'Additional Rent',
                        money(payment.additionalRent),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: detailItem(
                        'GST (${payment.gstPercent.toStringAsFixed(2)}%)',
                        money(payment.gstAmount),
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: detailItem(
                        'Grand Total',
                        money(payment.grandTotal),
                        bold: true,
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: detailItem(
                        'Amount Received',
                        money(payment.amount),
                        valueColor: AppColors.success,
                        bold: true,
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: detailItem(
                        'Balance Amount',
                        money(payment.pendingBalance),
                        valueColor: payment.pendingBalance > 0
                            ? AppColors.warning
                            : AppColors.success,
                        bold: true,
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 8),
            const Divider(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: _actionButtons(payment),
            ),
          ],
        ),
      ),
    );
  }
}

// ==========================================================
// INVOICE MODEL - PAYMENTS DASHBOARD
// ==========================================================

class DashboardInvoice {
  final int id;
  final int businessAccountId;
  final int partyId;
  final String invoiceNumber;
  final String customer;
  final String businessAccount;
  final DateTime invoiceDate;
  final double subtotal;
  final double additionalRent;
  final double gstAmount;
  final double grandTotal;
  final double advanceAdjusted;
  final double paidAmount;
  final double balance;

  DashboardInvoice({
    required this.id,
    required this.businessAccountId,
    required this.partyId,
    required this.invoiceNumber,
    required this.customer,
    required this.businessAccount,
    required this.invoiceDate,
    required this.subtotal,
    required this.additionalRent,
    required this.gstAmount,
    required this.grandTotal,
    required this.advanceAdjusted,
    required this.paidAmount,
    required this.balance,
  });

  String get paymentStatus {
    if (balance <= 0) return 'Paid';
    if (paidAmount <= 0) return 'Pending';
    return 'Partially Paid';
  }
}

// ==========================================================
// PAYMENT DETAILS - FULL SCREEN
// ==========================================================

class PaymentDetailsScreen extends StatelessWidget {
  final Payment payment;

  const PaymentDetailsScreen({super.key, required this.payment});

  String money(double amount) => '₹${amount.toStringAsFixed(2)}';

  String date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/'
      '${value.year}';

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    return Scaffold(
      backgroundColor: const Color(0xFFF7F8FA),
      appBar: AppBar(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Payment Details',
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                payment.receiptNumber,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),

      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(
          horizontal: width < 600 ? 16 : 32,
          vertical: 24,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 850),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // HEADER CARD

                Card(
                  elevation: 1,
                  color: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: AppColors.caramel.withOpacity(0.15),
                          child: const Icon(
                            Icons.receipt_long,
                            color: AppColors.woodBrown,
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                payment.customer,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                payment.receiptNumber,
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (width >= 450) _statusBadge(),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                if (width < 450)
                  Row(
                    children: [
                      _statusBadge(),
                      const SizedBox(width: 8),
                      _methodBadge(),
                    ],
                  )
                else
                  Align(alignment: Alignment.centerLeft, child: _methodBadge()),

                const SizedBox(height: 24),

                // RECEIPT HEADING
                Center(
                  child: Column(
                    children: [
                      const Text(
                        'VALARMATHI INDUSTRIES',
                        style: TextStyle(
                          color: AppColors.primaryBlue,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'PAYMENT RECEIPT',
                        style: TextStyle(
                          color: Colors.grey,
                          letterSpacing: 2,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Container(
                        width: 70,
                        height: 3,
                        decoration: BoxDecoration(
                          color: AppColors.brandGreen,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 25),

                // CUSTOMER INFORMATION
                _detailsCard(
                  title: 'Customer Information',
                  icon: Icons.person_outline,
                  children: [
                    _detailRow('Customer Name', payment.customer),
                    _detailRow('Type', payment.partyTypeLabel),
                    _detailRow('Invoice Number', payment.invoiceNumber),
                    _detailRow('Business Account', payment.businessAccount),
                  ],
                ),

                const SizedBox(height: 18),

                // PAYMENT INFORMATION
                _detailsCard(
                  title: 'Payment Information',
                  icon: Icons.payments_outlined,
                  children: [
                    _detailRow('Receipt Number', payment.receiptNumber),
                    _detailRow('Payment Date', date(payment.paymentDate)),
                    _detailRow('Payment Method', payment.method),
                    _detailRow(
                      'Reference Number',
                      payment.referenceNumber.isEmpty
                          ? '-'
                          : payment.referenceNumber,
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // AMOUNT SUMMARY
                _detailsCard(
                  title: 'Amount Summary',
                  icon: Icons.account_balance_wallet_outlined,
                  children: [
                    _detailRow('Invoice Amount', money(payment.invoiceTotal)),
                    _detailRow(
                      'Additional Rent',
                      money(payment.additionalRent),
                    ),
                    _detailRow('Taxable Amount', money(payment.taxableAmount)),
                    _detailRow(
                      'GST (${payment.gstPercent.toStringAsFixed(2)}%)',
                      money(payment.gstAmount),
                    ),
                    const Divider(height: 24),
                    _detailRow(
                      'Grand Total',
                      money(payment.grandTotal),
                      bold: true,
                    ),
                    _detailRow(
                      'Amount Received',
                      money(payment.totalPaid),
                      valueColor: AppColors.success,
                    ),
                    const Divider(height: 24),
                    _detailRow(
                      'Balance Amount',
                      money(payment.pendingBalance),
                      valueColor: payment.pendingBalance > 0
                          ? AppColors.warning
                          : AppColors.success,
                      bold: true,
                    ),
                  ],
                ),

                // ADDITIONAL NOTES
                if (payment.notes.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  _detailsCard(
                    title: 'Additional Notes',
                    icon: Icons.notes,
                    children: [
                      Text(
                        payment.notes,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 28),

                // BACK BUTTON
                Center(
                  child: SizedBox(
                    height: 46,
                    child: FilledButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: const Text('Back to Payments'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.brandGreen,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 28,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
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
    );
  }

  // ========================================================
  // STATUS BADGE
  // ========================================================

  Widget _statusBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: payment.statusColor.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        payment.paymentStatus,
        style: TextStyle(
          color: payment.statusColor,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  // ========================================================
  // METHOD BADGE
  // ========================================================

  Widget _methodBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.primaryBlue.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        payment.method,
        style: const TextStyle(
          color: AppColors.primaryBlue,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }

  // ========================================================
  // DETAILS CARD
  // ========================================================

  Widget _detailsCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primaryBlue, size: 21),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.primaryBlue,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          ...children,
        ],
      ),
    );
  }

  // ========================================================
  // DETAIL ROW
  // ========================================================

  Widget _detailRow(
    String label,
    String value, {
    Color? valueColor,
    bool bold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            flex: 6,
            child: Text(
              value,
              textAlign: TextAlign.right,
              softWrap: true,
              overflow: TextOverflow.visible,
              style: TextStyle(
                color: valueColor ?? Colors.black87,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
