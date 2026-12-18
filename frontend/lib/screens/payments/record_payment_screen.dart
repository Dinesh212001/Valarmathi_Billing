// import 'package:flutter/material.dart';

// import '../../core/theme/app_colors.dart';
// import 'payment_calculation.dart';

// class RecordPaymentScreen extends StatefulWidget {
//   final Map<String, dynamic>? initialData;
//   final bool readOnly;

//   const RecordPaymentScreen({
//     super.key,
//     this.initialData,
//     this.readOnly = false,
//   });

//   @override
//   State<RecordPaymentScreen> createState() => _RecordPaymentScreenState();
// }

// class _RecordPaymentScreenState extends State<RecordPaymentScreen> {
//   final _formKey = GlobalKey<FormState>();

//   final customerController = TextEditingController();
//   final invoiceController = TextEditingController();
//   final invoiceTotalController = TextEditingController();
//   final additionalRentController = TextEditingController();
//   final gstPercentController = TextEditingController();
//   final amountController = TextEditingController();
//   final referenceController = TextEditingController();
//   final notesController = TextEditingController();

//   final branches = ['Coimbatore Branch', 'Salem Branch', 'Chennai Branch'];

//   final methods = ['Cash', 'UPI', 'Bank Transfer', 'Cheque', 'Card'];

//   String selectedBranch = 'Coimbatore Branch';
//   String selectedMethod = 'Cash';

//   DateTime paymentDate = DateTime.now();

//   static const Color primaryColor = AppColors.woodBrown;
//   static const Color cardColor = AppColors.cardBackground;

//   bool get isView => widget.readOnly;
//   bool get isEdit => widget.initialData != null && !widget.readOnly;

//   @override
//   void initState() {
//     super.initState();

//     final data = widget.initialData;

//     if (data != null) {
//       customerController.text = data['customer']?.toString() ?? '';
//       invoiceController.text = data['invoiceNumber']?.toString() ?? '';
//       invoiceTotalController.text = data['invoiceTotal']?.toString() ?? '';
//       additionalRentController.text = data['additionalRent']?.toString() ?? '';
//       gstPercentController.text = data['gstPercent']?.toString() ?? '';
//       amountController.text = data['amount']?.toString() ?? '';
//       referenceController.text = data['referenceNumber']?.toString() ?? '';
//       notesController.text = data['notes']?.toString() ?? '';

//       if (branches.contains(data['branch'])) {
//         selectedBranch = data['branch'];
//       }

//       if (methods.contains(data['method'])) {
//         selectedMethod = data['method'];
//       }

//       if (data['paymentDate'] is DateTime) {
//         paymentDate = data['paymentDate'];
//       } else if (data['paymentDate'] != null) {
//         paymentDate =
//             DateTime.tryParse(data['paymentDate'].toString()) ?? DateTime.now();
//       }
//     }

//     invoiceTotalController.addListener(refreshSummary);
//     additionalRentController.addListener(refreshSummary);
//     gstPercentController.addListener(refreshSummary);
//     amountController.addListener(refreshSummary);
//   }

//   void refreshSummary() {
//     if (mounted) setState(() {});
//   }

//   double get invoiceTotal =>
//       double.tryParse(invoiceTotalController.text.trim()) ?? 0;

//   double get additionalRent =>
//       double.tryParse(additionalRentController.text.trim()) ?? 0;

//   double get gstPercent =>
//       double.tryParse(gstPercentController.text.trim()) ?? 0;

//   double get currentPayment =>
//       double.tryParse(amountController.text.trim()) ?? 0;

//   PaymentCalculation get calculation => PaymentCalculation.calculate(
//     invoiceAmount: invoiceTotal,
//     additionalRent: additionalRent,
//     gstPercent: gstPercent,
//   );

//   double get gstAmount => calculation.gstAmount;
//   double get grandTotal => calculation.grandTotal;
//   double get totalPaid => currentPayment;
//   double get pendingBalance => calculation.balanceAmount(totalPaid);

//   double get paymentProgress {
//     if (grandTotal <= 0) return 0;
//     return (totalPaid / grandTotal).clamp(0.0, 1.0);
//   }

//   String get calculatedStatus {
//     if (totalPaid <= 0 || grandTotal <= 0) return 'Pending';
//     if (pendingBalance <= 0) return 'Fully Paid';
//     return 'Partially Paid';
//   }

//   Color get calculatedStatusColor {
//     switch (calculatedStatus) {
//       case 'Fully Paid':
//         return Colors.green;
//       case 'Partially Paid':
//         return Colors.orange;
//       default:
//         return Colors.red;
//     }
//   }

//   String money(double value) => '₹${value.toStringAsFixed(2)}';

//   String formatDate(DateTime value) =>
//       '${value.day.toString().padLeft(2, '0')}/'
//       '${value.month.toString().padLeft(2, '0')}/'
//       '${value.year}';

//   Future<void> pickDate() async {
//     if (isView) return;

//     final picked = await showDatePicker(
//       context: context,
//       initialDate: paymentDate,
//       firstDate: DateTime(2020),
//       lastDate: DateTime(2100),
//       builder: (context, child) {
//         return Theme(
//           data: Theme.of(context).copyWith(
//             colorScheme: Theme.of(context).colorScheme
//                 .copyWith(primary: primaryColor, surface: cardColor),
//           ),
//           child: child!,
//         );
//       },
//     );

//     if (picked != null && mounted) {
//       setState(() => paymentDate = picked);
//     }
//   }

//   void savePayment() {
//     if (isView) {
//       Navigator.pop(context);
//       return;
//     }

//     if (!_formKey.currentState!.validate()) return;

//     if (additionalRent < 0 || gstPercent < 0 || gstPercent > 100) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(
//           content: Text('Enter valid Additional Rent and GST percentage.'),
//         ),
//       );
//       return;
//     }

//     if (currentPayment > grandTotal) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(
//           content: Text(
//             'Payment amount cannot exceed Grand Total '
//             '(${money(grandTotal)}).',
//           ),
//         ),
//       );
//       return;
//     }

//     Navigator.pop(context, {
//       'customer': customerController.text.trim(),
//       'invoiceNumber': invoiceController.text.trim(),
//       'branch': selectedBranch,
//       'paymentDate': paymentDate,
//       'method': selectedMethod,
//       'amount': currentPayment,
//       'invoiceTotal': invoiceTotal,
//       'additionalRent': additionalRent,
//       'gstPercent': gstPercent,
//       'gstAmount': gstAmount,
//       'grandTotal': grandTotal,
//       'totalPaid': totalPaid,
//       'pendingBalance': pendingBalance,
//       'status': calculatedStatus,
//       'referenceNumber': referenceController.text.trim(),
//       'notes': notesController.text.trim(),
//     });
//   }

//   // HERO SECTION

//   Widget _buildFormHero(bool isMobile) {
//     return Container(
//       width: double.infinity,
//       padding: EdgeInsets.all(isMobile ? 16 : 22),
//       decoration: BoxDecoration(
//         gradient: LinearGradient(
//           colors: [
//             AppColors.woodBrown,
//             AppColors.woodBrown.withValues(alpha: 0.82),
//           ],
//           begin: Alignment.topLeft,
//           end: Alignment.bottomRight,
//         ),
//         borderRadius: BorderRadius.circular(16),
//       ),
//       child: Row(
//         children: [
//           Container(
//             width: isMobile ? 44 : 52,
//             height: isMobile ? 44 : 52,
//             decoration: BoxDecoration(
//               color: Colors.white.withValues(alpha: 0.16),
//               borderRadius: BorderRadius.circular(13),
//             ),
//             child: Icon(
//               isEdit ? Icons.edit_outlined : Icons.payments_outlined,
//               color: Colors.white,
//               size: isMobile ? 23 : 27,
//             ),
//           ),
//           const SizedBox(width: 13),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text(
//                   isEdit ? 'Update payment details' : 'Record a new payment',
//                   style: TextStyle(
//                     color: Colors.white,
//                     fontSize: isMobile ? 16 : 20,
//                     fontWeight: FontWeight.bold,
//                   ),
//                 ),
//                 const SizedBox(height: 4),
//                 const Text(
//                   'Organize customer, invoice and payment details.',
//                   style: TextStyle(color: Colors.white70, fontSize: 12),
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // SECTION CARD

//   Widget _buildSectionCard({
//     required String title,
//     required String subtitle,
//     required IconData icon,
//     required Widget child,
//   }) {
//     return Container(
//       width: double.infinity,
//       padding: const EdgeInsets.all(18),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         border: Border.all(color: AppColors.border),
//         borderRadius: BorderRadius.circular(16),
//         boxShadow: [
//           BoxShadow(
//             color: Colors.black.withValues(alpha: 0.025),
//             blurRadius: 10,
//             offset: const Offset(0, 3),
//           ),
//         ],
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               Container(
//                 width: 36,
//                 height: 36,
//                 decoration: BoxDecoration(
//                   color: AppColors.woodBrown.withValues(alpha: 0.09),
//                   borderRadius: BorderRadius.circular(10),
//                 ),
//                 child: Icon(icon, color: AppColors.woodBrown, size: 19),
//               ),
//               const SizedBox(width: 11),
//               Expanded(
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     Text(
//                       title,
//                       style: const TextStyle(
//                         color: AppColors.textPrimary,
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                       ),
//                     ),
//                     const SizedBox(height: 3),
//                     Text(
//                       subtitle,
//                       style: const TextStyle(
//                         color: AppColors.textSecondary,
//                         fontSize: 11,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 16),
//           child,
//         ],
//       ),
//     );
//   }

//   // RESPONSIVE FIELDS

//   Widget _responsiveFields(bool isMobile, List<Widget> fields) {
//     if (isMobile || fields.length == 1) {
//       return Column(
//         children: [
//           for (var i = 0; i < fields.length; i++) ...[
//             fields[i],
//             if (i != fields.length - 1) const SizedBox(height: 12),
//           ],
//         ],
//       );
//     }

//     return Row(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         for (var i = 0; i < fields.length; i++) ...[
//           Expanded(child: fields[i]),
//           if (i != fields.length - 1) const SizedBox(width: 14),
//         ],
//       ],
//     );
//   }

//   // INPUT DECORATION

//   InputDecoration decoration(String label, IconData icon, {String? hint}) {
//     return InputDecoration(
//       labelText: label,
//       hintText: hint,
//       prefixIcon: Icon(icon, size: 19),
//       filled: true,
//       fillColor: AppColors.background,
//       contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
//       border: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(12),
//         borderSide: const BorderSide(color: AppColors.border),
//       ),
//       enabledBorder: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(12),
//         borderSide: const BorderSide(color: AppColors.border),
//       ),
//       focusedBorder: OutlineInputBorder(
//         borderRadius: BorderRadius.circular(12),
//         borderSide: const BorderSide(color: primaryColor, width: 1.5),
//       ),
//     );
//   }

//   Widget textField({
//     required TextEditingController controller,
//     required String label,
//     required IconData icon,
//     String? hint,
//     TextInputType keyboard = TextInputType.text,
//     String? Function(String?)? validator,
//     int maxLines = 1,
//   }) {
//     return TextFormField(
//       controller: controller,
//       keyboardType: keyboard,
//       validator: validator,
//       maxLines: maxLines,
//       readOnly: isView,
//       decoration: decoration(label, icon, hint: hint),
//     );
//   }

//   Widget dropdownField({
//     required String label,
//     required String value,
//     required List<String> items,
//     required ValueChanged<String?> onChanged,
//     required IconData icon,
//   }) {
//     return DropdownButtonFormField<String>(
//       initialValue: value,
//       isExpanded: true,
//       decoration: decoration(label, icon),
//       items: items.map((item) {
//         return DropdownMenuItem(
//           value: item,
//           child: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
//         );
//       }).toList(),
//       onChanged: isView ? null : onChanged,
//     );
//   }

//   // PAYMENT SUMMARY TILE - COMPACT DESIGN

//   Widget summaryTile(String title, double amount, IconData icon, Color color) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
//       decoration: BoxDecoration(
//         color: color.withValues(alpha: 0.07),
//         border: Border.all(color: color.withValues(alpha: 0.18)),
//         borderRadius: BorderRadius.circular(10),
//       ),
//       child: Column(
//         mainAxisAlignment: MainAxisAlignment.center,
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               Icon(icon, color: color, size: 14),
//               const SizedBox(width: 5),
//               Expanded(
//                 child: Text(
//                   title,
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                   style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
//                 ),
//               ),
//             ],
//           ),
//           const SizedBox(height: 5),
//           FittedBox(
//             alignment: Alignment.centerLeft,
//             fit: BoxFit.scaleDown,
//             child: Text(
//               money(amount),
//               style: TextStyle(
//                 color: color,
//                 fontWeight: FontWeight.bold,
//                 fontSize: 14,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // PAYMENT SUMMARY - REDUCED BOX HEIGHT

//   Widget amountSummaryCard(bool isMobile) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         GridView.count(
//           crossAxisCount: 2,
//           shrinkWrap: true,
//           physics: const NeverScrollableScrollPhysics(),
//           crossAxisSpacing: 9,
//           mainAxisSpacing: 9,

//           // Increased ratio reduces each box height.
//           childAspectRatio: isMobile ? 2.5 : 3.2,

//           children: [
//             summaryTile(
//               'Invoice Amount',
//               invoiceTotal,
//               Icons.receipt_outlined,
//               primaryColor,
//             ),
//             summaryTile(
//               'Additional Rent',
//               additionalRent,
//               Icons.add_home_work_outlined,
//               AppColors.caramel,
//             ),
//             summaryTile(
//               'GST Amount',
//               gstAmount,
//               Icons.percent,
//               AppColors.woodBrown,
//             ),
//             summaryTile(
//               'Grand Total',
//               grandTotal,
//               Icons.calculate_outlined,
//               primaryColor,
//             ),
//             summaryTile(
//               'Amount Received',
//               currentPayment,
//               Icons.payments_outlined,
//               Colors.green,
//             ),
//             summaryTile(
//               'Balance Amount',
//               pendingBalance,
//               Icons.account_balance_wallet_outlined,
//               Colors.orange,
//             ),
//           ],
//         ),
//         const SizedBox(height: 14),
//         Row(
//           mainAxisAlignment: MainAxisAlignment.spaceBetween,
//           children: [
//             const Text(
//               'Payment Status',
//               style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
//             ),
//             Container(
//               padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
//               decoration: BoxDecoration(
//                 color: calculatedStatusColor.withValues(alpha: 0.12),
//                 borderRadius: BorderRadius.circular(20),
//               ),
//               child: Text(
//                 calculatedStatus,
//                 style: TextStyle(
//                   color: calculatedStatusColor,
//                   fontWeight: FontWeight.bold,
//                   fontSize: 11,
//                 ),
//               ),
//             ),
//           ],
//         ),
//         const SizedBox(height: 9),
//         ClipRRect(
//           borderRadius: BorderRadius.circular(10),
//           child: LinearProgressIndicator(
//             value: paymentProgress,
//             minHeight: 7,
//             backgroundColor: Colors.grey.shade200,
//             valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
//           ),
//         ),
//         const SizedBox(height: 5),
//         Text(
//           '${(paymentProgress * 100).toStringAsFixed(0)}% paid',
//           style: const TextStyle(color: Colors.grey, fontSize: 11),
//         ),
//       ],
//     );
//   }

//   // DETAIL ROW

//   Widget detailRow(String label, String value, {Color? valueColor}) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 9),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Expanded(
//             flex: 5,
//             child: Text(
//               label,
//               style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
//             ),
//           ),
//           const SizedBox(width: 12),
//           Expanded(
//             flex: 6,
//             child: Text(
//               value.isEmpty ? '-' : value,
//               textAlign: TextAlign.right,
//               style: TextStyle(
//                 color: valueColor ?? Colors.black87,
//                 fontWeight: FontWeight.w600,
//                 fontSize: 13,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget detailsCard({
//     required String title,
//     required IconData icon,
//     required List<Widget> children,
//   }) {
//     return _buildSectionCard(
//       title: title,
//       subtitle: 'Payment record information.',
//       icon: icon,
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: children,
//       ),
//     );
//   }

//   // VIEW DETAILS

//   Widget viewDetails() {
//     final isMobile = MediaQuery.of(context).size.width < 700;

//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         _buildFormHero(isMobile),
//         const SizedBox(height: 16),
//         detailsCard(
//           title: 'Customer Information',
//           icon: Icons.person_outline,
//           children: [
//             detailRow('Customer Name', customerController.text),
//             const Divider(height: 1),
//             detailRow('Invoice Number', invoiceController.text),
//             const Divider(height: 1),
//             detailRow('Branch', selectedBranch),
//           ],
//         ),
//         const SizedBox(height: 14),
//         detailsCard(
//           title: 'Payment Information',
//           icon: Icons.payments_outlined,
//           children: [
//             detailRow('Payment Date', formatDate(paymentDate)),
//             const Divider(height: 1),
//             detailRow('Payment Method', selectedMethod),
//             const Divider(height: 1),
//             detailRow('Reference Number', referenceController.text),
//             const Divider(height: 1),
//             detailRow('Notes', notesController.text),
//           ],
//         ),
//         const SizedBox(height: 14),
//         detailsCard(
//           title: 'Amount Details',
//           icon: Icons.account_balance_wallet_outlined,
//           children: [
//             detailRow('Invoice Amount', money(invoiceTotal)),
//             const Divider(height: 1),
//             detailRow('Additional Rent', money(additionalRent)),
//             const Divider(height: 1),
//             detailRow('GST Rate', '$gstPercent%'),
//             const Divider(height: 1),
//             detailRow('GST Amount', money(gstAmount)),
//             const Divider(height: 1),
//             detailRow('Grand Total', money(grandTotal)),
//             const Divider(height: 1),
//             detailRow(
//               'Amount Received',
//               money(currentPayment),
//               valueColor: Colors.green,
//             ),
//             const Divider(height: 1),
//             detailRow(
//               'Balance Amount',
//               money(pendingBalance),
//               valueColor: Colors.orange,
//             ),
//             const Divider(height: 1),
//             detailRow(
//               'Payment Status',
//               calculatedStatus,
//               valueColor: calculatedStatusColor,
//             ),
//           ],
//         ),
//         const SizedBox(height: 16),
//         Align(
//           alignment: Alignment.centerRight,
//           child: SizedBox(
//             width: 135,
//             height: 40,
//             child: FilledButton.icon(
//               onPressed: () => Navigator.pop(context),
//               icon: const Icon(Icons.close, size: 16),
//               label: const Text(
//                 'Close Details',
//                 style: TextStyle(fontSize: 12),
//               ),
//               style: FilledButton.styleFrom(
//                 backgroundColor: primaryColor,
//                 shape: RoundedRectangleBorder(
//                   borderRadius: BorderRadius.circular(9),
//                 ),
//               ),
//             ),
//           ),
//         ),
//       ],
//     );
//   }

//   @override
//   void dispose() {
//     invoiceTotalController.removeListener(refreshSummary);
//     additionalRentController.removeListener(refreshSummary);
//     gstPercentController.removeListener(refreshSummary);
//     amountController.removeListener(refreshSummary);

//     customerController.dispose();
//     invoiceController.dispose();
//     invoiceTotalController.dispose();
//     additionalRentController.dispose();
//     gstPercentController.dispose();
//     amountController.dispose();
//     referenceController.dispose();
//     notesController.dispose();

//     super.dispose();
//   }

//   // MAIN SCREEN

//   @override
//   Widget build(BuildContext context) {
//     final width = MediaQuery.of(context).size.width;
//     final isMobile = width < 700;

//     return Scaffold(
//       backgroundColor: AppColors.background,
//       appBar: AppBar(
//         backgroundColor: AppColors.primaryBlue,
//         foregroundColor: Colors.white,
//         elevation: 0,
//         surfaceTintColor: Colors.transparent,
//         iconTheme: const IconThemeData(color: Colors.white),
//         title: const Text(
//           'Record Payment',
//           style: TextStyle(
//             color: Colors.white,
//             fontSize: 22,
//             fontWeight: FontWeight.w500,
//           ),
//         ),
//       ),
//       body: SafeArea(
//         child: Form(
//           key: isView ? null : _formKey,
//           child: SingleChildScrollView(
//             padding: EdgeInsets.all(isMobile ? 14 : 24),
//             child: Center(
//               child: ConstrainedBox(
//                 constraints: const BoxConstraints(maxWidth: 1050),
//                 child: SizedBox(
//                   width: double.infinity,
//                   child: isView
//                       ? viewDetails()
//                       : Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: [
//                             _buildFormHero(isMobile),
//                             const SizedBox(height: 18),

//                             // CUSTOMER DETAILS
//                             _buildSectionCard(
//                               title: 'Customer Details',
//                               subtitle:
//                                   'Enter customer and invoice information.',
//                               icon: Icons.person_outline,
//                               child: Column(
//                                 children: [
//                                   _responsiveFields(isMobile, [
//                                     textField(
//                                       controller: customerController,
//                                       label: 'Customer Name',
//                                       hint: 'Enter customer name',
//                                       icon: Icons.person_outline,
//                                       validator: (v) =>
//                                           v == null || v.trim().isEmpty
//                                           ? 'Enter customer name'
//                                           : null,
//                                     ),
//                                     textField(
//                                       controller: invoiceController,
//                                       label: 'Invoice Number',
//                                       hint: 'Enter invoice number',
//                                       icon: Icons.receipt_long_outlined,
//                                       validator: (v) =>
//                                           v == null || v.trim().isEmpty
//                                           ? 'Enter invoice number'
//                                           : null,
//                                     ),
//                                   ]),
//                                   const SizedBox(height: 12),
//                                   _responsiveFields(isMobile, [
//                                     dropdownField(
//                                       label: 'Branch',
//                                       value: selectedBranch,
//                                       items: branches,
//                                       icon: Icons.business_outlined,
//                                       onChanged: (v) {
//                                         setState(() {
//                                           selectedBranch = v ?? branches.first;
//                                         });
//                                       },
//                                     ),
//                                     textField(
//                                       controller: invoiceTotalController,
//                                       label: 'Invoice Amount (₹)',
//                                       hint: 'Enter invoice amount',
//                                       icon: Icons.currency_rupee,
//                                       keyboard:
//                                           const TextInputType.numberWithOptions(
//                                             decimal: true,
//                                           ),
//                                       validator: (v) {
//                                         final value = double.tryParse(
//                                           v?.trim() ?? '',
//                                         );
//                                         if (value == null || value <= 0) {
//                                           return 'Enter a valid invoice amount';
//                                         }
//                                         return null;
//                                       },
//                                     ),
//                                   ]),
//                                 ],
//                               ),
//                             ),

//                             const SizedBox(height: 14),

//                             // ADDITIONAL CHARGES
//                             _buildSectionCard(
//                               title: 'Additional Charges (Optional)',
//                               subtitle: 'Enter additional rent and GST when applicable.',
//                               icon: Icons.calculate_outlined,
//                               child: Column(
//                                 children: [
//                                   _responsiveFields(isMobile, [
//                                     textField(
//                                       controller: additionalRentController,
//                                       label: 'Additional Rent (₹)',
//                                       hint: 'Enter additional rent',
//                                       icon: Icons.add_home_work_outlined,
//                                       keyboard:
//                                           const TextInputType.numberWithOptions(
//                                             decimal: true,
//                                           ),
//                                       validator: (v) {
//                                         final value = double.tryParse(
//                                           (v ?? '').trim().isEmpty
//                                               ? '0'
//                                               : v!.trim(),
//                                         );
//                                         if (value == null || value < 0) {
//                                           return 'Enter a valid rent amount';
//                                         }
//                                         return null;
//                                       },
//                                     ),
//                                     textField(
//                                       controller: gstPercentController,
//                                       label: 'GST Percentage (%)',
//                                       hint: 'Enter GST percentage',
//                                       icon: Icons.percent,
//                                       keyboard:
//                                           const TextInputType.numberWithOptions(
//                                             decimal: true,
//                                           ),
//                                       validator: (v) {
//                                         final value = double.tryParse(
//                                           (v ?? '').trim().isEmpty
//                                               ? '0'
//                                               : v!.trim(),
//                                         );
//                                         if (value == null ||
//                                             value < 0 ||
//                                             value > 100) {
//                                           return 'Enter GST between 0 and 100';
//                                         }
//                                         return null;
//                                       },
//                                     ),
//                                   ]),
//                                   const SizedBox(height: 12),
//                                   Container(
//                                     width: double.infinity,
//                                     padding: const EdgeInsets.all(12),
//                                     decoration: BoxDecoration(
//                                       color: AppColors.background,
//                                       borderRadius: BorderRadius.circular(12),
//                                       border: Border.all(
//                                         color: AppColors.border,
//                                       ),
//                                     ),
//                                     child: Column(
//                                       children: [
//                                         detailRow(
//                                           'Taxable Amount',
//                                           money(calculation.taxableAmount),
//                                         ),
//                                         detailRow(
//                                           'GST Amount',
//                                           money(gstAmount),
//                                         ),
//                                         const Divider(),
//                                         detailRow(
//                                           'Grand Total',
//                                           money(grandTotal),
//                                           valueColor: primaryColor,
//                                         ),
//                                       ],
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                             ),

//                             const SizedBox(height: 14),

//                             // PAYMENT DETAILS
//                             _buildSectionCard(
//                               title: 'Payment Details',
//                               subtitle: 'Enter payment method, date and reference details.',
//                               icon: Icons.account_balance_wallet_outlined,
//                               child: Column(
//                                 children: [
//                                   _responsiveFields(isMobile, [
//                                     textField(
//                                       controller: amountController,
//                                       label: 'Amount Received (₹)',
//                                       hint: 'Enter received amount',
//                                       icon: Icons.currency_rupee,
//                                       keyboard:
//                                           const TextInputType.numberWithOptions(
//                                             decimal: true,
//                                           ),
//                                       validator: (v) {
//                                         final amount = double.tryParse(
//                                           v?.trim() ?? '',
//                                         );
//                                         if (amount == null || amount <= 0) {
//                                           return 'Enter a valid payment amount';
//                                         }
//                                         return null;
//                                       },
//                                     ),
//                                     dropdownField(
//                                       label: 'Payment Method',
//                                       value: selectedMethod,
//                                       items: methods,
//                                       icon: Icons.payment_outlined,
//                                       onChanged: (v) {
//                                         setState(() {
//                                           selectedMethod = v ?? methods.first;
//                                         });
//                                       },
//                                     ),
//                                   ]),
//                                   const SizedBox(height: 12),
//                                   Align(
//                                     alignment: Alignment.centerLeft,
//                                     child: OutlinedButton.icon(
//                                       onPressed: pickDate,
//                                       icon: const Icon(
//                                         Icons.calendar_month,
//                                         size: 17,
//                                       ),
//                                       label: Text(
//                                         'Payment Date: ${formatDate(paymentDate)}',
//                                         style: const TextStyle(fontSize: 12),
//                                       ),
//                                       style: OutlinedButton.styleFrom(
//                                         foregroundColor: primaryColor,
//                                         side: const BorderSide(
//                                           color: primaryColor,
//                                         ),
//                                         padding: const EdgeInsets.symmetric(
//                                           horizontal: 13,
//                                           vertical: 11,
//                                         ),
//                                         shape: RoundedRectangleBorder(
//                                           borderRadius: BorderRadius.circular(
//                                             10,
//                                           ),
//                                         ),
//                                       ),
//                                     ),
//                                   ),
//                                   const SizedBox(height: 12),
//                                   textField(
//                                     controller: referenceController,
//                                     label: 'Reference / Transaction Number',
//                                     hint: 'Enter transaction number',
//                                     icon: Icons.tag,
//                                   ),
//                                   const SizedBox(height: 12),
//                                   TextFormField(
//                                     controller: notesController,
//                                     maxLines: 3,
//                                     decoration: decoration(
//                                       'Notes',
//                                       Icons.notes_outlined,
//                                       hint: 'Enter additional notes (optional)',
//                                     ).copyWith(alignLabelWithHint: true),
//                                   ),
//                                 ],
//                               ),
//                             ),

//                             const SizedBox(height: 14),

//                             // PAYMENT SUMMARY
//                             _buildSectionCard(
//                               title: 'Payment Summary',
//                               subtitle:
//                                   'Review the calculated payment amounts.',
//                               icon: Icons.receipt_long_outlined,
//                               child: amountSummaryCard(isMobile),
//                             ),

//                             const SizedBox(height: 16),

//                             // CENTERED SMALL ACTION BUTTONS
//                             Center(
//                               child: Wrap(
//                                 alignment: WrapAlignment.center,
//                                 spacing: 12,
//                                 runSpacing: 10,
//                                 children: [
//                                   SizedBox(
//                                     width: 120,
//                                     height: 39,
//                                     child: OutlinedButton(
//                                       onPressed: () => Navigator.pop(context),
//                                       style: OutlinedButton.styleFrom(
//                                         foregroundColor: primaryColor,
//                                         padding: EdgeInsets.zero,
//                                         side: const BorderSide(
//                                           color: primaryColor,
//                                         ),
//                                         shape: RoundedRectangleBorder(
//                                           borderRadius: BorderRadius.circular(
//                                             9,
//                                           ),
//                                         ),
//                                       ),
//                                       child: const Text(
//                                         'Cancel',
//                                         style: TextStyle(fontSize: 12),
//                                       ),
//                                     ),
//                                   ),
//                                   SizedBox(
//                                     width: 155,
//                                     height: 39,
//                                     child: FilledButton.icon(
//                                       onPressed: savePayment,
//                                       icon: const Icon(
//                                         Icons.save_outlined,
//                                         size: 15,
//                                       ),
//                                       label: const Text(
//                                         'Save Payment',
//                                         style: TextStyle(fontSize: 12),
//                                       ),
//                                       style: FilledButton.styleFrom(
//                                         backgroundColor: Colors.green,
//                                         foregroundColor: Colors.white,
//                                         padding: EdgeInsets.zero,
//                                         shape: RoundedRectangleBorder(
//                                           borderRadius: BorderRadius.circular(
//                                             9,
//                                           ),
//                                         ),
//                                       ),
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                             ),

//                             const SizedBox(height: 12),
//                           ],
//                         ),
//                 ),
//               ),
//             ),
//           ),
//         ),
//       ),
//     );
//   }
// }


import 'package:flutter/material.dart';
import 'package:valarmathi_industries/services/payments/payments_api_services.dart';


import '../../core/theme/app_colors.dart';
import 'payment_calculation.dart';
import '../../core/network/api_client.dart';

class RecordPaymentScreen extends StatefulWidget {
  final Map<String, dynamic>? initialData;
  final bool readOnly;

  const RecordPaymentScreen({
    super.key,
    this.initialData,
    this.readOnly = false,
  });

  @override
  State<RecordPaymentScreen> createState() => _RecordPaymentScreenState();
}

class _RecordPaymentScreenState extends State<RecordPaymentScreen> {
  final _formKey = GlobalKey<FormState>();

  final customerController = TextEditingController();
  final invoiceController = TextEditingController();
  final invoiceTotalController = TextEditingController();
  final additionalRentController = TextEditingController();
  final gstPercentController = TextEditingController();
  final amountController = TextEditingController();
  final referenceController = TextEditingController();
  final notesController = TextEditingController();

  List<Map<String, dynamic>> allInvoiceOptions = [];
  List<Map<String, dynamic>> invoiceOptions = [];

  Map<String, dynamic>? selectedInvoice;

  bool isLoadingInvoices = false;
  String? invoiceLoadError;
  int? selectedPartyId;

  String customerSearchQuery = '';

  final businessAccounts = [
    'Valarmathi Industries',
    'Sri Valarmathi Industries',
    'Sri Valarmathi Furnitures and Appliances',
  ];

  final methods = ['Cash', 'UPI', 'Bank Transfer', 'Cheque', 'Card'];

  String selectedBusinessAccount = 'Valarmathi Industries';
  String selectedMethod = 'Cash';

  DateTime paymentDate = DateTime.now();

  static const Color primaryColor = AppColors.woodBrown;
  static const Color cardColor = AppColors.cardBackground;

  bool get isView => widget.readOnly;
  bool get isEdit => widget.initialData != null && !widget.readOnly;

  @override
  void initState() {
    super.initState();

    final data = widget.initialData;

    if (data != null) {
      customerController.text = data['customer']?.toString() ?? '';
      invoiceController.text = data['invoiceNumber']?.toString() ?? '';
      invoiceTotalController.text = data['invoiceTotal']?.toString() ?? '';
      additionalRentController.text = data['additionalRent']?.toString() ?? '';
      gstPercentController.text = data['gstPercent']?.toString() ?? '';
      amountController.text = data['amount']?.toString() ?? '';
      referenceController.text = data['referenceNumber']?.toString() ?? '';
      notesController.text = data['notes']?.toString() ?? '';

      if (businessAccounts.contains(data['businessAccount'])) {
        selectedBusinessAccount = data['businessAccount'];
      }

      if (methods.contains(data['method'])) {
        selectedMethod = data['method'];
      }

      if (data['paymentDate'] is DateTime) {
        paymentDate = data['paymentDate'];
      } else if (data['paymentDate'] != null) {
        paymentDate =
            DateTime.tryParse(data['paymentDate'].toString()) ?? DateTime.now();
      }
    }

    invoiceTotalController.addListener(refreshSummary);
    additionalRentController.addListener(refreshSummary);
    gstPercentController.addListener(refreshSummary);
    amountController.addListener(refreshSummary);

    _loadInvoices();
  }

  // ----------------------------------------------------------
  // LOAD ALL INVOICES
  // ----------------------------------------------------------

  Future<void> _loadInvoices() async {
    if (mounted) {
      setState(() {
        isLoadingInvoices = true;
        invoiceLoadError = null;
      });
    }

    try {
      final data = await PaymentsApiService.instance.getInvoices();

      if (!mounted) return;

      allInvoiceOptions = data;

      if (isEdit) {
        final existingInvoiceId = int.tryParse(
          widget.initialData?['invoiceId']?.toString() ?? '',
        );

        Map<String, dynamic>? existingInvoice;

        for (final invoice in allInvoiceOptions) {
          final currentId = int.tryParse(
            invoice['invoiceId']?.toString() ?? '',
          );

          if (currentId == existingInvoiceId) {
            existingInvoice = invoice;
            break;
          }
        }

        if (existingInvoice != null) {
          _applyInvoice(existingInvoice);
        } else {
          invoiceLoadError = 'Existing invoice was not found.';
        }
      }

      setState(() {
        invoiceOptions = allInvoiceOptions;
        isLoadingInvoices = false;
      });

      debugPrint('PAYMENT INVOICES: $allInvoiceOptions');
      debugPrint('SELECTED INVOICE: $selectedInvoice');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoadingInvoices = false;
        invoiceLoadError = e.toString();
      });

      debugPrint('PAYMENT INVOICE ERROR: $e');
    }
  }

  // ----------------------------------------------------------
  // APPLY MATCHED INVOICE DETAILS
  // ----------------------------------------------------------

  void _applyInvoice(Map<String, dynamic> invoice) {
    final partyId = int.tryParse(invoice['partyId']?.toString() ?? '');

    final accountId = int.tryParse(
      invoice['businessAccountId']?.toString() ?? '',
    );

    final subtotal =
        double.tryParse(invoice['subtotal']?.toString() ?? '0') ?? 0;

    final rent =
        double.tryParse(invoice['additionalRent']?.toString() ?? '0') ?? 0;

    final cgst = double.tryParse(invoice['cgstAmount']?.toString() ?? '0') ?? 0;

    final sgst = double.tryParse(invoice['sgstAmount']?.toString() ?? '0') ?? 0;

    final igst = double.tryParse(invoice['igstAmount']?.toString() ?? '0') ?? 0;

    final gstTotal = cgst + sgst + igst;
    final taxableAmount = subtotal + rent;

    setState(() {
      selectedInvoice = invoice;
      selectedPartyId = partyId;

      customerController.text = invoice['customerName']?.toString() ?? '';

      invoiceController.text = invoice['invoiceNo']?.toString() ?? '';

      invoiceTotalController.text = subtotal.toString();
      additionalRentController.text = rent.toString();

      gstPercentController.text = taxableAmount > 0
          ? ((gstTotal / taxableAmount) * 100).toStringAsFixed(2)
          : '0';

      if (accountId != null &&
          accountId >= 1 &&
          accountId <= businessAccounts.length) {
        selectedBusinessAccount = businessAccounts[accountId - 1];
      }

      customerSearchQuery = customerController.text.trim().toLowerCase();

      invoiceOptions = allInvoiceOptions.where((item) {
        return int.tryParse(item['partyId']?.toString() ?? '') ==
            selectedPartyId;
      }).toList();

      invoiceLoadError = null;
    });
  }

  // ----------------------------------------------------------
  // CUSTOMER NAME SEARCH
  // ----------------------------------------------------------

  void _searchCustomer(String value) {
    final query = value.trim().toLowerCase();

    setState(() {
      customerSearchQuery = query;

      // Customer name changed. Old invoice selection must be cleared.
      selectedInvoice = null;
      selectedPartyId = null;

      invoiceController.clear();
      invoiceTotalController.clear();
      additionalRentController.text = '0';
      gstPercentController.text = '0';
      amountController.clear();

      if (query.isEmpty) {
        invoiceOptions = allInvoiceOptions;
        invoiceLoadError = null;
        return;
      }

      invoiceOptions = allInvoiceOptions.where((invoice) {
        final name = (invoice['customerName'] ?? '')
            .toString()
            .trim()
            .toLowerCase();

        return name.contains(query);
      }).toList();

      invoiceLoadError = invoiceOptions.isEmpty
          ? 'No invoices found for this customer.'
          : '${invoiceOptions.length} invoice(s) found. Enter invoice number.';
    });
  }

  Widget _buildCustomerInvoiceResults() {
    if (customerSearchQuery.isEmpty ||
        isLoadingInvoices ||
        invoiceOptions.isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              'Matching Invoices',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ),
          const Divider(height: 1),
          ...invoiceOptions.map((invoice) {
            final invoiceNo = invoice['invoiceNo']?.toString() ?? '';

            final customerName = invoice['customerName']?.toString() ?? '';

            final balance =
                double.tryParse(invoice['balance']?.toString() ?? '0') ?? 0;

            return ListTile(
              dense: true,
              leading: const Icon(
                Icons.receipt_long_outlined,
                color: AppColors.woodBrown,
              ),
              title: Text(
                invoiceNo,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(customerName),
              trailing: Text(
                '₹${balance.toStringAsFixed(2)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.green,
                ),
              ),
              onTap: () {
                FocusScope.of(context).unfocus();
                _applyInvoice(invoice);
              },
            );
          }),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // INVOICE NUMBER SEARCH
  // ----------------------------------------------------------

  void _searchInvoice(String value) {
    final query = value.trim().toLowerCase();

    if (query.isEmpty) {
      setState(() {
        selectedInvoice = null;
        selectedPartyId = null;
        invoiceTotalController.clear();
        additionalRentController.text = '0';
        gstPercentController.text = '0';
        invoiceLoadError = null;
      });
      return;
    }

    // If customer name was entered first, search only that
    // customer's invoices. Otherwise search all invoices.
    final searchList = customerSearchQuery.isNotEmpty
        ? invoiceOptions
        : allInvoiceOptions;

    Map<String, dynamic>? match;

    for (final invoice in searchList) {
      final invoiceNo = (invoice['invoiceNo'] ?? '').toString().toLowerCase();

      if (invoiceNo == query) {
        match = invoice;
        break;
      }
    }

    if (match != null) {
      _applyInvoice(match);
    } else {
      setState(() {
        selectedInvoice = null;
        selectedPartyId = null;
        invoiceTotalController.clear();
        additionalRentController.text = '0';
        gstPercentController.text = '0';

        invoiceLoadError = customerSearchQuery.isNotEmpty
            ? 'This invoice does not belong to the entered customer.'
            : 'Invoice number not found.';
      });
    }
  }

  // ----------------------------------------------------------
  // CALCULATIONS
  // ----------------------------------------------------------

  void refreshSummary() {
    if (mounted) setState(() {});
  }

  double get invoiceTotal =>
      double.tryParse(invoiceTotalController.text.trim()) ?? 0;

  double get additionalRent =>
      double.tryParse(additionalRentController.text.trim()) ?? 0;

  double get gstPercent =>
      double.tryParse(gstPercentController.text.trim()) ?? 0;

  double get currentPayment =>
      double.tryParse(amountController.text.trim()) ?? 0;

  PaymentCalculation get calculation => PaymentCalculation.calculate(
    invoiceAmount: invoiceTotal,
    additionalRent: additionalRent,
    gstPercent: gstPercent,
  );

  double get gstAmount => calculation.gstAmount;
  double get grandTotal => calculation.grandTotal;
  double get totalPaid => currentPayment;
  double get pendingBalance => calculation.balanceAmount(totalPaid);

  double get paymentProgress {
    if (grandTotal <= 0) return 0;
    return (totalPaid / grandTotal).clamp(0.0, 1.0);
  }

  String get calculatedStatus {
    if (totalPaid <= 0 || grandTotal <= 0) return 'Pending';
    if (pendingBalance <= 0) return 'Fully Paid';
    return 'Partially Paid';
  }

  Color get calculatedStatusColor {
    switch (calculatedStatus) {
      case 'Fully Paid':
        return Colors.green;
      case 'Partially Paid':
        return Colors.orange;
      default:
        return Colors.red;
    }
  }

  String money(double value) => '₹${value.toStringAsFixed(2)}';

  String formatDate(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/'
      '${value.month.toString().padLeft(2, '0')}/'
      '${value.year}';

  // ----------------------------------------------------------
  // DATE PICKER
  // ----------------------------------------------------------

  Future<void> pickDate() async {
    if (isView) return;

    final picked = await showDatePicker(
      context: context,
      initialDate: paymentDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme
                .copyWith(primary: primaryColor, surface: cardColor),
          ),
          child: child!,
        );
      },
    );

    if (picked != null && mounted) {
      setState(() => paymentDate = picked);
    }
  }

  // ----------------------------------------------------------
  // SAVE / UPDATE PAYMENT
  // ----------------------------------------------------------

  Future<void> savePayment() async {
    if (isView) {
      Navigator.pop(context);
      return;
    }

    if (!_formKey.currentState!.validate()) return;

    if (selectedInvoice == null || selectedPartyId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid customer name and invoice number.'),
        ),
      );
      return;
    }

    if (additionalRent < 0 || gstPercent < 0 || gstPercent > 100) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter valid Additional Rent and GST percentage.'),
        ),
      );
      return;
    }

    if (currentPayment > grandTotal) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Payment amount cannot exceed Grand Total (${money(grandTotal)}).',
          ),
        ),
      );
      return;
    }

    final accountId = int.tryParse(
      selectedInvoice!['businessAccountId']?.toString() ?? '',
    );

    final invoiceId = int.tryParse(
      selectedInvoice!['invoiceId']?.toString() ?? '',
    );

    if (accountId == null || invoiceId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid invoice or Business Account.')),
      );
      return;
    }

    try {
      if (isEdit) {
        final paymentId = int.parse(widget.initialData!['id'].toString());

        await PaymentsApiService.instance.updatePayment(
          paymentId: paymentId,
          businessAccountId: accountId,
          partyId: selectedPartyId!,
          invoiceId: invoiceId,
          paymentDate: paymentDate,
          amount: currentPayment,
          method: selectedMethod,
          referenceNo: referenceController.text.trim(),
          notes: notesController.text.trim(),
          status: calculatedStatus,
        );
      } else {
        await PaymentsApiService.instance.createPayment(
          businessAccountId: accountId,
          partyId: selectedPartyId!,
          invoiceId: invoiceId,
          paymentDate: paymentDate,
          amount: currentPayment,
          method: selectedMethod,
          referenceNo: referenceController.text.trim(),
          notes: notesController.text.trim(),
          status: calculatedStatus,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, {
        'customer': customerController.text.trim(),
        'invoiceNumber': invoiceController.text.trim(),
        'partyId': selectedPartyId,
        'invoiceId': invoiceId,
        'businessAccount': selectedBusinessAccount,
        'paymentDate': paymentDate,
        'method': selectedMethod,
        'amount': currentPayment,
        'invoiceTotal': invoiceTotal,
        'additionalRent': additionalRent,
        'gstPercent': gstPercent,
        'gstAmount': gstAmount,
        'grandTotal': grandTotal,
        'totalPaid': totalPaid,
        'pendingBalance': pendingBalance,
        'status': calculatedStatus,
        'referenceNumber': referenceController.text.trim(),
        'notes': notesController.text.trim(),
      });
    } on ApiException catch (e) {
      debugPrint('PAYMENT API ERROR: ${e.statusCode} - ${e.message}');

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Payment failed: $e')));
    }
  }

  // ----------------------------------------------------------
  // HERO
  // ----------------------------------------------------------

  Widget _buildFormHero(bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 22),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.woodBrown,
            AppColors.woodBrown.withValues(alpha: 0.82),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: isMobile ? 44 : 52,
            height: isMobile ? 44 : 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              isEdit ? Icons.edit_outlined : Icons.payments_outlined,
              color: Colors.white,
              size: isMobile ? 23 : 27,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEdit ? 'Update payment details' : 'Record a new payment',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: isMobile ? 16 : 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Organize customer, invoice and payment details.',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // SECTION CARD
  // ----------------------------------------------------------

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Widget child,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.woodBrown.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: AppColors.woodBrown, size: 19),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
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
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // RESPONSIVE FIELDS
  // ----------------------------------------------------------

  Widget _responsiveFields(bool isMobile, List<Widget> fields) {
    if (isMobile || fields.length == 1) {
      return Column(
        children: [
          for (var i = 0; i < fields.length; i++) ...[
            fields[i],
            if (i != fields.length - 1) const SizedBox(height: 12),
          ],
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < fields.length; i++) ...[
          Expanded(child: fields[i]),
          if (i != fields.length - 1) const SizedBox(width: 14),
        ],
      ],
    );
  }

  // ----------------------------------------------------------
  // INPUT DECORATION
  // ----------------------------------------------------------

  InputDecoration decoration(String label, IconData icon, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 19),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: primaryColor, width: 1.5),
      ),
    );
  }

  Widget textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    TextInputType keyboard = TextInputType.text,
    String? Function(String?)? validator,
    int maxLines = 1,
    bool readOnly = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboard,
      validator: validator,
      maxLines: maxLines,
      readOnly: isView || readOnly,
      decoration: decoration(label, icon, hint: hint),
    );
  }

  Widget dropdownField({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    required IconData icon,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: decoration(label, icon),
      items: items.map((item) {
        return DropdownMenuItem(
          value: item,
          child: Text(item, maxLines: 1, overflow: TextOverflow.ellipsis),
        );
      }).toList(),
      onChanged: isView ? null : onChanged,
    );
  }

  // ----------------------------------------------------------
  // SUMMARY TILE
  // ----------------------------------------------------------

  Widget summaryTile(String title, double amount, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        border: Border.all(color: color.withValues(alpha: 0.18)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            alignment: Alignment.centerLeft,
            fit: BoxFit.scaleDown,
            child: Text(
              money(amount),
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------------------------------------
  // AMOUNT SUMMARY
  // ----------------------------------------------------------

  Widget amountSummaryCard(bool isMobile) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: 9,
          mainAxisSpacing: 9,
          childAspectRatio: isMobile ? 2.5 : 3.2,
          children: [
            summaryTile(
              'Invoice Amount',
              invoiceTotal,
              Icons.receipt_outlined,
              primaryColor,
            ),
            summaryTile(
              'Additional Rent',
              additionalRent,
              Icons.add_home_work_outlined,
              AppColors.caramel,
            ),
            summaryTile(
              'GST Amount',
              gstAmount,
              Icons.percent,
              AppColors.woodBrown,
            ),
            summaryTile(
              'Grand Total',
              grandTotal,
              Icons.calculate_outlined,
              primaryColor,
            ),
            summaryTile(
              'Amount Received',
              currentPayment,
              Icons.payments_outlined,
              Colors.green,
            ),
            summaryTile(
              'Balance Amount',
              pendingBalance,
              Icons.account_balance_wallet_outlined,
              Colors.orange,
            ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Payment Status',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
              decoration: BoxDecoration(
                color: calculatedStatusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                calculatedStatus,
                style: TextStyle(
                  color: calculatedStatusColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 9),
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: LinearProgressIndicator(
            value: paymentProgress,
            minHeight: 7,
            backgroundColor: Colors.grey.shade200,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.green),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '${(paymentProgress * 100).toStringAsFixed(0)}% paid',
          style: const TextStyle(color: Colors.grey, fontSize: 11),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // DETAIL ROW
  // ----------------------------------------------------------

  Widget detailRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 6,
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor ?? Colors.black87,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget detailsCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return _buildSectionCard(
      title: title,
      subtitle: 'Payment record information.',
      icon: icon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  // ----------------------------------------------------------
  // VIEW DETAILS
  // ----------------------------------------------------------

  Widget viewDetails() {
    final isMobile = MediaQuery.of(context).size.width < 700;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildFormHero(isMobile),
        const SizedBox(height: 16),
        detailsCard(
          title: 'Customer Information',
          icon: Icons.person_outline,
          children: [
            detailRow('Customer Name', customerController.text),
            const Divider(height: 1),
            detailRow('Invoice Number', invoiceController.text),
            const Divider(height: 1),
            detailRow('Business Account', selectedBusinessAccount),
          ],
        ),
        const SizedBox(height: 14),
        detailsCard(
          title: 'Payment Information',
          icon: Icons.payments_outlined,
          children: [
            detailRow('Payment Date', formatDate(paymentDate)),
            const Divider(height: 1),
            detailRow('Payment Method', selectedMethod),
            const Divider(height: 1),
            detailRow('Reference Number', referenceController.text),
            const Divider(height: 1),
            detailRow('Notes', notesController.text),
          ],
        ),
        const SizedBox(height: 14),
        detailsCard(
          title: 'Amount Details',
          icon: Icons.account_balance_wallet_outlined,
          children: [
            detailRow('Invoice Amount', money(invoiceTotal)),
            const Divider(height: 1),
            detailRow('Additional Rent', money(additionalRent)),
            const Divider(height: 1),
            detailRow('GST Rate', '$gstPercent%'),
            const Divider(height: 1),
            detailRow('GST Amount', money(gstAmount)),
            const Divider(height: 1),
            detailRow('Grand Total', money(grandTotal)),
            const Divider(height: 1),
            detailRow(
              'Amount Received',
              money(currentPayment),
              valueColor: Colors.green,
            ),
            const Divider(height: 1),
            detailRow(
              'Balance Amount',
              money(pendingBalance),
              valueColor: Colors.orange,
            ),
            const Divider(height: 1),
            detailRow(
              'Payment Status',
              calculatedStatus,
              valueColor: calculatedStatusColor,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: 135,
            height: 40,
            child: FilledButton.icon(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close, size: 16),
              label: const Text(
                'Close Details',
                style: TextStyle(fontSize: 12),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(9),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // DISPOSE
  // ----------------------------------------------------------

  @override
  void dispose() {
    invoiceTotalController.removeListener(refreshSummary);
    additionalRentController.removeListener(refreshSummary);
    gstPercentController.removeListener(refreshSummary);
    amountController.removeListener(refreshSummary);

    customerController.dispose();
    invoiceController.dispose();
    invoiceTotalController.dispose();
    additionalRentController.dispose();
    gstPercentController.dispose();
    amountController.dispose();
    referenceController.dispose();
    notesController.dispose();

    super.dispose();
  }

  // ----------------------------------------------------------
  // MAIN SCREEN
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 700;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Record Payment',
          style: TextStyle(
            color: Colors.white,
            fontSize: 22,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: isView ? null : _formKey,
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 14 : 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1050),
                child: SizedBox(
                  width: double.infinity,
                  child: isView
                      ? viewDetails()
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _buildFormHero(isMobile),
                            const SizedBox(height: 18),

                            // CUSTOMER DETAILS
                            _buildSectionCard(
                              title: 'Customer Details',
                              subtitle:
                                  'Enter customer name and invoice number.',
                              icon: Icons.person_outline,
                              child: Column(
                                children: [
                                  _responsiveFields(isMobile, [
                                    TextFormField(
                                      controller: customerController,
                                      readOnly: isView,
                                      decoration: decoration(
                                        'Customer Name',
                                        Icons.person_outline,
                                        hint: 'Type customer name',
                                      ),
                                      onChanged: isView
                                          ? null
                                          : _searchCustomer,
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Enter customer name';
                                        }

                                        if (selectedInvoice == null) {
                                          return 'Enter a valid invoice number';
                                        }

                                        return null;
                                      },
                                    ),
                                    TextFormField(
                                      controller: invoiceController,
                                      readOnly: isView,
                                      decoration: decoration(
                                        'Invoice Number',
                                        Icons.receipt_long_outlined,
                                        hint: 'Type invoice number',
                                      ),
                                      onChanged: isView ? null : _searchInvoice,
                                      validator: (value) {
                                        if (value == null ||
                                            value.trim().isEmpty) {
                                          return 'Enter invoice number';
                                        }

                                        if (selectedInvoice == null) {
                                          return 'Enter a valid invoice number';
                                        }

                                        return null;
                                      },
                                    ),
                                  ]),
                                  _buildCustomerInvoiceResults(),

                                  if (isLoadingInvoices) ...[
                                    const SizedBox(height: 10),
                                    const LinearProgressIndicator(),
                                  ],

                                  if (invoiceLoadError != null) ...[
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: Text(
                                        invoiceLoadError!,
                                        style: const TextStyle(
                                          color: Colors.red,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                  ],

                                  const SizedBox(height: 12),

                                  _responsiveFields(isMobile, [
                                    InputDecorator(
                                      decoration: decoration(
                                        'Business Account',
                                        Icons.business_outlined,
                                      ),
                                      child: Text(
                                        selectedBusinessAccount,
                                        style: const TextStyle(
                                          fontSize: 14,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    textField(
                                      controller: invoiceTotalController,
                                      label: 'Invoice Amount (₹)',
                                      hint: 'Invoice amount',
                                      icon: Icons.currency_rupee,
                                      readOnly: true,
                                      keyboard:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      validator: (v) {
                                        final value = double.tryParse(
                                          v?.trim() ?? '',
                                        );

                                        if (value == null || value <= 0) {
                                          return 'Enter a valid invoice amount';
                                        }

                                        return null;
                                      },
                                    ),
                                  ]),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // ADDITIONAL CHARGES
                            _buildSectionCard(
                              title: 'Additional Charges (Optional)',
                              subtitle: 'Enter additional rent and GST when applicable.',
                              icon: Icons.calculate_outlined,
                              child: Column(
                                children: [
                                  _responsiveFields(isMobile, [
                                    textField(
                                      controller: additionalRentController,
                                      label: 'Additional Rent (₹)',
                                      hint: 'Enter additional rent',
                                      icon: Icons.add_home_work_outlined,
                                      keyboard:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      validator: (v) {
                                        final value = double.tryParse(
                                          (v ?? '').trim().isEmpty
                                              ? '0'
                                              : v!.trim(),
                                        );

                                        if (value == null || value < 0) {
                                          return 'Enter a valid rent amount';
                                        }

                                        return null;
                                      },
                                    ),
                                    textField(
                                      controller: gstPercentController,
                                      label: 'GST Percentage (%)',
                                      hint: 'Enter GST percentage',
                                      icon: Icons.percent,
                                      keyboard:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      validator: (v) {
                                        final value = double.tryParse(
                                          (v ?? '').trim().isEmpty
                                              ? '0'
                                              : v!.trim(),
                                        );

                                        if (value == null ||
                                            value < 0 ||
                                            value > 100) {
                                          return 'Enter GST between 0 and 100';
                                        }

                                        return null;
                                      },
                                    ),
                                  ]),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppColors.background,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: AppColors.border,
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        detailRow(
                                          'Taxable Amount',
                                          money(calculation.taxableAmount),
                                        ),
                                        detailRow(
                                          'GST Amount',
                                          money(gstAmount),
                                        ),
                                        const Divider(),
                                        detailRow(
                                          'Grand Total',
                                          money(grandTotal),
                                          valueColor: primaryColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // PAYMENT DETAILS
                            _buildSectionCard(
                              title: 'Payment Details',
                              subtitle: 'Enter payment method, date and reference details.',
                              icon: Icons.account_balance_wallet_outlined,
                              child: Column(
                                children: [
                                  _responsiveFields(isMobile, [
                                    textField(
                                      controller: amountController,
                                      label: 'Amount Received (₹)',
                                      hint: 'Enter received amount',
                                      icon: Icons.currency_rupee,
                                      keyboard:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      validator: (v) {
                                        final amount = double.tryParse(
                                          v?.trim() ?? '',
                                        );

                                        if (amount == null || amount <= 0) {
                                          return 'Enter a valid payment amount';
                                        }

                                        return null;
                                      },
                                    ),
                                    dropdownField(
                                      label: 'Payment Method',
                                      value: selectedMethod,
                                      items: methods,
                                      icon: Icons.payment_outlined,
                                      onChanged: (v) {
                                        setState(() {
                                          selectedMethod = v ?? methods.first;
                                        });
                                      },
                                    ),
                                  ]),
                                  const SizedBox(height: 12),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: OutlinedButton.icon(
                                      onPressed: pickDate,
                                      icon: const Icon(
                                        Icons.calendar_month,
                                        size: 17,
                                      ),
                                      label: Text(
                                        'Payment Date: ${formatDate(paymentDate)}',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: primaryColor,
                                        side: const BorderSide(
                                          color: primaryColor,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 13,
                                          vertical: 11,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  textField(
                                    controller: referenceController,
                                    label: 'Reference / Transaction Number',
                                    hint: 'Enter transaction number',
                                    icon: Icons.tag,
                                  ),
                                  const SizedBox(height: 12),
                                  TextFormField(
                                    controller: notesController,
                                    maxLines: 3,
                                    readOnly: isView,
                                    decoration: decoration(
                                      'Notes',
                                      Icons.notes_outlined,
                                      hint: 'Enter additional notes (optional)',
                                    ).copyWith(alignLabelWithHint: true),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 14),

                            // PAYMENT SUMMARY
                            _buildSectionCard(
                              title: 'Payment Summary',
                              subtitle:
                                  'Review the calculated payment amounts.',
                              icon: Icons.receipt_long_outlined,
                              child: amountSummaryCard(isMobile),
                            ),

                            const SizedBox(height: 16),

                            // ACTION BUTTONS
                            Center(
                              child: Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 12,
                                runSpacing: 10,
                                children: [
                                  SizedBox(
                                    width: 120,
                                    height: 39,
                                    child: OutlinedButton(
                                      onPressed: () => Navigator.pop(context),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: primaryColor,
                                        padding: EdgeInsets.zero,
                                        side: const BorderSide(
                                          color: primaryColor,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        'Cancel',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 155,
                                    height: 39,
                                    child: FilledButton.icon(
                                      onPressed: savePayment,
                                      icon: const Icon(
                                        Icons.save_outlined,
                                        size: 15,
                                      ),
                                      label: const Text(
                                        'Save Payment',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        foregroundColor: Colors.white,
                                        padding: EdgeInsets.zero,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            9,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            const SizedBox(height: 12),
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
}
