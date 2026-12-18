// // import 'package:flutter/material.dart';

// // import '../../core/theme/app_colors.dart';

// // // ============================================================
// // // PURCHASE ITEM MODEL
// // // ============================================================

// // class PurchaseItem {
// //   String product;
// //   double quantity;
// //   double totalAmount;

// //   PurchaseItem({
// //     required this.product,
// //     required this.quantity,
// //     required this.totalAmount,
// //   });

// //   PurchaseItem copy() => PurchaseItem(
// //     product: product,
// //     quantity: quantity,
// //     totalAmount: totalAmount,
// //   );
// // }

// // // ============================================================
// // // PURCHASE MODEL
// // // ============================================================

// // class Purchase {
// //   String purchaseId;
// //   String supplier;
// //   String supplierPhone;
// //   String supplierAddress;
// //   String invoiceNumber;
// //   String branch;
// //   DateTime purchaseDate;
// //   List<PurchaseItem> items;
// //   double paidAmount;
// //   String notes;

// //   Purchase({
// //     required this.purchaseId,
// //     required this.supplier,
// //     required this.supplierPhone,
// //     required this.supplierAddress,
// //     required this.invoiceNumber,
// //     required this.branch,
// //     required this.purchaseDate,
// //     required this.items,
// //     this.paidAmount = 0,
// //     this.notes = '',
// //   });

// //   double get total => items.fold(0, (sum, item) => sum + item.totalAmount);

// //   double get balance =>
// //       (total - paidAmount).clamp(0, double.infinity).toDouble();

// //   String get paymentStatus {
// //     if (paidAmount >= total && total > 0) return 'Paid';
// //     if (paidAmount > 0) return 'Partially Paid';
// //     return 'Pending';
// //   }
// // }

// // // ============================================================
// // // COMMON UI HELPERS
// // // ============================================================

// // InputDecoration purchaseDecoration(
// //   String label,
// //   IconData icon, {
// //   String? hint,
// // }) {
// //   return InputDecoration(
// //     labelText: label,
// //     hintText: hint,
// //     prefixIcon: Icon(icon, size: 19),
// //     filled: true,
// //     fillColor: Colors.white,
// //     contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
// //     border: OutlineInputBorder(
// //       borderRadius: BorderRadius.circular(10),
// //       borderSide: const BorderSide(color: AppColors.border),
// //     ),
// //     enabledBorder: OutlineInputBorder(
// //       borderRadius: BorderRadius.circular(10),
// //       borderSide: const BorderSide(color: AppColors.border),
// //     ),
// //     focusedBorder: OutlineInputBorder(
// //       borderRadius: BorderRadius.circular(10),
// //       borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
// //     ),
// //   );
// // }

// // Widget purchaseSection({
// //   required IconData icon,
// //   required String title,
// //   required String subtitle,
// //   required Widget child,
// // }) {
// //   return Container(
// //     width: double.infinity,
// //     margin: const EdgeInsets.only(bottom: 18),
// //     padding: const EdgeInsets.all(18),
// //     decoration: BoxDecoration(
// //       color: Colors.white,
// //       borderRadius: BorderRadius.circular(14),
// //       border: Border.all(color: AppColors.border),
// //       boxShadow: [
// //         BoxShadow(
// //           color: Colors.black.withValues(alpha: 0.035),
// //           blurRadius: 8,
// //           offset: const Offset(0, 3),
// //         ),
// //       ],
// //     ),
// //     child: Column(
// //       crossAxisAlignment: CrossAxisAlignment.start,
// //       children: [
// //         Row(
// //           children: [
// //             Container(
// //               padding: const EdgeInsets.all(10),
// //               decoration: BoxDecoration(
// //                 color: AppColors.lightBlueBackground,
// //                 borderRadius: BorderRadius.circular(10),
// //               ),
// //               child: Icon(icon, color: AppColors.primaryBlue, size: 21),
// //             ),
// //             const SizedBox(width: 12),
// //             Expanded(
// //               child: Column(
// //                 crossAxisAlignment: CrossAxisAlignment.start,
// //                 children: [
// //                   Text(
// //                     title,
// //                     style: const TextStyle(
// //                       fontSize: 16,
// //                       fontWeight: FontWeight.bold,
// //                       color: AppColors.textPrimary,
// //                     ),
// //                   ),
// //                   const SizedBox(height: 3),
// //                   Text(
// //                     subtitle,
// //                     style: const TextStyle(
// //                       fontSize: 11,
// //                       color: AppColors.textSecondary,
// //                     ),
// //                   ),
// //                 ],
// //               ),
// //             ),
// //           ],
// //         ),
// //         const SizedBox(height: 20),
// //         child,
// //       ],
// //     ),
// //   );
// // }

// // Widget purchaseHero({
// //   required IconData icon,
// //   required String title,
// //   required String subtitle,
// // }) {
// //   return Container(
// //     width: double.infinity,
// //     padding: const EdgeInsets.all(22),
// //     decoration: BoxDecoration(
// //       gradient: const LinearGradient(
// //         colors: [AppColors.primaryBlue, AppColors.deepBlue],
// //       ),
// //       borderRadius: BorderRadius.circular(16),
// //     ),
// //     child: Row(
// //       children: [
// //         Container(
// //           padding: const EdgeInsets.all(13),
// //           decoration: BoxDecoration(
// //             color: Colors.white.withValues(alpha: 0.16),
// //             borderRadius: BorderRadius.circular(12),
// //           ),
// //           child: Icon(icon, color: Colors.white, size: 27),
// //         ),
// //         const SizedBox(width: 15),
// //         Expanded(
// //           child: Column(
// //             crossAxisAlignment: CrossAxisAlignment.start,
// //             children: [
// //               Text(
// //                 title,
// //                 style: const TextStyle(
// //                   color: Colors.white,
// //                   fontSize: 21,
// //                   fontWeight: FontWeight.bold,
// //                 ),
// //               ),
// //               const SizedBox(height: 5),
// //               Text(
// //                 subtitle,
// //                 style: TextStyle(
// //                   color: Colors.white.withValues(alpha: 0.85),
// //                   fontSize: 12,
// //                 ),
// //               ),
// //             ],
// //           ),
// //         ),
// //       ],
// //     ),
// //   );
// // }

// // Widget purchaseFooterButton({
// //   required String text,
// //   required VoidCallback onPressed,
// //   required bool primary,
// //   IconData? icon,
// // }) {
// //   return SizedBox(
// //     height: 45,
// //     child: primary
// //         ? ElevatedButton.icon(
// //             onPressed: onPressed,
// //             icon: Icon(icon ?? Icons.save_outlined, size: 17),
// //             label: Text(text),
// //             style: ElevatedButton.styleFrom(
// //               backgroundColor: AppColors.brandGreen,
// //               foregroundColor: Colors.white,
// //               padding: const EdgeInsets.symmetric(horizontal: 20),
// //               shape: RoundedRectangleBorder(
// //                 borderRadius: BorderRadius.circular(9),
// //               ),
// //             ),
// //           )
// //         : OutlinedButton(
// //             onPressed: onPressed,
// //             style: OutlinedButton.styleFrom(
// //               foregroundColor: AppColors.primaryBlue,
// //               side: const BorderSide(color: AppColors.primaryBlue),
// //               padding: const EdgeInsets.symmetric(horizontal: 20),
// //               shape: RoundedRectangleBorder(
// //                 borderRadius: BorderRadius.circular(9),
// //               ),
// //             ),
// //             child: Text(text),
// //           ),
// //   );
// // }

// // // ============================================================
// // // PURCHASES DASHBOARD
// // // ============================================================

// // class PurchasesScreen extends StatefulWidget {
// //   const PurchasesScreen({super.key});

// //   @override
// //   State<PurchasesScreen> createState() => _PurchasesScreenState();
// // }

// // class _PurchasesScreenState extends State<PurchasesScreen> {
// //   final searchController = TextEditingController();

// //   String selectedStatus = 'All';
// //   String selectedBranch = 'All';

// //   final branches = [
// //     'All',
// //     'Coimbatore Branch',
// //     'Salem Branch',
// //     'Chennai Branch',
// //   ];

// //   final statuses = ['All', 'Pending', 'Partially Paid', 'Paid'];

// //   final List<Purchase> purchases = [
// //     Purchase(
// //       purchaseId: 'PUR-2026-001',
// //       supplier: 'Sri Lakshmi Furniture',
// //       supplierPhone: '9876543210',
// //       supplierAddress: 'Gandhipuram, Coimbatore',
// //       invoiceNumber: 'SLF-1025',
// //       branch: 'Coimbatore Branch',
// //       purchaseDate: DateTime(2026, 11, 27),
// //       items: [
// //         PurchaseItem(product: 'Wooden Sofa', quantity: 2, totalAmount: 30000),
// //         PurchaseItem(
// //           product: 'Teak Wood Dining Table',
// //           quantity: 1,
// //           totalAmount: 18000,
// //         ),
// //       ],
// //       paidAmount: 30000,
// //     ),
// //     Purchase(
// //       purchaseId: 'PUR-2026-002',
// //       supplier: 'Royal Furniture House',
// //       supplierPhone: '9876501234',
// //       supplierAddress: 'T Nagar, Chennai',
// //       invoiceNumber: 'RF-204',
// //       branch: 'Chennai Branch',
// //       purchaseDate: DateTime(2026, 11, 25),
// //       items: [
// //         PurchaseItem(product: 'Wooden Cot', quantity: 2, totalAmount: 40000),
// //         PurchaseItem(product: 'Bedside Table', quantity: 2, totalAmount: 10000),
// //       ],
// //       paidAmount: 50010,
// //     ),
// //     Purchase(
// //       purchaseId: 'PUR-2026-003',
// //       supplier: 'Anbu Home Furniture',
// //       supplierPhone: '9123456780',
// //       supplierAddress: 'Salem Main Road, Salem',
// //       invoiceNumber: 'AHF-301',
// //       branch: 'Salem Branch',
// //       purchaseDate: DateTime(2026, 11, 23),
// //       items: [
// //         PurchaseItem(
// //           product: 'Wooden Wardrobe',
// //           quantity: 2,
// //           totalAmount: 36000,
// //         ),
// //         PurchaseItem(product: 'Wooden Chair', quantity: 6, totalAmount: 12000),
// //       ],
// //     ),
// //     Purchase(
// //       purchaseId: 'PUR-2026-004',
// //       supplier: 'Modern Furniture Mart',
// //       supplierPhone: '9988776655',
// //       supplierAddress: 'RS Puram, Coimbatore',
// //       invoiceNumber: 'MFM-410',
// //       branch: 'Coimbatore Branch',
// //       purchaseDate: DateTime(2026, 11, 20),
// //       items: [
// //         PurchaseItem(product: 'Office Table', quantity: 3, totalAmount: 24000),
// //       ],
// //       paidAmount: 10000,
// //     ),
// //   ];

// //   @override
// //   void dispose() {
// //     searchController.dispose();
// //     super.dispose();
// //   }

// //   String money(double value) => '₹${value.toStringAsFixed(2)}';

// //   String date(DateTime value) =>
// //       '${value.day.toString().padLeft(2, '0')}/'
// //       '${value.month.toString().padLeft(2, '0')}/${value.year}';

// //   double get totalPurchase => purchases.fold(0, (sum, p) => sum + p.total);

// //   double get totalPaid => purchases.fold(0, (sum, p) => sum + p.paidAmount);

// //   double get totalPending => purchases.fold(0, (sum, p) => sum + p.balance);

// //   int get pendingCount => purchases.where((p) => p.balance > 0).length;

// //   List<Purchase> get filteredPurchases {
// //     final query = searchController.text.trim().toLowerCase();

// //     return purchases.where((p) {
// //       final searchMatch =
// //           query.isEmpty ||
// //           p.purchaseId.toLowerCase().contains(query) ||
// //           p.supplier.toLowerCase().contains(query) ||
// //           p.invoiceNumber.toLowerCase().contains(query) ||
// //           p.items.any((item) => item.product.toLowerCase().contains(query));

// //       final statusMatch =
// //           selectedStatus == 'All' || p.paymentStatus == selectedStatus;

// //       final branchMatch = selectedBranch == 'All' || p.branch == selectedBranch;

// //       return searchMatch && statusMatch && branchMatch;
// //     }).toList();
// //   }

// //   String generatePurchaseId() {
// //     final year = DateTime.now().year;
// //     return 'PUR-$year-${(purchases.length + 1).toString().padLeft(3, '0')}';
// //   }

// //   Future<void> openForm([Purchase? existing]) async {
// //     final result = await Navigator.push<Purchase>(
// //       context,
// //       MaterialPageRoute(
// //         builder: (_) => PurchaseFormScreen(
// //           existing: existing,
// //           purchaseId: existing?.purchaseId ?? generatePurchaseId(),
// //           branches: branches.where((b) => b != 'All').toList(),
// //         ),
// //       ),
// //     );

// //     if (result == null || !mounted) return;

// //     setState(() {
// //       if (existing == null) {
// //         purchases.add(result);
// //       } else {
// //         final index = purchases.indexOf(existing);
// //         if (index != -1) purchases[index] = result;
// //       }
// //     });
// //   }

// //   Future<void> openDetails(Purchase p) async {
// //     await Navigator.push(
// //       context,
// //       MaterialPageRoute(builder: (_) => PurchaseDetailsScreen(purchase: p)),
// //     );
// //   }

// //   Future<void> openPayment(Purchase p) async {
// //     if (p.balance <= 0) return;

// //     final amount = await Navigator.push<double>(
// //       context,
// //       MaterialPageRoute(builder: (_) => PurchasePaymentScreen(purchase: p)),
// //     );

// //     if (amount == null || !mounted) return;

// //     setState(() => p.paidAmount += amount);
// //   }

// //   Future<void> deletePurchase(Purchase p) async {
// //     final confirm = await showDialog<bool>(
// //       context: context,
// //       builder: (context) => AlertDialog(
// //         title: const Text('Delete Purchase'),
// //         content: Text('Delete ${p.purchaseId}?'),
// //         actions: [
// //           TextButton(
// //             onPressed: () => Navigator.pop(context, false),
// //             child: const Text('Cancel'),
// //           ),
// //           ElevatedButton(
// //             onPressed: () => Navigator.pop(context, true),
// //             style: ElevatedButton.styleFrom(
// //               backgroundColor: AppColors.error,
// //               foregroundColor: Colors.white,
// //             ),
// //             child: const Text('Delete'),
// //           ),
// //         ],
// //       ),
// //     );

// //     if (confirm == true && mounted) {
// //       setState(() => purchases.remove(p));
// //     }
// //   }

// //   @override
// //   Widget build(BuildContext context) {
// //     return Scaffold(
// //       backgroundColor: AppColors.background,
// //       body: SafeArea(
// //         child: LayoutBuilder(
// //           builder: (context, constraints) {
// //             final compact = constraints.maxWidth < 850;

// //             return Padding(
// //               padding: EdgeInsets.all(compact ? 14 : 24),
// //               child: Column(
// //                 crossAxisAlignment: CrossAxisAlignment.start,
// //                 children: [
// //                   _header(compact),
// //                   const SizedBox(height: 20),
// //                   _statistics(compact),
// //                   const SizedBox(height: 20),
// //                   _filters(compact),
// //                   const SizedBox(height: 14),
// //                   Expanded(child: compact ? _mobileList() : _desktopTable()),
// //                 ],
// //               ),
// //             );
// //           },
// //         ),
// //       ),
// //     );
// //   }

// //   Widget _header(bool compact) {
// //     return Row(
// //       crossAxisAlignment: CrossAxisAlignment.center,
// //       children: [
// //         Expanded(
// //           child: Column(
// //             crossAxisAlignment: CrossAxisAlignment.start,
// //             children: [
// //               Text(
// //                 'Purchases',
// //                 style: TextStyle(
// //                   fontSize: compact ? 23 : 29,
// //                   fontWeight: FontWeight.bold,
// //                   color: AppColors.textPrimary,
// //                 ),
// //               ),
// //               const SizedBox(height: 5),
// //               const Text(
// //                 'Manage furniture suppliers and purchase payments',
// //                 style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
// //               ),
// //             ],
// //           ),
// //         ),

// //         const SizedBox(width: 12),

// //         FilledButton.icon(
// //           onPressed: () => openForm(),
// //           icon: const Icon(Icons.add, color: Colors.white, size: 18),
// //           label: Text(
// //             compact ? 'Add' : 'New Purchase',
// //             style: const TextStyle(
// //               color: Colors.white,
// //               fontWeight: FontWeight.w600,
// //             ),
// //           ),
// //           style: FilledButton.styleFrom(
// //             backgroundColor: AppColors.brandGreen,
// //             foregroundColor: Colors.white,
// //             padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
// //             shape: RoundedRectangleBorder(
// //               borderRadius: BorderRadius.circular(9),
// //             ),
// //           ),
// //         ),
// //       ],
// //     );
// //   }

// //   Widget _statistics(bool compact) {
// //     final cards = [
// //       _statCard(
// //         'Total Purchase',
// //         money(totalPurchase),
// //         Icons.shopping_bag_outlined,
// //         AppColors.primaryBlue,
// //       ),
// //       _statCard(
// //         'Amount Paid',
// //         money(totalPaid),
// //         Icons.payments_outlined,
// //         AppColors.success,
// //       ),
// //       _statCard(
// //         'Pending Amount',
// //         money(totalPending),
// //         Icons.account_balance_wallet_outlined,
// //         AppColors.warning,
// //       ),
// //       _statCard(
// //         'Pending Purchases',
// //         '$pendingCount',
// //         Icons.pending_actions,
// //         AppColors.info,
// //       ),
// //     ];

// //     return GridView.count(
// //       crossAxisCount: compact ? 2 : 4,
// //       shrinkWrap: true,
// //       physics: const NeverScrollableScrollPhysics(),
// //       childAspectRatio: compact ? 1.65 : 2.3,
// //       crossAxisSpacing: 10,
// //       mainAxisSpacing: 10,
// //       children: cards,
// //     );
// //   }

// //   Widget _statCard(String title, String value, IconData icon, Color color) {
// //     return Container(
// //       padding: const EdgeInsets.all(13),
// //       decoration: BoxDecoration(
// //         color: AppColors.cardBackground,
// //         borderRadius: BorderRadius.circular(13),
// //         border: Border.all(color: AppColors.border),
// //       ),
// //       child: Column(
// //         crossAxisAlignment: CrossAxisAlignment.start,
// //         mainAxisAlignment: MainAxisAlignment.spaceBetween,
// //         children: [
// //           Row(
// //             children: [
// //               Icon(icon, color: color, size: 19),
// //               const SizedBox(width: 7),
// //               Expanded(
// //                 child: Text(
// //                   title,
// //                   maxLines: 1,
// //                   overflow: TextOverflow.ellipsis,
// //                   style: const TextStyle(
// //                     fontSize: 11,
// //                     color: AppColors.textSecondary,
// //                   ),
// //                 ),
// //               ),
// //             ],
// //           ),
// //           FittedBox(
// //             alignment: Alignment.centerLeft,
// //             child: Text(
// //               value,
// //               style: const TextStyle(
// //                 fontSize: 17,
// //                 fontWeight: FontWeight.bold,
// //                 color: AppColors.textPrimary,
// //               ),
// //             ),
// //           ),
// //         ],
// //       ),
// //     );
// //   }

// //   Widget _filters(bool compact) {
// //     return Wrap(
// //       spacing: 10,
// //       runSpacing: 10,
// //       children: [
// //         SizedBox(
// //           width: compact ? double.infinity : 270,
// //           child: TextField(
// //             controller: searchController,
// //             onChanged: (_) => setState(() {}),
// //             decoration: purchaseDecoration(
// //               'Search supplier, product or invoice',
// //               Icons.search,
// //             ),
// //           ),
// //         ),
// //         _filterDropdown(
// //           'Payment Status',
// //           selectedStatus,
// //           statuses,
// //           (v) => setState(() => selectedStatus = v ?? 'All'),
// //         ),
// //         _filterDropdown(
// //           'Branch',
// //           selectedBranch,
// //           branches,
// //           (v) => setState(() => selectedBranch = v ?? 'All'),
// //         ),
// //       ],
// //     );
// //   }

// //   Widget _filterDropdown(
// //     String label,
// //     String value,
// //     List<String> options,
// //     ValueChanged<String?> onChanged,
// //   ) {
// //     return SizedBox(
// //       width: 165,
// //       child: DropdownButtonFormField<String>(
// //         initialValue: value,
// //         isExpanded: true,
// //         decoration: purchaseDecoration(label, Icons.filter_list),
// //         items: options
// //             .map(
// //               (v) => DropdownMenuItem(
// //                 value: v,
// //                 child: Text(v, overflow: TextOverflow.ellipsis),
// //               ),
// //             )
// //             .toList(),
// //         onChanged: onChanged,
// //       ),
// //     );
// //   }

// //   Widget _desktopTable() {
// //     final rows = filteredPurchases;

// //     if (rows.isEmpty) {
// //       return const Center(child: Text('No purchases found'));
// //     }

// //     return Container(
// //       decoration: BoxDecoration(
// //         color: Colors.white,
// //         borderRadius: BorderRadius.circular(14),
// //         border: Border.all(color: AppColors.border),
// //       ),
// //       child: SingleChildScrollView(
// //         child: SingleChildScrollView(
// //           scrollDirection: Axis.horizontal,
// //           child: DataTable(
// //             headingRowColor: WidgetStateProperty.all(
// //               AppColors.lightBlueBackground,
// //             ),
// //             columnSpacing: 22,
// //             columns: const [
// //               DataColumn(label: Text('Purchase ID')),
// //               DataColumn(label: Text('Supplier')),
// //               DataColumn(label: Text('Invoice No.')),
// //               DataColumn(label: Text('Products')),
// //               DataColumn(label: Text('Date')),
// //               DataColumn(label: Text('Total')),
// //               DataColumn(label: Text('Paid')),
// //               DataColumn(label: Text('Pending')),
// //               DataColumn(label: Text('Status')),
// //               DataColumn(label: Text('Actions')),
// //             ],
// //             rows: rows.map((p) {
// //               return DataRow(
// //                 cells: [
// //                   DataCell(Text(p.purchaseId)),
// //                   DataCell(
// //                     SizedBox(
// //                       width: 140,
// //                       child: Text(p.supplier, overflow: TextOverflow.ellipsis),
// //                     ),
// //                   ),
// //                   DataCell(Text(p.invoiceNumber)),
// //                   DataCell(
// //                     SizedBox(
// //                       width: 130,
// //                       child: Text(
// //                         p.items.map((i) => i.product).join(', '),
// //                         maxLines: 2,
// //                         overflow: TextOverflow.ellipsis,
// //                       ),
// //                     ),
// //                   ),
// //                   DataCell(Text(date(p.purchaseDate))),
// //                   DataCell(Text(money(p.total))),
// //                   DataCell(Text(money(p.paidAmount))),
// //                   DataCell(Text(money(p.balance))),
// //                   DataCell(_statusBadge(p.paymentStatus)),
// //                   DataCell(
// //                     Row(
// //                       mainAxisSize: MainAxisSize.min,
// //                       children: [
// //                         IconButton(
// //                           tooltip: 'View',
// //                           onPressed: () => openDetails(p),
// //                           icon: const Icon(Icons.visibility_outlined),
// //                         ),
// //                         IconButton(
// //                           tooltip: 'Edit',
// //                           onPressed: () => openForm(p),
// //                           icon: const Icon(Icons.edit_outlined),
// //                         ),
// //                         IconButton(
// //                           tooltip: 'Record Payment',
// //                           onPressed: p.balance > 0
// //                               ? () => openPayment(p)
// //                               : null,
// //                           icon: const Icon(Icons.payments_outlined),
// //                         ),
// //                         IconButton(
// //                           tooltip: 'Delete',
// //                           onPressed: () => deletePurchase(p),
// //                           icon: const Icon(
// //                             Icons.delete_outline,
// //                             color: AppColors.error,
// //                           ),
// //                         ),
// //                       ],
// //                     ),
// //                   ),
// //                 ],
// //               );
// //             }).toList(),
// //           ),
// //         ),
// //       ),
// //     );
// //   }

// //   Widget _mobileList() {
// //     final rows = filteredPurchases;

// //     if (rows.isEmpty) {
// //       return const Center(child: Text('No purchases found'));
// //     }

// //     return ListView.builder(
// //       itemCount: rows.length,
// //       itemBuilder: (context, index) {
// //         final p = rows[index];

// //         return Card(
// //           color: Colors.white,
// //           margin: const EdgeInsets.only(bottom: 11),
// //           shape: RoundedRectangleBorder(
// //             borderRadius: BorderRadius.circular(13),
// //           ),
// //           child: Padding(
// //             padding: const EdgeInsets.all(13),
// //             child: Column(
// //               crossAxisAlignment: CrossAxisAlignment.start,
// //               children: [
// //                 Row(
// //                   children: [
// //                     Expanded(
// //                       child: Text(
// //                         p.purchaseId,
// //                         style: const TextStyle(
// //                           fontWeight: FontWeight.bold,
// //                           color: AppColors.primaryBlue,
// //                         ),
// //                       ),
// //                     ),
// //                     _statusBadge(p.paymentStatus),
// //                   ],
// //                 ),
// //                 const SizedBox(height: 8),
// //                 Text(
// //                   p.supplier,
// //                   style: const TextStyle(fontWeight: FontWeight.w600),
// //                 ),
// //                 Text(
// //                   'Invoice: ${p.invoiceNumber}',
// //                   style: const TextStyle(
// //                     color: AppColors.textSecondary,
// //                     fontSize: 12,
// //                   ),
// //                 ),
// //                 Text(
// //                   '${p.branch} • ${date(p.purchaseDate)}',
// //                   style: const TextStyle(
// //                     color: AppColors.textSecondary,
// //                     fontSize: 12,
// //                   ),
// //                 ),
// //                 const Divider(height: 20),
// //                 ...p.items.map(
// //                   (item) => Padding(
// //                     padding: const EdgeInsets.symmetric(vertical: 3),
// //                     child: Row(
// //                       children: [
// //                         Expanded(child: Text(item.product)),
// //                         Text('Qty: ${item.quantity.toStringAsFixed(0)}'),
// //                         const SizedBox(width: 12),
// //                         Text(money(item.totalAmount)),
// //                       ],
// //                     ),
// //                   ),
// //                 ),
// //                 const Divider(height: 20),
// //                 Row(
// //                   children: [
// //                     Expanded(child: _mobileAmount('Total', p.total)),
// //                     Expanded(child: _mobileAmount('Paid', p.paidAmount)),
// //                     Expanded(child: _mobileAmount('Pending', p.balance)),
// //                   ],
// //                 ),
// //                 const SizedBox(height: 8),
// //                 Wrap(
// //                   alignment: WrapAlignment.end,
// //                   children: [
// //                     TextButton.icon(
// //                       onPressed: () => openDetails(p),
// //                       icon: const Icon(Icons.visibility_outlined),
// //                       label: const Text('View'),
// //                     ),
// //                     TextButton.icon(
// //                       onPressed: () => openForm(p),
// //                       icon: const Icon(Icons.edit_outlined),
// //                       label: const Text('Edit'),
// //                     ),
// //                     if (p.balance > 0)
// //                       TextButton.icon(
// //                         onPressed: () => openPayment(p),
// //                         icon: const Icon(Icons.payments_outlined),
// //                         label: const Text('Pay'),
// //                       ),
// //                     TextButton.icon(
// //                       onPressed: () => deletePurchase(p),
// //                       icon: const Icon(Icons.delete_outline),
// //                       label: const Text('Delete'),
// //                     ),
// //                   ],
// //                 ),
// //               ],
// //             ),
// //           ),
// //         );
// //       },
// //     );
// //   }

// //   Widget _mobileAmount(String label, double amount) {
// //     return Column(
// //       crossAxisAlignment: CrossAxisAlignment.start,
// //       children: [
// //         Text(
// //           label,
// //           style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
// //         ),
// //         const SizedBox(height: 4),
// //         FittedBox(
// //           child: Text(
// //             money(amount),
// //             style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
// //           ),
// //         ),
// //       ],
// //     );
// //   }

// //   Widget _statusBadge(String status) {
// //     final Color color;

// //     switch (status) {
// //       case 'Paid':
// //         color = AppColors.success;
// //         break;
// //       case 'Partially Paid':
// //         color = AppColors.warning;
// //         break;
// //       default:
// //         color = AppColors.textSecondary;
// //     }

// //     return Container(
// //       padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
// //       decoration: BoxDecoration(
// //         color: color.withValues(alpha: 0.12),
// //         borderRadius: BorderRadius.circular(20),
// //       ),
// //       child: Text(
// //         status,
// //         style: TextStyle(
// //           color: color,
// //           fontSize: 11,
// //           fontWeight: FontWeight.w600,
// //         ),
// //       ),
// //     );
// //   }
// // }

// // // ============================================================
// // // ADD / EDIT PURCHASE FORM
// // // ============================================================

// // class PurchaseFormScreen extends StatefulWidget {
// //   final Purchase? existing;
// //   final List<String> branches;
// //   final String purchaseId;

// //   const PurchaseFormScreen({
// //     super.key,
// //     this.existing,
// //     required this.branches,
// //     required this.purchaseId,
// //   });

// //   @override
// //   State<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
// // }

// // class _PurchaseFormScreenState extends State<PurchaseFormScreen> {
// //   final formKey = GlobalKey<FormState>();

// //   final supplierController = TextEditingController();
// //   final phoneController = TextEditingController();
// //   final addressController = TextEditingController();
// //   final invoiceController = TextEditingController();
// //   final notesController = TextEditingController();

// //   late List<PurchaseItem> items;
// //   late String branch;
// //   late DateTime purchaseDate;

// //   @override
// //   void initState() {
// //     super.initState();

// //     final p = widget.existing;

// //     supplierController.text = p?.supplier ?? '';
// //     phoneController.text = p?.supplierPhone ?? '';
// //     addressController.text = p?.supplierAddress ?? '';
// //     invoiceController.text = p?.invoiceNumber ?? '';
// //     notesController.text = p?.notes ?? '';

// //     items =
// //         p?.items.map((i) => i.copy()).toList() ??
// //         [PurchaseItem(product: '', quantity: 1, totalAmount: 0)];

// //     branch =
// //         p?.branch ?? (widget.branches.isNotEmpty ? widget.branches.first : '');

// //     purchaseDate = p?.purchaseDate ?? DateTime.now();
// //   }

// //   @override
// //   void dispose() {
// //     supplierController.dispose();
// //     phoneController.dispose();
// //     addressController.dispose();
// //     invoiceController.dispose();
// //     notesController.dispose();
// //     super.dispose();
// //   }

// //   String money(double v) => '₹${v.toStringAsFixed(2)}';

// //   String date(DateTime v) =>
// //       '${v.day.toString().padLeft(2, '0')}/'
// //       '${v.month.toString().padLeft(2, '0')}/${v.year}';

// //   double get total => items.fold(0, (sum, item) => sum + item.totalAmount);

// //   Future<void> pickPurchaseDate() async {
// //     final picked = await showDatePicker(
// //       context: context,
// //       initialDate: purchaseDate,
// //       firstDate: DateTime(2020),
// //       lastDate: DateTime(2035),
// //     );

// //     if (picked != null) {
// //       setState(() => purchaseDate = picked);
// //     }
// //   }

// //   void savePurchase() {
// //     if (!formKey.currentState!.validate()) return;

// //     if (items.any(
// //       (i) => i.product.trim().isEmpty || i.quantity <= 0 || i.totalAmount <= 0,
// //     )) {
// //       ScaffoldMessenger.of(context).showSnackBar(
// //         const SnackBar(content: Text('Please enter valid product details.')),
// //       );
// //       return;
// //     }

// //     final old = widget.existing;

// //     final result = Purchase(
// //       purchaseId: widget.purchaseId,
// //       supplier: supplierController.text.trim(),
// //       supplierPhone: phoneController.text.trim(),
// //       supplierAddress: addressController.text.trim(),
// //       invoiceNumber: invoiceController.text.trim(),
// //       branch: branch,
// //       purchaseDate: purchaseDate,
// //       items: items.map((i) => i.copy()).toList(),
// //       paidAmount: old?.paidAmount ?? 0,
// //       notes: notesController.text.trim(),
// //     );

// //     Navigator.pop(context, result);
// //   }

// //   @override
// //   Widget build(BuildContext context) {
// //     final editing = widget.existing != null;

// //     return Scaffold(
// //       backgroundColor: AppColors.background,
// //       appBar: AppBar(
// //         backgroundColor: AppColors.primaryBlue,
// //         foregroundColor: Colors.white,
// //         title: Text(editing ? 'Edit Purchase' : 'New Purchase'),
// //       ),
// //       body: Form(
// //         key: formKey,
// //         child: LayoutBuilder(
// //           builder: (context, constraints) {
// //             final compact = constraints.maxWidth < 700;

// //             return Column(
// //               children: [
// //                 Expanded(
// //                   child: SingleChildScrollView(
// //                     padding: EdgeInsets.all(compact ? 14 : 24),
// //                     child: Center(
// //                       child: ConstrainedBox(
// //                         constraints: const BoxConstraints(maxWidth: 1050),
// //                         child: Column(
// //                           crossAxisAlignment: CrossAxisAlignment.start,
// //                           children: [
// //                             purchaseHero(
// //                               icon: Icons.shopping_bag_outlined,
// //                               title: editing
// //                                   ? 'Edit Purchase'
// //                                   : 'Create Purchase',
// //                               subtitle:
// //                                   'Enter supplier and purchase information',
// //                             ),
// //                             const SizedBox(height: 22),

// //                             // SUPPLIER DETAILS
// //                             purchaseSection(
// //                               icon: Icons.store_outlined,
// //                               title: 'Supplier Details',
// //                               subtitle:
// //                                   'Enter supplier and invoice information',
// //                               child: Column(
// //                                 children: [
// //                                   _responsiveFields(
// //                                     compact,
// //                                     _textField(
// //                                       supplierController,
// //                                       'Supplier / Shop Name *',
// //                                       Icons.store_outlined,
// //                                       required: true,
// //                                     ),
// //                                     _textField(
// //                                       phoneController,
// //                                       'Contact Number',
// //                                       Icons.phone_outlined,
// //                                       keyboard: TextInputType.phone,
// //                                     ),
// //                                   ),
// //                                   const SizedBox(height: 15),
// //                                   _textField(
// //                                     addressController,
// //                                     'Supplier Address',
// //                                     Icons.location_on_outlined,
// //                                     maxLines: 2,
// //                                   ),
// //                                   const SizedBox(height: 15),
// //                                   _responsiveFields(
// //                                     compact,
// //                                     _textField(
// //                                       invoiceController,
// //                                       'Supplier Invoice Number',
// //                                       Icons.receipt_long_outlined,
// //                                     ),
// //                                     _branchDropdown(),
// //                                   ),
// //                                   const SizedBox(height: 15),
// //                                   _dateField(),
// //                                   const SizedBox(height: 15),
// //                                   _purchaseIdField(),
// //                                 ],
// //                               ),
// //                             ),

// //                             // PRODUCTS
// //                             purchaseSection(
// //                               icon: Icons.chair_outlined,
// //                               title: 'Purchase Products',
// //                               subtitle:
// //                                   'Add the products purchased from supplier',
// //                               child: Column(
// //                                 children: [
// //                                   ...items.asMap().entries.map((entry) {
// //                                     final index = entry.key;
// //                                     final item = entry.value;

// //                                     return _productCard(index, item, compact);
// //                                   }),
// //                                   const SizedBox(height: 10),
// //                                   SizedBox(
// //                                     width: double.infinity,
// //                                     child: OutlinedButton.icon(
// //                                       onPressed: () {
// //                                         setState(() {
// //                                           items.add(
// //                                             PurchaseItem(
// //                                               product: '',
// //                                               quantity: 1,
// //                                               totalAmount: 0,
// //                                             ),
// //                                           );
// //                                         });
// //                                       },
// //                                       icon: const Icon(Icons.add),
// //                                       label: const Text('Add Another Product'),
// //                                       style: OutlinedButton.styleFrom(
// //                                         foregroundColor: AppColors.primaryBlue,
// //                                         side: const BorderSide(
// //                                           color: AppColors.primaryBlue,
// //                                         ),
// //                                         padding: const EdgeInsets.symmetric(
// //                                           vertical: 14,
// //                                         ),
// //                                       ),
// //                                     ),
// //                                   ),
// //                                 ],
// //                               ),
// //                             ),

// //                             // AMOUNT SUMMARY
// //                             purchaseSection(
// //                               icon: Icons.account_balance_wallet_outlined,
// //                               title: 'Purchase Amount Summary',
// //                               subtitle: 'Review the purchase total and balance',
// //                               child: Column(
// //                                 children: [
// //                                   _summaryRow(
// //                                     'Total Products',
// //                                     '${items.length}',
// //                                   ),
// //                                   _summaryRow(
// //                                     'Total Purchase Amount',
// //                                     money(total),
// //                                     bold: true,
// //                                   ),
// //                                   if (widget.existing != null) ...[
// //                                     const Divider(height: 25),
// //                                     _summaryRow(
// //                                       'Already Paid',
// //                                       money(widget.existing!.paidAmount),
// //                                     ),
// //                                     _summaryRow(
// //                                       'Pending Amount',
// //                                       money(
// //                                         (total - widget.existing!.paidAmount)
// //                                             .clamp(0, double.infinity)
// //                                             .toDouble(),
// //                                       ),
// //                                       bold: true,
// //                                       color: AppColors.warning,
// //                                     ),
// //                                   ],
// //                                 ],
// //                               ),
// //                             ),

// //                             // NOTES
// //                             purchaseSection(
// //                               icon: Icons.notes_outlined,
// //                               title: 'Additional Notes',
// //                               subtitle: 'Add any additional purchase remarks',
// //                               child: TextFormField(
// //                                 controller: notesController,
// //                                 maxLines: 3,
// //                                 decoration: purchaseDecoration(
// //                                   'Enter notes (optional)',
// //                                   Icons.edit_note_outlined,
// //                                 ),
// //                               ),
// //                             ),
// //                           ],
// //                         ),
// //                       ),
// //                     ),
// //                   ),
// //                 ),
// //                 _footer(editing),
// //               ],
// //             );
// //           },
// //         ),
// //       ),
// //     );
// //   }

// //   Widget _responsiveFields(bool compact, Widget first, Widget second) {
// //     if (compact) {
// //       return Column(children: [first, const SizedBox(height: 15), second]);
// //     }

// //     return Row(
// //       crossAxisAlignment: CrossAxisAlignment.start,
// //       children: [
// //         Expanded(child: first),
// //         const SizedBox(width: 15),
// //         Expanded(child: second),
// //       ],
// //     );
// //   }

// //   Widget _textField(
// //     TextEditingController controller,
// //     String label,
// //     IconData icon, {
// //     TextInputType keyboard = TextInputType.text,
// //     int maxLines = 1,
// //     bool required = false,
// //   }) {
// //     return TextFormField(
// //       controller: controller,
// //       keyboardType: keyboard,
// //       maxLines: maxLines,
// //       decoration: purchaseDecoration(label, icon),
// //       validator: required
// //           ? (v) =>
// //                 v == null || v.trim().isEmpty ? 'This field is required' : null
// //           : null,
// //     );
// //   }

// //   Widget _branchDropdown() {
// //     return DropdownButtonFormField<String>(
// //       initialValue: branch.isEmpty ? null : branch,
// //       isExpanded: true,
// //       decoration: purchaseDecoration(
// //         'Purchase Branch *',
// //         Icons.business_outlined,
// //       ),
// //       items: widget.branches
// //           .map((b) => DropdownMenuItem(value: b, child: Text(b)))
// //           .toList(),
// //       validator: (v) => v == null || v.isEmpty ? 'Select a branch' : null,
// //       onChanged: (v) {
// //         setState(() => branch = v ?? branch);
// //       },
// //     );
// //   }

// //   Widget _dateField() {
// //     return InkWell(
// //       onTap: pickPurchaseDate,
// //       child: InputDecorator(
// //         decoration: purchaseDecoration(
// //           'Purchase Date',
// //           Icons.calendar_month_outlined,
// //         ),
// //         child: Row(
// //           children: [
// //             Expanded(
// //               child: Text(
// //                 date(purchaseDate),
// //                 style: const TextStyle(fontSize: 14),
// //               ),
// //             ),
// //             const Icon(
// //               Icons.calendar_today_outlined,
// //               size: 18,
// //               color: AppColors.primaryBlue,
// //             ),
// //           ],
// //         ),
// //       ),
// //     );
// //   }

// //   Widget _purchaseIdField() {
// //     return TextFormField(
// //       initialValue: widget.purchaseId,
// //       readOnly: true,
// //       decoration: purchaseDecoration('Purchase ID', Icons.receipt_outlined),
// //     );
// //   }

// //   Widget _productCard(int index, PurchaseItem item, bool compact) {
// //     return Container(
// //       width: double.infinity,
// //       margin: const EdgeInsets.only(bottom: 14),
// //       padding: const EdgeInsets.all(14),
// //       decoration: BoxDecoration(
// //         color: AppColors.background,
// //         borderRadius: BorderRadius.circular(12),
// //         border: Border.all(color: AppColors.border),
// //       ),
// //       child: Column(
// //         crossAxisAlignment: CrossAxisAlignment.start,
// //         children: [
// //           Row(
// //             children: [
// //               Expanded(
// //                 child: Text(
// //                   'Product ${index + 1}',
// //                   style: const TextStyle(
// //                     color: AppColors.primaryBlue,
// //                     fontWeight: FontWeight.bold,
// //                     fontSize: 14,
// //                   ),
// //                 ),
// //               ),
// //               IconButton(
// //                 tooltip: 'Remove Product',
// //                 onPressed: items.length > 1
// //                     ? () => setState(() => items.removeAt(index))
// //                     : null,
// //                 icon: const Icon(Icons.delete_outline, color: AppColors.error),
// //               ),
// //             ],
// //           ),
// //           const SizedBox(height: 10),
// //           TextFormField(
// //             key: ValueKey('product-$index'),
// //             initialValue: item.product,
// //             decoration: purchaseDecoration(
// //               'Product Name *',
// //               Icons.chair_outlined,
// //             ),
// //             onChanged: (v) => item.product = v,
// //             validator: (v) =>
// //                 v == null || v.trim().isEmpty ? 'Enter product name' : null,
// //           ),
// //           const SizedBox(height: 14),
// //           _responsiveFields(
// //             compact,
// //             _numberField(
// //               'Quantity *',
// //               item.quantity,
// //               'quantity-$index',
// //               (v) => item.quantity = v,
// //             ),
// //             _numberField(
// //               'Product Total Amount *',
// //               item.totalAmount,
// //               'amount-$index',
// //               (v) => item.totalAmount = v,
// //             ),
// //           ),
// //           const SizedBox(height: 12),
// //           Align(
// //             alignment: Alignment.centerRight,
// //             child: Text(
// //               'Product Total: ${money(item.totalAmount)}',
// //               style: const TextStyle(
// //                 color: AppColors.primaryBlue,
// //                 fontWeight: FontWeight.bold,
// //                 fontSize: 14,
// //               ),
// //             ),
// //           ),
// //         ],
// //       ),
// //     );
// //   }

// //   Widget _numberField(
// //     String label,
// //     double value,
// //     String fieldKey,
// //     ValueChanged<double> onChanged,
// //   ) {
// //     return TextFormField(
// //       key: ValueKey(fieldKey),
// //       initialValue: value.toString(),
// //       keyboardType: const TextInputType.numberWithOptions(decimal: true),
// //       decoration: purchaseDecoration(label, Icons.numbers_outlined),
// //       onChanged: (v) {
// //         onChanged(double.tryParse(v) ?? 0);
// //         setState(() {});
// //       },
// //       validator: (v) {
// //         final number = double.tryParse(v ?? '');
// //         if (number == null || number <= 0) {
// //           return 'Enter a valid amount';
// //         }
// //         return null;
// //       },
// //     );
// //   }

// //   Widget _summaryRow(
// //     String label,
// //     String value, {
// //     bool bold = false,
// //     Color? color,
// //   }) {
// //     return Padding(
// //       padding: const EdgeInsets.symmetric(vertical: 8),
// //       child: Row(
// //         children: [
// //           Expanded(
// //             child: Text(
// //               label,
// //               style: TextStyle(
// //                 color: AppColors.textSecondary,
// //                 fontWeight: bold ? FontWeight.bold : FontWeight.normal,
// //               ),
// //             ),
// //           ),
// //           Text(
// //             value,
// //             style: TextStyle(
// //               color:
// //                   color ??
// //                   (bold ? AppColors.primaryBlue : AppColors.textPrimary),
// //               fontWeight: bold ? FontWeight.bold : FontWeight.w500,
// //               fontSize: bold ? 17 : 14,
// //             ),
// //           ),
// //         ],
// //       ),
// //     );
// //   }

// //   Widget _footer(bool editing) {
// //     return Container(
// //       width: double.infinity,
// //       padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
// //       decoration: BoxDecoration(
// //         color: Colors.white,
// //         border: Border(top: BorderSide(color: AppColors.border)),
// //       ),
// //       child: Center(
// //         child: Wrap(
// //           alignment: WrapAlignment.center,
// //           spacing: 12,
// //           runSpacing: 10,
// //           children: [
// //             purchaseFooterButton(
// //               text: 'Cancel',
// //               primary: false,
// //               onPressed: () => Navigator.pop(context),
// //             ),
// //             purchaseFooterButton(
// //               text: editing ? 'Save Changes' : 'Create Purchase',
// //               primary: true,
// //               icon: Icons.save_outlined,
// //               onPressed: savePurchase,
// //             ),
// //           ],
// //         ),
// //       ),
// //     );
// //   }
// // }

// // // ============================================================
// // // PURCHASE DETAILS SCREEN
// // // ============================================================

// // class PurchaseDetailsScreen extends StatelessWidget {
// //   final Purchase purchase;

// //   const PurchaseDetailsScreen({super.key, required this.purchase});

// //   String money(double v) => '₹${v.toStringAsFixed(2)}';

// //   String date(DateTime v) =>
// //       '${v.day.toString().padLeft(2, '0')}/'
// //       '${v.month.toString().padLeft(2, '0')}/${v.year}';

// //   @override
// //   Widget build(BuildContext context) {
// //     final p = purchase;

// //     return Scaffold(
// //       backgroundColor: AppColors.background,
// //       appBar: AppBar(
// //         backgroundColor: AppColors.primaryBlue,
// //         foregroundColor: Colors.white,
// //         title: const Text('Purchase Details'),
// //       ),
// //       body: LayoutBuilder(
// //         builder: (context, constraints) {
// //           final compact = constraints.maxWidth < 700;

// //           return Center(
// //             child: ConstrainedBox(
// //               constraints: const BoxConstraints(maxWidth: 1050),
// //               child: ListView(
// //                 padding: EdgeInsets.all(compact ? 14 : 24),
// //                 children: [
// //                   purchaseHero(
// //                     icon: Icons.receipt_long_outlined,
// //                     title: 'Purchase Details',
// //                     subtitle: 'View complete supplier purchase information',
// //                   ),
// //                   const SizedBox(height: 22),
// //                   purchaseSection(
// //                     icon: Icons.store_outlined,
// //                     title: 'Supplier Information',
// //                     subtitle: 'Supplier and invoice details',
// //                     child: Column(
// //                       children: [
// //                         _detailRow('Purchase ID', p.purchaseId),
// //                         _detailRow('Supplier / Shop Name', p.supplier),
// //                         _detailRow('Contact Number', p.supplierPhone),
// //                         _detailRow('Supplier Address', p.supplierAddress),
// //                         _detailRow('Invoice Number', p.invoiceNumber),
// //                         _detailRow('Branch', p.branch),
// //                         _detailRow('Purchase Date', date(p.purchaseDate)),
// //                       ],
// //                     ),
// //                   ),
// //                   purchaseSection(
// //                     icon: Icons.chair_outlined,
// //                     title: 'Purchased Products',
// //                     subtitle: 'Products included in this purchase',
// //                     child: Column(
// //                       children: [
// //                         ...p.items.asMap().entries.map((entry) {
// //                           final index = entry.key;
// //                           final item = entry.value;

// //                           return Container(
// //                             width: double.infinity,
// //                             margin: const EdgeInsets.only(bottom: 12),
// //                             padding: const EdgeInsets.all(14),
// //                             decoration: BoxDecoration(
// //                               color: AppColors.background,
// //                               borderRadius: BorderRadius.circular(10),
// //                               border: Border.all(color: AppColors.border),
// //                             ),
// //                             child: Column(
// //                               children: [
// //                                 _detailRow(
// //                                   'Product ${index + 1}',
// //                                   item.product,
// //                                   bold: true,
// //                                 ),
// //                                 _detailRow(
// //                                   'Quantity',
// //                                   item.quantity.toStringAsFixed(0),
// //                                 ),
// //                                 _detailRow(
// //                                   'Product Total',
// //                                   money(item.totalAmount),
// //                                   bold: true,
// //                                 ),
// //                               ],
// //                             ),
// //                           );
// //                         }),
// //                       ],
// //                     ),
// //                   ),
// //                   purchaseSection(
// //                     icon: Icons.account_balance_wallet_outlined,
// //                     title: 'Payment Summary',
// //                     subtitle: 'Purchase amount and payment status',
// //                     child: Column(
// //                       children: [
// //                         _detailRow(
// //                           'Total Purchase Amount',
// //                           money(p.total),
// //                           bold: true,
// //                         ),
// //                         _detailRow('Amount Paid', money(p.paidAmount)),
// //                         _detailRow(
// //                           'Pending Amount',
// //                           money(p.balance),
// //                           bold: true,
// //                         ),
// //                         _detailRow(
// //                           'Payment Status',
// //                           p.paymentStatus,
// //                           bold: true,
// //                         ),
// //                       ],
// //                     ),
// //                   ),
// //                   if (p.notes.isNotEmpty)
// //                     purchaseSection(
// //                       icon: Icons.notes_outlined,
// //                       title: 'Additional Notes',
// //                       subtitle: 'Purchase remarks',
// //                       child: Text(p.notes),
// //                     ),
// //                   Center(
// //                     child: purchaseFooterButton(
// //                       text: 'Back to Purchases',
// //                       primary: true,
// //                       icon: Icons.arrow_back,
// //                       onPressed: () => Navigator.pop(context),
// //                     ),
// //                   ),
// //                 ],
// //               ),
// //             ),
// //           );
// //         },
// //       ),
// //     );
// //   }

// //   Widget _detailRow(String label, String value, {bool bold = false}) {
// //     return Padding(
// //       padding: const EdgeInsets.symmetric(vertical: 8),
// //       child: Row(
// //         children: [
// //           Expanded(
// //             child: Text(
// //               label,
// //               style: TextStyle(
// //                 color: AppColors.textSecondary,
// //                 fontWeight: bold ? FontWeight.bold : FontWeight.normal,
// //               ),
// //             ),
// //           ),
// //           const SizedBox(width: 10),
// //           Flexible(
// //             child: Text(
// //               value,
// //               textAlign: TextAlign.end,
// //               style: TextStyle(
// //                 color: bold ? AppColors.primaryBlue : AppColors.textPrimary,
// //                 fontWeight: bold ? FontWeight.bold : FontWeight.w500,
// //               ),
// //             ),
// //           ),
// //         ],
// //       ),
// //     );
// //   }
// // }

// // // ============================================================
// // // RECORD SUPPLIER PAYMENT
// // // ============================================================

// // class PurchasePaymentScreen extends StatefulWidget {
// //   final Purchase purchase;

// //   const PurchasePaymentScreen({super.key, required this.purchase});

// //   @override
// //   State<PurchasePaymentScreen> createState() => _PurchasePaymentScreenState();
// // }

// // class _PurchasePaymentScreenState extends State<PurchasePaymentScreen> {
// //   final formKey = GlobalKey<FormState>();
// //   final amountController = TextEditingController();

// //   @override
// //   void dispose() {
// //     amountController.dispose();
// //     super.dispose();
// //   }

// //   String money(double v) => '₹${v.toStringAsFixed(2)}';

// //   void savePayment() {
// //     if (!formKey.currentState!.validate()) return;

// //     final amount = double.tryParse(amountController.text.trim());

// //     if (amount == null || amount <= 0 || amount > widget.purchase.balance) {
// //       return;
// //     }

// //     Navigator.pop(context, amount);
// //   }

// //   @override
// //   Widget build(BuildContext context) {
// //     final p = widget.purchase;

// //     return Scaffold(
// //       backgroundColor: AppColors.background,
// //       appBar: AppBar(
// //         backgroundColor: AppColors.primaryBlue,
// //         foregroundColor: Colors.white,
// //         title: const Text('Record Supplier Payment'),
// //       ),
// //       body: Form(
// //         key: formKey,
// //         child: LayoutBuilder(
// //           builder: (context, constraints) {
// //             final compact = constraints.maxWidth < 700;

// //             return SingleChildScrollView(
// //               padding: EdgeInsets.all(compact ? 14 : 24),
// //               child: Center(
// //                 child: ConstrainedBox(
// //                   constraints: const BoxConstraints(maxWidth: 850),
// //                   child: Column(
// //                     crossAxisAlignment: CrossAxisAlignment.start,
// //                     children: [
// //                       purchaseHero(
// //                         icon: Icons.payments_outlined,
// //                         title: 'Record Payment',
// //                         subtitle: 'Enter the payment details for this supplier',
// //                       ),
// //                       const SizedBox(height: 22),

// //                       // PURCHASE INFORMATION
// //                       purchaseSection(
// //                         icon: Icons.receipt_long_outlined,
// //                         title: 'Purchase Information',
// //                         subtitle: 'Purchase and supplier details',
// //                         child: Column(
// //                           children: [
// //                             _summaryRow('Purchase ID', p.purchaseId),
// //                             _summaryRow('Supplier Name', p.supplier),
// //                             _summaryRow('Invoice Number', p.invoiceNumber),
// //                             _summaryRow('Branch', p.branch),
// //                           ],
// //                         ),
// //                       ),

// //                       // PAYMENT SUMMARY
// //                       purchaseSection(
// //                         icon: Icons.account_balance_wallet_outlined,
// //                         title: 'Payment Summary',
// //                         subtitle: 'Review purchase payment status',
// //                         child: Column(
// //                           children: [
// //                             _summaryRow('Purchase Total', money(p.total)),
// //                             _summaryRow('Already Paid', money(p.paidAmount)),
// //                             _summaryRow(
// //                               'Pending Amount',
// //                               money(p.balance),
// //                               highlight: true,
// //                             ),
// //                           ],
// //                         ),
// //                       ),
// //                       // PAYMENT FORM
// //                       purchaseSection(
// //                         icon: Icons.payment_outlined,
// //                         title: 'Payment Information',
// //                         subtitle: 'Enter the amount you are paying now',
// //                         child: Column(
// //                           crossAxisAlignment: CrossAxisAlignment.start,
// //                           children: [
// //                             TextFormField(
// //                               controller: amountController,
// //                               keyboardType:
// //                                   const TextInputType.numberWithOptions(
// //                                     decimal: true,
// //                                   ),
// //                               decoration:
// //                                   purchaseDecoration(
// //                                     'Payment Amount *',
// //                                     Icons.currency_rupee,
// //                                   ).copyWith(
// //                                     hintText: 'Enter payment amount',
// //                                     helperText:
// //                                         'Maximum payable: ${money(p.balance)}',
// //                                   ),
// //                               validator: (value) {
// //                                 final amount = double.tryParse(
// //                                   value?.trim() ?? '',
// //                                 );

// //                                 if (amount == null || amount <= 0) {
// //                                   return 'Enter a valid payment amount';
// //                                 }

// //                                 if (amount > p.balance) {
// //                                   return 'Cannot exceed pending amount';
// //                                 }

// //                                 return null;
// //                               },
// //                             ),
// //                             const SizedBox(height: 16),
// //                             Container(
// //                               width: double.infinity,
// //                               padding: const EdgeInsets.all(14),
// //                               decoration: BoxDecoration(
// //                                 color: AppColors.lightBlueBackground,
// //                                 borderRadius: BorderRadius.circular(10),
// //                               ),
// //                               child: Column(
// //                                 crossAxisAlignment: CrossAxisAlignment.start,
// //                                 children: [
// //                                   const Text(
// //                                     'Balance After Payment',
// //                                     style: TextStyle(
// //                                       color: AppColors.textSecondary,
// //                                       fontSize: 12,
// //                                     ),
// //                                   ),
// //                                   const SizedBox(height: 6),
// //                                   ValueListenableBuilder<TextEditingValue>(
// //                                     valueListenable: amountController,
// //                                     builder: (context, value, child) {
// //                                       final amount =
// //                                           double.tryParse(value.text) ?? 0;

// //                                       final remaining = (p.balance - amount)
// //                                           .clamp(0, double.infinity)
// //                                           .toDouble();

// //                                       return Text(
// //                                         money(remaining),
// //                                         style: const TextStyle(
// //                                           color: AppColors.primaryBlue,
// //                                           fontSize: 21,
// //                                           fontWeight: FontWeight.bold,
// //                                         ),
// //                                       );
// //                                     },
// //                                   ),
// //                                 ],
// //                               ),
// //                             ),
// //                           ],
// //                         ),
// //                       ),

// //                       // BUTTONS
// //                       Center(
// //                         child: Wrap(
// //                           alignment: WrapAlignment.center,
// //                           spacing: 12,
// //                           runSpacing: 10,
// //                           children: [
// //                             purchaseFooterButton(
// //                               text: 'Cancel',
// //                               primary: false,
// //                               onPressed: () => Navigator.pop(context),
// //                             ),
// //                             purchaseFooterButton(
// //                               text: 'Save Payment',
// //                               primary: true,
// //                               icon: Icons.save_outlined,
// //                               onPressed: savePayment,
// //                             ),
// //                           ],
// //                         ),
// //                       ),
// //                     ],
// //                   ),
// //                 ),
// //               ),
// //             );
// //           },
// //         ),
// //       ),
// //     );
// //   }

// //   Widget _summaryRow(String label, String value, {bool highlight = false}) {
// //     return Padding(
// //       padding: const EdgeInsets.symmetric(vertical: 8),
// //       child: Row(
// //         children: [
// //           Expanded(
// //             child: Text(
// //               label,
// //               style: const TextStyle(color: AppColors.textSecondary),
// //             ),
// //           ),
// //           Text(
// //             value,
// //             style: TextStyle(
// //               color: highlight ? AppColors.warning : AppColors.textPrimary,
// //               fontWeight: FontWeight.bold,
// //               fontSize: highlight ? 17 : 14,
// //             ),
// //           ),
// //         ],
// //       ),
// //     );
// //   }
// // }

// import 'package:flutter/material.dart';

// import '../../core/theme/app_colors.dart';

// // ============================================================
// // PURCHASE MODELS
// // ============================================================

// class PurchaseItem {
//   String product;
//   String productId;
//   double quantity;
//   double rate;
//   double discountAmount;
//   double gstRate;

//   PurchaseItem({
//     required this.product,
//     required this.quantity,
//     double? totalAmount,
//     this.productId = '',
//     double? rate,
//     this.discountAmount = 0,
//     this.gstRate = 0,
//   }) : rate =
//            rate ??
//            ((quantity > 0 && totalAmount != null) ? totalAmount / quantity : 0);

//   double get subtotal => quantity * rate;

//   double get taxableAmount =>
//       (subtotal - discountAmount).clamp(0, double.infinity).toDouble();

//   double get gstAmount => taxableAmount * gstRate / 100;

//   double get lineTotal => taxableAmount + gstAmount;

//   double get totalAmount => lineTotal;

//   PurchaseItem copy() => PurchaseItem(
//     product: product,
//     productId: productId,
//     quantity: quantity,
//     rate: rate,
//     discountAmount: discountAmount,
//     gstRate: gstRate,
//   );
// }

// class Purchase {
//   String purchaseId;
//   String supplier;
//   String supplierPhone;
//   String supplierAddress;
//   String invoiceNumber;
//   String branch;
//   DateTime purchaseDate;
//   List<PurchaseItem> items;
//   double paidAmount;
//   String notes;
//   String purchaseStatus;

//   Purchase({
//     required this.purchaseId,
//     required this.supplier,
//     required this.supplierPhone,
//     required this.supplierAddress,
//     required this.invoiceNumber,
//     required this.branch,
//     required this.purchaseDate,
//     required this.items,
//     this.paidAmount = 0,
//     this.notes = '',
//     this.purchaseStatus = 'DRAFT',
//   });

//   double get subtotal => items.fold(0.0, (sum, item) => sum + item.subtotal);

//   double get totalDiscount =>
//       items.fold(0.0, (sum, item) => sum + item.discountAmount);

//   double get taxableAmount =>
//       items.fold(0.0, (sum, item) => sum + item.taxableAmount);

//   double get gstAmount => items.fold(0.0, (sum, item) => sum + item.gstAmount);

//   double get total => items.fold(0.0, (sum, item) => sum + item.lineTotal);
//   double get balance =>
//       (total - paidAmount).clamp(0, double.infinity).toDouble();

//   String get paymentStatus {
//     if (paidAmount <= 0) return 'Pending';
//     if (paidAmount >= total) return 'Paid';
//     return 'Partially Paid';
//   }
// }

// // ============================================================
// // SHARED UI HELPERS
// // ============================================================

// InputDecoration purchaseDecoration(
//   String label,
//   IconData icon, {
//   String? hint,
// }) {
//   return InputDecoration(
//     labelText: label,
//     hintText: hint,
//     prefixIcon: Icon(icon, size: 19),
//     filled: true,
//     fillColor: Colors.white,
//     contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
//     border: OutlineInputBorder(
//       borderRadius: BorderRadius.circular(10),
//       borderSide: const BorderSide(color: AppColors.border),
//     ),
//     enabledBorder: OutlineInputBorder(
//       borderRadius: BorderRadius.circular(10),
//       borderSide: const BorderSide(color: AppColors.border),
//     ),
//     focusedBorder: OutlineInputBorder(
//       borderRadius: BorderRadius.circular(10),
//       borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.4),
//     ),
//   );
// }

// Widget purchaseSection({
//   required IconData icon,
//   required String title,
//   required String subtitle,
//   required Widget child,
// }) {
//   return Container(
//     width: double.infinity,
//     margin: const EdgeInsets.only(bottom: 16),
//     padding: const EdgeInsets.all(16),
//     decoration: BoxDecoration(
//       color: Colors.white,
//       borderRadius: BorderRadius.circular(14),
//       border: Border.all(color: AppColors.border),
//       boxShadow: [
//         BoxShadow(
//           color: Colors.black.withValues(alpha: 0.035),
//           blurRadius: 8,
//           offset: const Offset(0, 3),
//         ),
//       ],
//     ),
//     child: Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Row(
//           children: [
//             Container(
//               padding: const EdgeInsets.all(9),
//               decoration: BoxDecoration(
//                 color: AppColors.lightBlueBackground,
//                 borderRadius: BorderRadius.circular(10),
//               ),
//               child: Icon(icon, color: AppColors.primaryBlue, size: 20),
//             ),
//             const SizedBox(width: 11),
//             Expanded(
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 children: [
//                   Text(
//                     title,
//                     style: const TextStyle(
//                       fontSize: 16,
//                       fontWeight: FontWeight.bold,
//                       color: AppColors.textPrimary,
//                     ),
//                   ),
//                   const SizedBox(height: 3),
//                   Text(
//                     subtitle,
//                     style: const TextStyle(
//                       fontSize: 11,
//                       color: AppColors.textSecondary,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ],
//         ),
//         const SizedBox(height: 18),
//         child,
//       ],
//     ),
//   );
// }

// Widget purchaseHero({
//   required IconData icon,
//   required String title,
//   required String subtitle,
// }) {
//   return Container(
//     width: double.infinity,
//     padding: const EdgeInsets.all(18),
//     decoration: BoxDecoration(
//       gradient: const LinearGradient(
//         colors: [AppColors.primaryBlue, AppColors.deepBlue],
//       ),
//       borderRadius: BorderRadius.circular(15),
//     ),
//     child: Row(
//       children: [
//         Container(
//           padding: const EdgeInsets.all(11),
//           decoration: BoxDecoration(
//             color: Colors.white.withValues(alpha: 0.16),
//             borderRadius: BorderRadius.circular(11),
//           ),
//           child: Icon(icon, color: Colors.white, size: 25),
//         ),
//         const SizedBox(width: 13),
//         Expanded(
//           child: Column(
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               Text(
//                 title,
//                 style: const TextStyle(
//                   color: Colors.white,
//                   fontSize: 20,
//                   fontWeight: FontWeight.bold,
//                 ),
//               ),
//               const SizedBox(height: 4),
//               Text(
//                 subtitle,
//                 style: TextStyle(
//                   color: Colors.white.withValues(alpha: 0.86),
//                   fontSize: 12,
//                 ),
//               ),
//             ],
//           ),
//         ),
//       ],
//     ),
//   );
// }

// Widget purchaseFooterButton({
//   required String text,
//   required VoidCallback onPressed,
//   required bool primary,
//   IconData? icon,
// }) {
//   return SizedBox(
//     height: 44,
//     child: primary
//         ? ElevatedButton.icon(
//             onPressed: onPressed,
//             icon: Icon(icon ?? Icons.save_outlined, size: 17),
//             label: Text(text),
//             style: ElevatedButton.styleFrom(
//               backgroundColor: AppColors.brandGreen,
//               foregroundColor: Colors.white,
//               padding: const EdgeInsets.symmetric(horizontal: 18),
//               shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(9),
//               ),
//             ),
//           )
//         : OutlinedButton(
//             onPressed: onPressed,
//             style: OutlinedButton.styleFrom(
//               foregroundColor: AppColors.primaryBlue,
//               side: const BorderSide(color: AppColors.primaryBlue),
//               padding: const EdgeInsets.symmetric(horizontal: 18),
//               shape: RoundedRectangleBorder(
//                 borderRadius: BorderRadius.circular(9),
//               ),
//             ),
//             child: Text(text),
//           ),
//   );
// }

// String purchaseMoney(double value) => '₹${value.toStringAsFixed(2)}';
// String purchaseDateText(DateTime value) =>
//     '${value.day.toString().padLeft(2, '0')}/'
//     '${value.month.toString().padLeft(2, '0')}/${value.year}';

// // ============================================================
// // PURCHASES DASHBOARD
// // ============================================================

// class PurchasesScreen extends StatefulWidget {
//   const PurchasesScreen({super.key});

//   @override
//   State<PurchasesScreen> createState() => _PurchasesScreenState();
// }

// class _PurchasesScreenState extends State<PurchasesScreen> {
//   final searchController = TextEditingController();
//   String selectedStatus = 'All';
//   String selectedBranch = 'All';

//   final branches = [
//     'All',
//     'Coimbatore Branch',
//     'Salem Branch',
//     'Chennai Branch',
//   ];
//   final statuses = ['All', 'Pending', 'Partially Paid', 'Paid'];
//   String selectedPurchaseStatus = 'All';

//   final purchaseStatuses = ['All', 'DRAFT', 'RECEIVED', 'CANCELLED'];

//   final List<Purchase> purchases = [
//     Purchase(
//       purchaseId: 'PUR-2026-001',
//       supplier: 'Sri Lakshmi Furniture',
//       supplierPhone: '9876543210',
//       supplierAddress: 'Gandhipuram, Coimbatore',
//       invoiceNumber: 'SLF-1025',
//       branch: 'Coimbatore Branch',
//       purchaseDate: DateTime(2026, 11, 27),
//       items: [
//         PurchaseItem(product: 'Wooden Sofa', quantity: 2, totalAmount: 30000),
//         PurchaseItem(
//           product: 'Teak Wood Dining Table',
//           quantity: 1,
//           totalAmount: 18000,
//         ),
//       ],
//       paidAmount: 30000,
//     ),
//     Purchase(
//       purchaseId: 'PUR-2026-002',
//       supplier: 'Royal Furniture House',
//       supplierPhone: '9876501234',
//       supplierAddress: 'T Nagar, Chennai',
//       invoiceNumber: 'RF-204',
//       branch: 'Chennai Branch',
//       purchaseDate: DateTime(2026, 11, 25),
//       items: [
//         PurchaseItem(product: 'Wooden Cot', quantity: 2, totalAmount: 40000),
//         PurchaseItem(product: 'Bedside Table', quantity: 2, totalAmount: 10000),
//       ],
//       paidAmount: 50010,
//     ),
//     Purchase(
//       purchaseId: 'PUR-2026-003',
//       supplier: 'Anbu Home Furniture',
//       supplierPhone: '9123456780',
//       supplierAddress: 'Salem Main Road, Salem',
//       invoiceNumber: 'AHF-301',
//       branch: 'Salem Branch',
//       purchaseDate: DateTime(2026, 11, 23),
//       items: [
//         PurchaseItem(
//           product: 'Wooden Wardrobe',
//           quantity: 2,
//           totalAmount: 36000,
//         ),
//         PurchaseItem(product: 'Wooden Chair', quantity: 6, totalAmount: 12000),
//       ],
//     ),
//     Purchase(
//       purchaseId: 'PUR-2026-004',
//       supplier: 'Modern Furniture Mart',
//       supplierPhone: '9988776655',
//       supplierAddress: 'RS Puram, Coimbatore',
//       invoiceNumber: 'MFM-410',
//       branch: 'Coimbatore Branch',
//       purchaseDate: DateTime(2026, 11, 20),
//       items: [
//         PurchaseItem(product: 'Office Table', quantity: 3, totalAmount: 24000),
//       ],
//       paidAmount: 10000,
//     ),
//   ];

//   @override
//   void dispose() {
//     searchController.dispose();
//     super.dispose();
//   }

//   double get totalPurchase => purchases.fold(0, (s, p) => s + p.total);
//   double get totalPaid => purchases.fold(0, (s, p) => s + p.paidAmount);
//   double get totalPending => purchases.fold(0, (s, p) => s + p.balance);
//   int get pendingCount => purchases.where((p) => p.balance > 0).length;

//   List<Purchase> get filteredPurchases {
//     final query = searchController.text.trim().toLowerCase();
//     return purchases.where((p) {
//       final searchMatch =
//           query.isEmpty ||
//           p.purchaseId.toLowerCase().contains(query) ||
//           p.supplier.toLowerCase().contains(query) ||
//           p.invoiceNumber.toLowerCase().contains(query) ||
//           p.items.any((i) => i.product.toLowerCase().contains(query));
//       final statusMatch =
//           selectedStatus == 'All' || p.paymentStatus == selectedStatus;
//       final branchMatch = selectedBranch == 'All' || p.branch == selectedBranch;

//       final purchaseStatusMatch =
//           selectedPurchaseStatus == 'All' ||
//           p.purchaseStatus == selectedPurchaseStatus;

//       return searchMatch && statusMatch && branchMatch && purchaseStatusMatch;
//     }).toList();
//   }

//   String generatePurchaseId() {
//     final year = DateTime.now().year;
//     return 'PUR-$year-${(purchases.length + 1).toString().padLeft(3, '0')}';
//   }

//   Future<void> openForm([Purchase? existing]) async {
//     final result = await Navigator.push<Purchase>(
//       context,
//       MaterialPageRoute(
//         builder: (_) => PurchaseFormScreen(
//           existing: existing,
//           purchaseId: existing?.purchaseId ?? generatePurchaseId(),
//           branches: branches.where((b) => b != 'All').toList(),
//         ),
//       ),
//     );
//     if (result == null || !mounted) return;
//     setState(() {
//       if (existing == null) {
//         purchases.add(result);
//       } else {
//         final index = purchases.indexOf(existing);
//         if (index != -1) purchases[index] = result;
//       }
//     });
//   }

//   Future<void> openDetails(Purchase p) async {
//     await Navigator.push(
//       context,
//       MaterialPageRoute(builder: (_) => PurchaseDetailsScreen(purchase: p)),
//     );
//   }

//   Future<void> openPayment(Purchase p) async {
//     if (p.balance <= 0) return;
//     final amount = await Navigator.push<double>(
//       context,
//       MaterialPageRoute(builder: (_) => PurchasePaymentScreen(purchase: p)),
//     );
//     if (amount == null || !mounted) return;
//     setState(() => p.paidAmount += amount);
//   }

//   Future<void> deletePurchase(Purchase p) async {
//     final confirm = await showDialog<bool>(
//       context: context,
//       builder: (dialogContext) => AlertDialog(
//         title: const Text('Delete Purchase'),
//         content: Text('Delete ${p.purchaseId}?'),
//         actions: [
//           TextButton(
//             onPressed: () => Navigator.pop(dialogContext, false),
//             child: const Text('Cancel'),
//           ),
//           ElevatedButton(
//             onPressed: () => Navigator.pop(dialogContext, true),
//             style: ElevatedButton.styleFrom(
//               backgroundColor: AppColors.error,
//               foregroundColor: Colors.white,
//             ),
//             child: const Text('Delete'),
//           ),
//         ],
//       ),
//     );
//     if (confirm == true && mounted) setState(() => purchases.remove(p));
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       backgroundColor: AppColors.background,
//       body: SafeArea(
//         child: LayoutBuilder(
//           builder: (context, constraints) {
//             final width = constraints.maxWidth;
//             final mobile = width < 600;
//             final tablet = width >= 600 && width < 1050;
//             return SingleChildScrollView(
//               padding: EdgeInsets.all(
//                 mobile
//                     ? 12
//                     : tablet
//                     ? 16
//                     : 24,
//               ),
//               child: Column(
//                 crossAxisAlignment: CrossAxisAlignment.start,
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   _header(mobile, tablet),
//                   SizedBox(height: mobile ? 14 : 20),
//                   _statistics(width),
//                   SizedBox(height: mobile ? 14 : 20),
//                   _filters(width),
//                   const SizedBox(height: 12),
//                   width < 850 ? _mobileList() : _desktopTable(),
//                 ],
//               ),
//             );
//           },
//         ),
//       ),
//     );
//   }

//   Widget _header(bool mobile, bool tablet) {
//     final button = FilledButton.icon(
//       onPressed: () => openForm(),
//       icon: const Icon(Icons.add, size: 18),
//       label: Text(mobile ? 'Add Purchase' : 'New Purchase'),
//       style: FilledButton.styleFrom(
//         backgroundColor: AppColors.brandGreen,
//         foregroundColor: Colors.white,
//         padding: EdgeInsets.symmetric(
//           horizontal: mobile ? 14 : 18,
//           vertical: 13,
//         ),
//         shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
//       ),
//     );

//     final title = Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           'Purchases',
//           style: TextStyle(
//             fontSize: mobile
//                 ? 22
//                 : tablet
//                 ? 25
//                 : 29,
//             fontWeight: FontWeight.bold,
//             color: AppColors.textPrimary,
//           ),
//         ),
//         const SizedBox(height: 4),
//         const Text(
//           'Manage furniture suppliers and purchase payments',
//           style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
//         ),
//       ],
//     );

//     if (mobile) {
//       return Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [title, const SizedBox(height: 12), button],
//       );
//     }
//     return Row(
//       children: [
//         Expanded(child: title),
//         button,
//       ],
//     );
//   }

//   Widget _statistics(double width) {
//     final mobile = width < 600;
//     final tablet = width >= 600 && width < 1050;
//     final columns = mobile
//         ? 2
//         : tablet
//         ? 2
//         : 4;
//     final cards = [
//       _statCard(
//         'Total Purchase',
//         purchaseMoney(totalPurchase),
//         Icons.shopping_bag_outlined,
//         AppColors.primaryBlue,
//       ),
//       _statCard(
//         'Amount Paid',
//         purchaseMoney(totalPaid),
//         Icons.payments_outlined,
//         AppColors.success,
//       ),
//       _statCard(
//         'Pending Amount',
//         purchaseMoney(totalPending),
//         Icons.account_balance_wallet_outlined,
//         AppColors.warning,
//       ),
//       _statCard(
//         'Pending Purchases',
//         '$pendingCount',
//         Icons.pending_actions,
//         AppColors.info,
//       ),
//     ];
//     return GridView.count(
//       crossAxisCount: columns,
//       shrinkWrap: true,
//       physics: const NeverScrollableScrollPhysics(),
//       childAspectRatio: mobile
//           ? 1.45
//           : tablet
//           ? 2.0
//           : 2.25,
//       crossAxisSpacing: 10,
//       mainAxisSpacing: 10,
//       children: cards,
//     );
//   }

//   Widget _statCard(String title, String value, IconData icon, Color color) {
//     return Container(
//       padding: const EdgeInsets.all(12),
//       decoration: BoxDecoration(
//         color: AppColors.cardBackground,
//         borderRadius: BorderRadius.circular(13),
//         border: Border.all(color: AppColors.border),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         mainAxisAlignment: MainAxisAlignment.spaceBetween,
//         children: [
//           Row(
//             children: [
//               Icon(icon, color: color, size: 18),
//               const SizedBox(width: 6),
//               Expanded(
//                 child: Text(
//                   title,
//                   maxLines: 1,
//                   overflow: TextOverflow.ellipsis,
//                   style: const TextStyle(
//                     fontSize: 11,
//                     color: AppColors.textSecondary,
//                   ),
//                 ),
//               ),
//             ],
//           ),
//           FittedBox(
//             fit: BoxFit.scaleDown,
//             alignment: Alignment.centerLeft,
//             child: Text(
//               value,
//               style: const TextStyle(
//                 fontSize: 17,
//                 fontWeight: FontWeight.bold,
//                 color: AppColors.textPrimary,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _filters(double width) {
//     return LayoutBuilder(
//       builder: (context, constraints) {
//         final availableWidth = constraints.maxWidth;
//         final mobile = availableWidth < 600;
//         final tablet = availableWidth >= 600 && availableWidth < 900;

//         final searchField = SizedBox(
//           width: mobile || tablet ? availableWidth : 270,
//           child: TextField(
//             controller: searchController,
//             onChanged: (_) => setState(() {}),
//             decoration: purchaseDecoration(
//               'Search supplier, product or invoice',
//               Icons.search,
//             ),
//           ),
//         );

//         final statusField = SizedBox(
//           width: mobile
//               ? availableWidth
//               : tablet
//               ? (availableWidth - 10) / 2
//               : 165,
//           child: _filterDropdown(
//             'Payment Status',
//             selectedStatus,
//             statuses,
//             (v) => setState(() => selectedStatus = v ?? 'All'),
//           ),
//         );
//         final purchaseStatusField = SizedBox(
//           width: mobile
//               ? availableWidth
//               : tablet
//               ? (availableWidth - 10) / 2
//               : 165,
//           child: _filterDropdown(
//             'Purchase Status',
//             selectedPurchaseStatus,
//             purchaseStatuses,
//             (v) => setState(() => selectedPurchaseStatus = v ?? 'All'),
//           ),
//         );

//         final branchField = SizedBox(
//           width: mobile
//               ? availableWidth
//               : tablet
//               ? (availableWidth - 10) / 2
//               : 165,
//           child: _filterDropdown(
//             'Branch',
//             selectedBranch,
//             branches,
//             (v) => setState(() => selectedBranch = v ?? 'All'),
//           ),
//         );

//         // Mobile: every filter gets the complete available width.
//         if (mobile) {
//           return Column(
//             crossAxisAlignment: CrossAxisAlignment.stretch,
//             children: [
//               searchField,
//               const SizedBox(height: 10),
//               statusField,
//               const SizedBox(height: 10),
//               purchaseStatusField,
//               const SizedBox(height: 10),
//               branchField,
//             ],
//           );
//         }
//         // Tablet: search on its own row, dropdowns share the next row.
//         if (tablet) {
//           return Column(
//             crossAxisAlignment: CrossAxisAlignment.stretch,
//             children: [
//               searchField,
//               const SizedBox(height: 10),
//               Row(
//                 children: [
//                   Expanded(child: statusField),
//                   const SizedBox(width: 10),
//                   Expanded(child: purchaseStatusField),
//                 ],
//               ),
//               const SizedBox(height: 10),
//               branchField,
//             ],
//           );
//         }

//         // Laptop / desktop: keep all filters compact in one row.
//         return Wrap(
//           spacing: 10,
//           runSpacing: 10,
//           crossAxisAlignment: WrapCrossAlignment.center,
//           children: [
//             searchField,
//             statusField,
//             purchaseStatusField,
//             branchField,
//           ],
//         );
//       },
//     );
//   }

//   Widget _filterDropdown(
//     String label,
//     String value,
//     List<String> options,
//     ValueChanged<String?> onChanged,
//   ) {
//     return DropdownButtonFormField<String>(
//       initialValue: value,
//       isExpanded: true,
//       decoration: purchaseDecoration(label, Icons.filter_list),
//       items: options
//           .map(
//             (v) => DropdownMenuItem(
//               value: v,
//               child: Text(v, overflow: TextOverflow.ellipsis),
//             ),
//           )
//           .toList(),
//       onChanged: onChanged,
//     );
//   }

//   Widget _desktopTable() {
//     final rows = filteredPurchases;

//     if (rows.isEmpty) {
//       return const Center(child: Text('No purchases found'));
//     }

//     return Container(
//       decoration: BoxDecoration(
//         color: Colors.white,
//         borderRadius: BorderRadius.circular(14),
//         border: Border.all(color: AppColors.border),
//       ),
//       child: SingleChildScrollView(
//         scrollDirection: Axis.horizontal,
//         child: DataTable(
//           headingRowColor: WidgetStateProperty.all(
//             AppColors.lightBlueBackground,
//           ),
//           dataRowMinHeight: 64,
//           dataRowMaxHeight: double.infinity,
//           columnSpacing: 20,
//           columns: const [
//             DataColumn(label: Text('Purchase ID')),
//             DataColumn(label: Text('Supplier Details')),
//             DataColumn(label: Text('Invoice No.')),
//             DataColumn(label: Text('Branch')),
//             DataColumn(label: Text('Date')),
//             DataColumn(label: Text('Product Name')),
//             DataColumn(label: Text('Quantity')),
//             DataColumn(label: Text('GST')),
//             DataColumn(label: Text('Discount')),
//             DataColumn(label: Text('Total')),
//             DataColumn(label: Text('Payment Status')),
//             DataColumn(label: Text('Purchase Status')),
//             DataColumn(label: Text('Actions')),
//           ],
//           rows: rows.map((p) {
//             return DataRow(
//               cells: [
//                 DataCell(Text(p.purchaseId)),

//                 DataCell(
//                   SizedBox(
//                     width: 170,
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       mainAxisAlignment: MainAxisAlignment.center,
//                       children: [
//                         Text(
//                           p.supplier,
//                           style: const TextStyle(fontWeight: FontWeight.w600),
//                         ),
//                         Text('Phone: ${p.supplierPhone}'),
//                         Text(
//                           p.supplierAddress,
//                           maxLines: 2,
//                           overflow: TextOverflow.ellipsis,
//                         ),
//                       ],
//                     ),
//                   ),
//                 ),

//                 DataCell(Text(p.invoiceNumber)),
//                 DataCell(Text(p.branch)),
//                 DataCell(Text(purchaseDateText(p.purchaseDate))),

//                 DataCell(
//                   SizedBox(
//                     width: 160,
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       mainAxisAlignment: MainAxisAlignment.center,
//                       children: p.items.map((item) {
//                         return Padding(
//                           padding: const EdgeInsets.symmetric(vertical: 4),
//                           child: Text(
//                             item.product,
//                             style: const TextStyle(fontWeight: FontWeight.w600),
//                           ),
//                         );
//                       }).toList(),
//                     ),
//                   ),
//                 ),

//                 DataCell(
//                   Column(
//                     mainAxisAlignment: MainAxisAlignment.center,
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: p.items.map((item) {
//                       return Padding(
//                         padding: const EdgeInsets.symmetric(vertical: 4),
//                         child: Text(item.quantity.toString()),
//                       );
//                     }).toList(),
//                   ),
//                 ),

//                 DataCell(
//                   Column(
//                     mainAxisAlignment: MainAxisAlignment.center,
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: p.items.map((item) {
//                       return Padding(
//                         padding: const EdgeInsets.symmetric(vertical: 4),
//                         child: Text('${item.gstRate}%'),
//                       );
//                     }).toList(),
//                   ),
//                 ),

//                 DataCell(
//                   Column(
//                     mainAxisAlignment: MainAxisAlignment.center,
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: p.items.map((item) {
//                       return Padding(
//                         padding: const EdgeInsets.symmetric(vertical: 4),
//                         child: Text(purchaseMoney(item.discountAmount)),
//                       );
//                     }).toList(),
//                   ),
//                 ),

//                 DataCell(
//                   Column(
//                     mainAxisAlignment: MainAxisAlignment.center,
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: p.items.map((item) {
//                       return Padding(
//                         padding: const EdgeInsets.symmetric(vertical: 4),
//                         child: Text(
//                           purchaseMoney(item.lineTotal),
//                           style: const TextStyle(fontWeight: FontWeight.w600),
//                         ),
//                       );
//                     }).toList(),
//                   ),
//                 ),

//                 DataCell(_statusBadge(p.paymentStatus)),
//                 DataCell(_purchaseStatusBadge(p.purchaseStatus)),

//                 DataCell(
//                   Row(
//                     mainAxisSize: MainAxisSize.min,
//                     children: [
//                       IconButton(
//                         tooltip: 'View',
//                         onPressed: () => openDetails(p),
//                         icon: const Icon(Icons.visibility_outlined),
//                       ),
//                       IconButton(
//                         tooltip: 'Edit',
//                         onPressed: () => openForm(p),
//                         icon: const Icon(Icons.edit_outlined),
//                       ),
//                       IconButton(
//                         tooltip: 'Record Payment',
//                         onPressed: p.balance > 0 ? () => openPayment(p) : null,
//                         icon: const Icon(Icons.payments_outlined),
//                       ),
//                       IconButton(
//                         tooltip: 'Delete',
//                         onPressed: () => deletePurchase(p),
//                         icon: const Icon(
//                           Icons.delete_outline,
//                           color: AppColors.error,
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ],
//             );
//           }).toList(),
//         ),
//       ),
//     );
//   }

//   Widget _mobileList() {
//     final rows = filteredPurchases;

//     if (rows.isEmpty) {
//       return const Center(child: Text('No purchases found'));
//     }

//     return Column(
//       mainAxisSize: MainAxisSize.min,
//       children: List.generate(rows.length, (index) {
//         final p = rows[index];

//         return Card(
//           color: Colors.white,
//           margin: const EdgeInsets.only(bottom: 11),
//           shape: RoundedRectangleBorder(
//             borderRadius: BorderRadius.circular(13),
//           ),
//           child: Padding(
//             padding: const EdgeInsets.all(13),
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Row(
//                   children: [
//                     Expanded(
//                       child: Text(
//                         p.purchaseId,
//                         style: const TextStyle(
//                           fontWeight: FontWeight.bold,
//                           color: AppColors.primaryBlue,
//                         ),
//                       ),
//                     ),
//                     _statusBadge(p.paymentStatus),
//                   ],
//                 ),

//                 const SizedBox(height: 8),

//                 Text(
//                   p.supplier,
//                   style: const TextStyle(fontWeight: FontWeight.w600),
//                 ),

//                 Text(
//                   'Phone: ${p.supplierPhone}',
//                   style: const TextStyle(
//                     color: AppColors.textSecondary,
//                     fontSize: 12,
//                   ),
//                 ),

//                 Text(
//                   'Address: ${p.supplierAddress}',
//                   style: const TextStyle(
//                     color: AppColors.textSecondary,
//                     fontSize: 12,
//                   ),
//                 ),

//                 const SizedBox(height: 5),

//                 Text('Invoice No: ${p.invoiceNumber}'),
//                 Text('Branch: ${p.branch}'),
//                 Text('Date: ${purchaseDateText(p.purchaseDate)}'),

//                 const Divider(height: 18),

//                 const Text(
//                   'Purchased Products',
//                   style: TextStyle(
//                     fontWeight: FontWeight.bold,
//                     color: AppColors.primaryBlue,
//                   ),
//                 ),

//                 const SizedBox(height: 8),

//                 ...p.items.map((item) {
//                   return Container(
//                     width: double.infinity,
//                     margin: const EdgeInsets.only(bottom: 8),
//                     padding: const EdgeInsets.all(10),
//                     decoration: BoxDecoration(
//                       color: AppColors.background,
//                       borderRadius: BorderRadius.circular(9),
//                       border: Border.all(color: AppColors.border),
//                     ),
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.start,
//                       children: [
//                         Text(
//                           item.product,
//                           style: const TextStyle(fontWeight: FontWeight.w600),
//                         ),
//                         const SizedBox(height: 5),
//                         Text('Quantity: ${item.quantity}'),
//                         Text('GST: ${item.gstRate}%'),
//                         Text('Discount: ${purchaseMoney(item.discountAmount)}'),
//                         Text(
//                           'Total: ${purchaseMoney(item.lineTotal)}',
//                           style: const TextStyle(fontWeight: FontWeight.bold),
//                         ),
//                       ],
//                     ),
//                   );
//                 }),

//                 const SizedBox(height: 5),

//                 Row(
//                   children: [
//                     const Text(
//                       'Payment Status: ',
//                       style: TextStyle(fontWeight: FontWeight.w600),
//                     ),
//                     _statusBadge(p.paymentStatus),
//                   ],
//                 ),

//                 const SizedBox(height: 7),

//                 Row(
//                   children: [
//                     const Text(
//                       'Purchase Status: ',
//                       style: TextStyle(fontWeight: FontWeight.w600),
//                     ),
//                     _purchaseStatusBadge(p.purchaseStatus),
//                   ],
//                 ),

//                 const SizedBox(height: 8),

//                 Wrap(
//                   alignment: WrapAlignment.end,
//                   spacing: 2,
//                   children: [
//                     _mobileAction(
//                       'View',
//                       Icons.visibility_outlined,
//                       () => openDetails(p),
//                     ),
//                     _mobileAction(
//                       'Edit',
//                       Icons.edit_outlined,
//                       () => openForm(p),
//                     ),
//                     if (p.balance > 0)
//                       _mobileAction(
//                         'Pay',
//                         Icons.payments_outlined,
//                         () => openPayment(p),
//                       ),
//                     _mobileAction(
//                       'Delete',
//                       Icons.delete_outline,
//                       () => deletePurchase(p),
//                       color: AppColors.error,
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//         );
//       }),
//     );
//   }

//   Widget _mobileAction(
//     String label,
//     IconData icon,
//     VoidCallback action, {
//     Color color = AppColors.primaryBlue,
//   }) {
//     return TextButton.icon(
//       onPressed: action,
//       icon: Icon(icon, size: 16, color: color),
//       label: Text(label, style: TextStyle(fontSize: 12, color: color)),
//       style: TextButton.styleFrom(
//         padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
//         minimumSize: Size.zero,
//         tapTargetSize: MaterialTapTargetSize.shrinkWrap,
//       ),
//     );
//   }

//   Widget _mobileAmount(String label, double amount) {
//     return Column(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Text(
//           label,
//           style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
//         ),
//         const SizedBox(height: 4),
//         FittedBox(
//           fit: BoxFit.scaleDown,
//           alignment: Alignment.centerLeft,
//           child: Text(
//             purchaseMoney(amount),
//             style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
//           ),
//         ),
//       ],
//     );
//   }

//   Widget _statusBadge(String status) {
//     final color = status == 'Paid'
//         ? AppColors.success
//         : status == 'Partially Paid'
//         ? AppColors.warning
//         : AppColors.textSecondary;
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
//       decoration: BoxDecoration(
//         color: color.withValues(alpha: 0.12),
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Text(
//         status,
//         style: TextStyle(
//           color: color,
//           fontSize: 11,
//           fontWeight: FontWeight.w600,
//         ),
//       ),
//     );
//   }

//   Widget _purchaseStatusBadge(String status) {
//     final color = status == 'RECEIVED'
//         ? AppColors.success
//         : status == 'CANCELLED'
//         ? AppColors.error
//         : AppColors.warning;

//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
//       decoration: BoxDecoration(
//         color: color.withValues(alpha: 0.12),
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Text(
//         status,
//         style: TextStyle(
//           color: color,
//           fontSize: 11,
//           fontWeight: FontWeight.w600,
//         ),
//       ),
//     );
//   }
// }

// // ============================================================
// // ADD / EDIT PURCHASE FORM
// // ============================================================

// class PurchaseFormScreen extends StatefulWidget {
//   final Purchase? existing;
//   final List<String> branches;
//   final String purchaseId;

//   const PurchaseFormScreen({
//     super.key,
//     this.existing,
//     required this.branches,
//     required this.purchaseId,
//   });

//   @override
//   State<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
// }

// class _PurchaseFormScreenState extends State<PurchaseFormScreen> {
//   final formKey = GlobalKey<FormState>();
//   final supplierController = TextEditingController();
//   final phoneController = TextEditingController();
//   final addressController = TextEditingController();
//   final invoiceController = TextEditingController();
//   final notesController = TextEditingController();

//   late List<PurchaseItem> items;
//   late String branch;
//   late DateTime purchaseDate;
//   late String purchaseStatus;

//   @override
//   void initState() {
//     super.initState();
//     final p = widget.existing;
//     supplierController.text = p?.supplier ?? '';
//     phoneController.text = p?.supplierPhone ?? '';
//     addressController.text = p?.supplierAddress ?? '';
//     invoiceController.text = p?.invoiceNumber ?? '';
//     notesController.text = p?.notes ?? '';
//     items =
//         p?.items.map((i) => i.copy()).toList() ??
//         [PurchaseItem(product: '', quantity: 1, totalAmount: 0)];
//     branch =
//         p?.branch ?? (widget.branches.isNotEmpty ? widget.branches.first : '');
//     purchaseDate = p?.purchaseDate ?? DateTime.now();
//     purchaseStatus = p?.purchaseStatus ?? 'DRAFT';
//   }

//   @override
//   void dispose() {
//     supplierController.dispose();
//     phoneController.dispose();
//     addressController.dispose();
//     invoiceController.dispose();
//     notesController.dispose();
//     super.dispose();
//   }

//   double get subtotal => items.fold(0.0, (sum, item) => sum + item.subtotal);

//   double get totalDiscount =>
//       items.fold(0.0, (sum, item) => sum + item.discountAmount);

//   double get taxableAmount =>
//       items.fold(0.0, (sum, item) => sum + item.taxableAmount);

//   double get gstAmount => items.fold(0.0, (sum, item) => sum + item.gstAmount);

//   double get total => items.fold(0.0, (sum, item) => sum + item.lineTotal);

//   Future<void> pickPurchaseDate() async {
//     final picked = await showDatePicker(
//       context: context,
//       initialDate: purchaseDate,
//       firstDate: DateTime(2020),
//       lastDate: DateTime(2035),
//     );
//     if (picked != null && mounted) setState(() => purchaseDate = picked);
//   }

//   void savePurchase() {
//     if (!formKey.currentState!.validate()) return;
//     if (items.any(
//       (i) => i.product.trim().isEmpty || i.quantity <= 0 || i.totalAmount <= 0,
//     )) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Please enter valid product details.')),
//       );
//       return;
//     }
//     final old = widget.existing;
//     Navigator.pop(
//       context,
//       Purchase(
//         purchaseId: widget.purchaseId,
//         supplier: supplierController.text.trim(),
//         supplierPhone: phoneController.text.trim(),
//         supplierAddress: addressController.text.trim(),
//         invoiceNumber: invoiceController.text.trim(),
//         branch: branch,
//         purchaseDate: purchaseDate,
//         items: items.map((i) => i.copy()).toList(),
//         paidAmount: old?.paidAmount ?? 0,
//         notes: notesController.text.trim(),
//         purchaseStatus: purchaseStatus,
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     final editing = widget.existing != null;
//     return Scaffold(
//       backgroundColor: AppColors.background,
//       appBar: AppBar(
//         backgroundColor: AppColors.primaryBlue,
//         foregroundColor: Colors.white,
//         title: Text(editing ? 'Edit Purchase' : 'New Purchase'),
//       ),
//       body: Form(
//         key: formKey,
//         child: LayoutBuilder(
//           builder: (context, constraints) {
//             final width = constraints.maxWidth;
//             final mobile = width < 600;
//             final tablet = width >= 600 && width < 900;
//             final compact = mobile;
//             return Column(
//               children: [
//                 Expanded(
//                   child: SingleChildScrollView(
//                     padding: EdgeInsets.all(
//                       mobile
//                           ? 12
//                           : tablet
//                           ? 18
//                           : 24,
//                     ),
//                     child: Center(
//                       child: ConstrainedBox(
//                         constraints: const BoxConstraints(maxWidth: 1050),
//                         child: Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: [
//                             purchaseHero(
//                               icon: Icons.shopping_bag_outlined,
//                               title: editing
//                                   ? 'Edit Purchase'
//                                   : 'Create Purchase',
//                               subtitle:
//                                   'Enter supplier and purchase information',
//                             ),
//                             const SizedBox(height: 18),
//                             purchaseSection(
//                               icon: Icons.store_outlined,
//                               title: 'Supplier Details',
//                               subtitle:
//                                   'Enter supplier and invoice information',
//                               child: Column(
//                                 children: [
//                                   _responsiveFields(
//                                     compact,
//                                     _textField(
//                                       supplierController,
//                                       'Supplier / Shop Name *',
//                                       Icons.store_outlined,
//                                       required: true,
//                                     ),
//                                     _textField(
//                                       phoneController,
//                                       'Contact Number',
//                                       Icons.phone_outlined,
//                                       keyboard: TextInputType.phone,
//                                     ),
//                                   ),
//                                   const SizedBox(height: 14),
//                                   _textField(
//                                     addressController,
//                                     'Supplier Address',
//                                     Icons.location_on_outlined,
//                                     maxLines: 2,
//                                   ),
//                                   const SizedBox(height: 14),
//                                   _responsiveFields(
//                                     compact,
//                                     _textField(
//                                       invoiceController,
//                                       'Supplier Invoice Number',
//                                       Icons.receipt_long_outlined,
//                                     ),
//                                     _branchDropdown(),
//                                   ),
//                                   const SizedBox(height: 14),
//                                   _responsiveFields(
//                                     compact,
//                                     _dateField(),
//                                     _purchaseIdField(),
//                                   ),
//                                 ],
//                               ),
//                             ),
//                             purchaseSection(
//                               icon: Icons.inventory_2_outlined,
//                               title: 'Purchase Status',
//                               subtitle: 'Select the current purchase status',
//                               child: _purchaseStatusDropdown(),
//                             ),
//                             purchaseSection(
//                               icon: Icons.chair_outlined,
//                               title: 'Purchase Products',
//                               subtitle:
//                                   'Add the products purchased from supplier',
//                               child: Column(
//                                 children: [
//                                   ...items.asMap().entries.map(
//                                     (entry) => _productCard(
//                                       entry.key,
//                                       entry.value,
//                                       compact,
//                                     ),
//                                   ),
//                                   SizedBox(
//                                     width: double.infinity,
//                                     child: OutlinedButton.icon(
//                                       onPressed: () => setState(
//                                         () => items.add(
//                                           PurchaseItem(
//                                             product: '',
//                                             quantity: 1,
//                                             totalAmount: 0,
//                                           ),
//                                         ),
//                                       ),
//                                       icon: const Icon(Icons.add),
//                                       label: const Text('Add Another Product'),
//                                       style: OutlinedButton.styleFrom(
//                                         foregroundColor: AppColors.primaryBlue,
//                                         side: const BorderSide(
//                                           color: AppColors.primaryBlue,
//                                         ),
//                                         padding: const EdgeInsets.symmetric(
//                                           vertical: 13,
//                                         ),
//                                       ),
//                                     ),
//                                   ),
//                                 ],
//                               ),
//                             ),
//                             purchaseSection(
//                               icon: Icons.account_balance_wallet_outlined,
//                               title: 'Purchase Amount Summary',
//                               subtitle: 'Review the purchase total and balance',
//                               child: Column(
//                                 children: [
//                                   _formSummaryRow(
//                                     'Total Products',
//                                     '${items.length}',
//                                   ),
//                                   _formSummaryRow(
//                                     'Subtotal',
//                                     purchaseMoney(
//                                       items.fold(
//                                         0.0,
//                                         (sum, item) => sum + item.subtotal,
//                                       ),
//                                     ),
//                                   ),
//                                   _formSummaryRow(
//                                     'Total Discount',
//                                     purchaseMoney(
//                                       items.fold(
//                                         0.0,
//                                         (sum, item) =>
//                                             sum + item.discountAmount,
//                                       ),
//                                     ),
//                                   ),
//                                   _formSummaryRow(
//                                     'Taxable Amount',
//                                     purchaseMoney(
//                                       items.fold(
//                                         0.0,
//                                         (sum, item) => sum + item.taxableAmount,
//                                       ),
//                                     ),
//                                   ),
//                                   _formSummaryRow(
//                                     'GST Amount',
//                                     purchaseMoney(
//                                       items.fold(
//                                         0.0,
//                                         (sum, item) => sum + item.gstAmount,
//                                       ),
//                                     ),
//                                   ),
//                                   const Divider(height: 22),
//                                   _formSummaryRow(
//                                     'Grand Total',
//                                     purchaseMoney(total),
//                                     bold: true,
//                                   ),
//                                   _formSummaryRow(
//                                     'Payment Status',
//                                     widget.existing?.paymentStatus ?? 'Pending',
//                                   ),
//                                   if (widget.existing != null) ...[
//                                     const Divider(height: 22),
//                                     _formSummaryRow(
//                                       'Already Paid',
//                                       purchaseMoney(
//                                         widget.existing!.paidAmount,
//                                       ),
//                                     ),
//                                     _formSummaryRow(
//                                       'Pending Amount',
//                                       purchaseMoney(
//                                         (total - widget.existing!.paidAmount)
//                                             .clamp(0, double.infinity)
//                                             .toDouble(),
//                                       ),
//                                       bold: true,
//                                       color: AppColors.warning,
//                                     ),
//                                   ],
//                                 ],
//                               ),
//                             ),
//                             purchaseSection(
//                               icon: Icons.notes_outlined,
//                               title: 'Additional Notes',
//                               subtitle: 'Add any additional purchase remarks',
//                               child: TextFormField(
//                                 controller: notesController,
//                                 maxLines: 3,
//                                 decoration: purchaseDecoration(
//                                   'Enter notes (optional)',
//                                   Icons.edit_note_outlined,
//                                 ),
//                               ),
//                             ),
//                           ],
//                         ),
//                       ),
//                     ),
//                   ),
//                 ),
//                 _footer(editing, mobile),
//               ],
//             );
//           },
//         ),
//       ),
//     );
//   }

//   Widget _responsiveFields(bool compact, Widget first, Widget second) {
//     if (compact) {
//       return Column(children: [first, const SizedBox(height: 13), second]);
//     }
//     return Row(
//       crossAxisAlignment: CrossAxisAlignment.start,
//       children: [
//         Expanded(child: first),
//         const SizedBox(width: 14),
//         Expanded(child: second),
//       ],
//     );
//   }

//   Widget _textField(
//     TextEditingController controller,
//     String label,
//     IconData icon, {
//     TextInputType keyboard = TextInputType.text,
//     int maxLines = 1,
//     bool required = false,
//   }) {
//     return TextFormField(
//       controller: controller,
//       keyboardType: keyboard,
//       maxLines: maxLines,
//       decoration: purchaseDecoration(label, icon),
//       validator: required
//           ? (v) =>
//                 v == null || v.trim().isEmpty ? 'This field is required' : null
//           : null,
//     );
//   }

//   Widget _branchDropdown() {
//     return DropdownButtonFormField<String>(
//       initialValue: branch.isEmpty ? null : branch,
//       isExpanded: true,
//       decoration: purchaseDecoration(
//         'Purchase Branch *',
//         Icons.business_outlined,
//       ),
//       items: widget.branches
//           .map(
//             (b) => DropdownMenuItem(
//               value: b,
//               child: Text(b, overflow: TextOverflow.ellipsis),
//             ),
//           )
//           .toList(),
//       validator: (v) => v == null || v.isEmpty ? 'Select a branch' : null,
//       onChanged: (v) => setState(() => branch = v ?? branch),
//     );
//   }

//   Widget _purchaseStatusDropdown() {
//     const options = ['DRAFT', 'RECEIVED', 'CANCELLED'];

//     return DropdownButtonFormField<String>(
//       initialValue: purchaseStatus,
//       isExpanded: true,
//       decoration: purchaseDecoration(
//         'Purchase Status *',
//         Icons.inventory_2_outlined,
//       ),
//       items: options
//           .map((status) => DropdownMenuItem(value: status, child: Text(status)))
//           .toList(),
//       onChanged: (value) {
//         if (value != null) {
//           setState(() => purchaseStatus = value);
//         }
//       },
//     );
//   }

//   Widget _dateField() {
//     return InkWell(
//       onTap: pickPurchaseDate,
//       child: InputDecorator(
//         decoration: purchaseDecoration(
//           'Purchase Date',
//           Icons.calendar_month_outlined,
//         ),
//         child: Row(
//           children: [
//             Expanded(child: Text(purchaseDateText(purchaseDate))),
//             const Icon(
//               Icons.calendar_today_outlined,
//               size: 18,
//               color: AppColors.primaryBlue,
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _purchaseIdField() {
//     return TextFormField(
//       initialValue: widget.purchaseId,
//       readOnly: true,
//       decoration: purchaseDecoration('Purchase ID', Icons.receipt_outlined),
//     );
//   }

//   Widget _productCard(int index, PurchaseItem item, bool compact) {
//     return Container(
//       width: double.infinity,
//       margin: const EdgeInsets.only(bottom: 13),
//       padding: const EdgeInsets.all(13),
//       decoration: BoxDecoration(
//         color: AppColors.background,
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: AppColors.border),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Row(
//             children: [
//               Expanded(
//                 child: Text(
//                   'Product ${index + 1}',
//                   style: const TextStyle(
//                     color: AppColors.primaryBlue,
//                     fontWeight: FontWeight.bold,
//                   ),
//                 ),
//               ),
//               IconButton(
//                 tooltip: 'Remove Product',
//                 onPressed: items.length > 1
//                     ? () => setState(() => items.removeAt(index))
//                     : null,
//                 icon: const Icon(Icons.delete_outline, color: AppColors.error),
//               ),
//             ],
//           ),
//           const SizedBox(height: 8),

//           TextFormField(
//             key: ValueKey('product-id-$index'),
//             initialValue: item.productId,
//             decoration: purchaseDecoration(
//               'Product ID',
//               Icons.qr_code_outlined,
//             ),
//             onChanged: (v) => item.productId = v,
//           ),
//           const SizedBox(height: 12),

//           TextFormField(
//             key: ValueKey('product-$index'),
//             initialValue: item.product,
//             decoration: purchaseDecoration(
//               'Product Name *',
//               Icons.chair_outlined,
//             ),
//             onChanged: (v) => item.product = v,
//             validator: (v) =>
//                 v == null || v.trim().isEmpty ? 'Enter product name' : null,
//           ),
//           const SizedBox(height: 12),

//           _responsiveFields(
//             compact,
//             _numberField(
//               'Quantity *',
//               item.quantity,
//               'quantity-$index',
//               (v) => item.quantity = v,
//             ),
//             _numberField(
//               'Rate *',
//               item.rate,
//               'rate-$index',
//               (v) => item.rate = v,
//             ),
//           ),
//           const SizedBox(height: 12),

//           _responsiveFields(
//             compact,
//             _numberField(
//               'Discount Amount',
//               item.discountAmount,
//               'discount-$index',
//               (v) => item.discountAmount = v,
//               allowZero: true,
//             ),
//             _numberField(
//               'GST Rate (%)',
//               item.gstRate,
//               'gst-$index',
//               (v) => item.gstRate = v,
//               allowZero: true,
//             ),
//           ),
//           const SizedBox(height: 12),

//           _responsiveFields(
//             compact,
//             _calculatedField(
//               'Taxable Amount',
//               item.taxableAmount,
//               'taxable-$index',
//             ),
//             _calculatedField('GST Amount', item.gstAmount, 'gst-amount-$index'),
//           ),
//           const SizedBox(height: 12),

//           _calculatedField('Line Total', item.lineTotal, 'line-total-$index'),
//         ],
//       ),
//     );
//   }

//   Widget _numberField(
//     String label,
//     double value,
//     String fieldKey,
//     ValueChanged<double> onChanged, {
//     bool allowZero = false,
//   }) {
//     return TextFormField(
//       key: ValueKey(fieldKey),
//       initialValue: value.toString(),
//       keyboardType: const TextInputType.numberWithOptions(decimal: true),
//       decoration: purchaseDecoration(label, Icons.numbers_outlined),
//       onChanged: (v) {
//         onChanged(double.tryParse(v) ?? 0);
//         setState(() {});
//       },
//       validator: (v) {
//         final number = double.tryParse(v ?? '');
//         if (number == null || (allowZero ? number < 0 : number <= 0)) {
//           return allowZero
//               ? 'Enter zero or a positive value'
//               : 'Enter a valid amount';
//         }
//         return null;
//       },
//     );
//   }

//   Widget _calculatedField(String label, double value, String fieldKey) {
//     return TextFormField(
//       key: ValueKey('$fieldKey-${value.toStringAsFixed(2)}'),
//       initialValue: value.toStringAsFixed(2),
//       readOnly: true,
//       decoration: purchaseDecoration(label, Icons.calculate_outlined),
//     );
//   }

//   Widget _formSummaryRow(
//     String label,
//     String value, {
//     bool bold = false,
//     Color? color,
//   }) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 7),
//       child: Row(
//         children: [
//           Expanded(
//             child: Text(
//               label,
//               style: TextStyle(
//                 color: AppColors.textSecondary,
//                 fontWeight: bold ? FontWeight.bold : FontWeight.normal,
//               ),
//             ),
//           ),
//           const SizedBox(width: 8),
//           Flexible(
//             child: Text(
//               value,
//               textAlign: TextAlign.end,
//               style: TextStyle(
//                 color:
//                     color ??
//                     (bold ? AppColors.primaryBlue : AppColors.textPrimary),
//                 fontWeight: bold ? FontWeight.bold : FontWeight.w500,
//                 fontSize: bold ? 16 : 14,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   Widget _footer(bool editing, bool mobile) {
//     return Container(
//       width: double.infinity,
//       padding: EdgeInsets.symmetric(horizontal: mobile ? 10 : 18, vertical: 11),
//       decoration: BoxDecoration(
//         color: Colors.white,
//         border: Border(top: BorderSide(color: AppColors.border)),
//       ),
//       child: Wrap(
//         alignment: mobile ? WrapAlignment.center : WrapAlignment.end,
//         spacing: 10,
//         runSpacing: 8,
//         children: [
//           purchaseFooterButton(
//             text: 'Cancel',
//             primary: false,
//             onPressed: () => Navigator.pop(context),
//           ),
//           purchaseFooterButton(
//             text: editing ? 'Save Changes' : 'Create Purchase',
//             primary: true,
//             icon: Icons.save_outlined,
//             onPressed: savePurchase,
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ============================================================
// // PURCHASE DETAILS SCREEN
// // ============================================================

// class PurchaseDetailsScreen extends StatelessWidget {
//   final Purchase purchase;
//   const PurchaseDetailsScreen({super.key, required this.purchase});

//   @override
//   Widget build(BuildContext context) {
//     final p = purchase;
//     return Scaffold(
//       backgroundColor: AppColors.background,
//       appBar: AppBar(
//         backgroundColor: AppColors.primaryBlue,
//         foregroundColor: Colors.white,
//         title: const Text('Purchase Details'),
//       ),
//       body: LayoutBuilder(
//         builder: (context, constraints) {
//           final mobile = constraints.maxWidth < 600;
//           return Center(
//             child: ConstrainedBox(
//               constraints: const BoxConstraints(maxWidth: 1050),
//               child: ListView(
//                 padding: EdgeInsets.all(
//                   mobile
//                       ? 12
//                       : constraints.maxWidth < 900
//                       ? 18
//                       : 24,
//                 ),
//                 children: [
//                   purchaseHero(
//                     icon: Icons.receipt_long_outlined,
//                     title: 'Purchase Details',
//                     subtitle: 'View complete supplier purchase information',
//                   ),
//                   const SizedBox(height: 18),
//                   purchaseSection(
//                     icon: Icons.store_outlined,
//                     title: 'Supplier Information',
//                     subtitle: 'Supplier and invoice details',
//                     child: Column(
//                       children: [
//                         _detailRow('Purchase ID', p.purchaseId),
//                         _detailRow('Supplier / Shop Name', p.supplier),
//                         _detailRow('Contact Number', p.supplierPhone),
//                         _detailRow('Supplier Address', p.supplierAddress),
//                         _detailRow('Invoice Number', p.invoiceNumber),
//                         _detailRow('Branch', p.branch),
//                         _detailRow(
//                           'Purchase Date',
//                           purchaseDateText(p.purchaseDate),
//                         ),
//                       ],
//                     ),
//                   ),
//                   purchaseSection(
//                     icon: Icons.inventory_2_outlined,
//                     title: 'Purchase Status',
//                     subtitle: 'Current purchase status',
//                     child: _detailRow(
//                       'Purchase Status',
//                       p.purchaseStatus,
//                       bold: true,
//                     ),
//                   ),
//                   purchaseSection(
//                     icon: Icons.chair_outlined,
//                     title: 'Purchased Products',
//                     subtitle: 'Products included in this purchase',
//                     child: Column(
//                       children: p.items.asMap().entries.map((entry) {
//                         final index = entry.key;
//                         final item = entry.value;
//                         return Container(
//                           width: double.infinity,
//                           margin: const EdgeInsets.only(bottom: 10),
//                           padding: const EdgeInsets.all(12),
//                           decoration: BoxDecoration(
//                             color: AppColors.background,
//                             borderRadius: BorderRadius.circular(10),
//                             border: Border.all(color: AppColors.border),
//                           ),
//                           child: Column(
//                             children: [
//                               _detailRow(
//                                 'Product ${index + 1}',
//                                 item.product,
//                                 bold: true,
//                               ),
//                               _detailRow(
//                                 'Quantity',
//                                 item.quantity.toStringAsFixed(0),
//                               ),
//                               _detailRow(
//                                 'Product Total',
//                                 purchaseMoney(item.totalAmount),
//                                 bold: true,
//                               ),
//                             ],
//                           ),
//                         );
//                       }).toList(),
//                     ),
//                   ),
//                   purchaseSection(
//                     icon: Icons.account_balance_wallet_outlined,
//                     title: 'Payment Summary',
//                     subtitle: 'Purchase amount and payment status',
//                     child: Column(
//                       children: [
//                         _detailRow(
//                           'Total Purchase Amount',
//                           purchaseMoney(p.total),
//                           bold: true,
//                         ),
//                         _detailRow('Amount Paid', purchaseMoney(p.paidAmount)),
//                         _detailRow(
//                           'Pending Amount',
//                           purchaseMoney(p.balance),
//                           bold: true,
//                         ),
//                         _detailRow(
//                           'Payment Status',
//                           p.paymentStatus,
//                           bold: true,
//                         ),
//                       ],
//                     ),
//                   ),
//                   if (p.notes.isNotEmpty)
//                     purchaseSection(
//                       icon: Icons.notes_outlined,
//                       title: 'Additional Notes',
//                       subtitle: 'Purchase remarks',
//                       child: Text(p.notes),
//                     ),
//                   Center(
//                     child: purchaseFooterButton(
//                       text: 'Back to Purchases',
//                       primary: true,
//                       icon: Icons.arrow_back,
//                       onPressed: () => Navigator.pop(context),
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           );
//         },
//       ),
//     );
//   }

//   Widget _detailRow(String label, String value, {bool bold = false}) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 7),
//       child: Row(
//         children: [
//           Expanded(
//             child: Text(
//               label,
//               style: TextStyle(
//                 color: AppColors.textSecondary,
//                 fontWeight: bold ? FontWeight.bold : FontWeight.normal,
//               ),
//             ),
//           ),
//           const SizedBox(width: 8),
//           Flexible(
//             child: Text(
//               value,
//               textAlign: TextAlign.end,
//               style: TextStyle(
//                 color: bold ? AppColors.primaryBlue : AppColors.textPrimary,
//                 fontWeight: bold ? FontWeight.bold : FontWeight.w500,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ============================================================
// // RECORD SUPPLIER PAYMENT
// // ============================================================

// class PurchasePaymentScreen extends StatefulWidget {
//   final Purchase purchase;
//   const PurchasePaymentScreen({super.key, required this.purchase});

//   @override
//   State<PurchasePaymentScreen> createState() => _PurchasePaymentScreenState();
// }

// class _PurchasePaymentScreenState extends State<PurchasePaymentScreen> {
//   final formKey = GlobalKey<FormState>();
//   final amountController = TextEditingController();

//   @override
//   void dispose() {
//     amountController.dispose();
//     super.dispose();
//   }

//   void savePayment() {
//     if (!formKey.currentState!.validate()) return;
//     final amount = double.tryParse(amountController.text.trim());
//     if (amount == null || amount <= 0 || amount > widget.purchase.balance)
//       return;
//     Navigator.pop(context, amount);
//   }

//   @override
//   Widget build(BuildContext context) {
//     final p = widget.purchase;
//     return Scaffold(
//       backgroundColor: AppColors.background,
//       appBar: AppBar(
//         backgroundColor: AppColors.primaryBlue,
//         foregroundColor: Colors.white,
//         title: const Text('Record Supplier Payment'),
//       ),
//       body: Form(
//         key: formKey,
//         child: LayoutBuilder(
//           builder: (context, constraints) {
//             final mobile = constraints.maxWidth < 600;
//             final tablet =
//                 constraints.maxWidth >= 600 && constraints.maxWidth < 900;
//             return SingleChildScrollView(
//               padding: EdgeInsets.all(
//                 mobile
//                     ? 12
//                     : tablet
//                     ? 18
//                     : 24,
//               ),
//               child: Center(
//                 child: ConstrainedBox(
//                   constraints: const BoxConstraints(maxWidth: 850),
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.start,
//                     children: [
//                       purchaseHero(
//                         icon: Icons.payments_outlined,
//                         title: 'Record Payment',
//                         subtitle: 'Enter the payment details for this supplier',
//                       ),
//                       const SizedBox(height: 18),
//                       purchaseSection(
//                         icon: Icons.receipt_long_outlined,
//                         title: 'Purchase Information',
//                         subtitle: 'Purchase and supplier details',
//                         child: Column(
//                           children: [
//                             _summaryRow('Purchase ID', p.purchaseId),
//                             _summaryRow('Supplier Name', p.supplier),
//                             _summaryRow('Invoice Number', p.invoiceNumber),
//                             _summaryRow('Branch', p.branch),
//                           ],
//                         ),
//                       ),
//                       purchaseSection(
//                         icon: Icons.account_balance_wallet_outlined,
//                         title: 'Payment Summary',
//                         subtitle: 'Review purchase payment status',
//                         child: Column(
//                           children: [
//                             _summaryRow(
//                               'Purchase Total',
//                               purchaseMoney(p.total),
//                             ),
//                             _summaryRow(
//                               'Already Paid',
//                               purchaseMoney(p.paidAmount),
//                             ),
//                             _summaryRow(
//                               'Pending Amount',
//                               purchaseMoney(p.balance),
//                               highlight: true,
//                             ),
//                           ],
//                         ),
//                       ),
//                       purchaseSection(
//                         icon: Icons.payment_outlined,
//                         title: 'Payment Information',
//                         subtitle: 'Enter the amount you are paying now',
//                         child: Column(
//                           crossAxisAlignment: CrossAxisAlignment.start,
//                           children: [
//                             TextFormField(
//                               controller: amountController,
//                               keyboardType:
//                                   const TextInputType.numberWithOptions(
//                                     decimal: true,
//                                   ),
//                               decoration:
//                                   purchaseDecoration(
//                                     'Payment Amount *',
//                                     Icons.currency_rupee,
//                                   ).copyWith(
//                                     hintText: 'Enter payment amount',
//                                     helperText:
//                                         'Maximum payable: ${purchaseMoney(p.balance)}',
//                                   ),
//                               validator: (value) {
//                                 final amount = double.tryParse(
//                                   value?.trim() ?? '',
//                                 );
//                                 if (amount == null || amount <= 0) {
//                                   return 'Enter a valid payment amount';
//                                 }
//                                 if (amount > p.balance)
//                                   return 'Cannot exceed pending amount';
//                                 return null;
//                               },
//                             ),
//                             const SizedBox(height: 14),
//                             Container(
//                               width: double.infinity,
//                               padding: const EdgeInsets.all(13),
//                               decoration: BoxDecoration(
//                                 color: AppColors.lightBlueBackground,
//                                 borderRadius: BorderRadius.circular(10),
//                               ),
//                               child: Column(
//                                 crossAxisAlignment: CrossAxisAlignment.start,
//                                 children: [
//                                   const Text(
//                                     'Balance After Payment',
//                                     style: TextStyle(
//                                       color: AppColors.textSecondary,
//                                       fontSize: 12,
//                                     ),
//                                   ),
//                                   const SizedBox(height: 6),
//                                   ValueListenableBuilder<TextEditingValue>(
//                                     valueListenable: amountController,
//                                     builder: (context, value, child) {
//                                       final amount =
//                                           double.tryParse(value.text) ?? 0;
//                                       final remaining = (p.balance - amount)
//                                           .clamp(0, double.infinity)
//                                           .toDouble();
//                                       return Text(
//                                         purchaseMoney(remaining),
//                                         style: const TextStyle(
//                                           color: AppColors.primaryBlue,
//                                           fontSize: 21,
//                                           fontWeight: FontWeight.bold,
//                                         ),
//                                       );
//                                     },
//                                   ),
//                                 ],
//                               ),
//                             ),
//                           ],
//                         ),
//                       ),
//                       Wrap(
//                         alignment: mobile
//                             ? WrapAlignment.center
//                             : WrapAlignment.end,
//                         spacing: 10,
//                         runSpacing: 8,
//                         children: [
//                           purchaseFooterButton(
//                             text: 'Cancel',
//                             primary: false,
//                             onPressed: () => Navigator.pop(context),
//                           ),
//                           purchaseFooterButton(
//                             text: 'Save Payment',
//                             primary: true,
//                             icon: Icons.save_outlined,
//                             onPressed: savePayment,
//                           ),
//                         ],
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//             );
//           },
//         ),
//       ),
//     );
//   }

//   Widget _summaryRow(String label, String value, {bool highlight = false}) {
//     return Padding(
//       padding: const EdgeInsets.symmetric(vertical: 7),
//       child: Row(
//         children: [
//           Expanded(
//             child: Text(
//               label,
//               style: const TextStyle(color: AppColors.textSecondary),
//             ),
//           ),
//           const SizedBox(width: 8),
//           Flexible(
//             child: Text(
//               value,
//               textAlign: TextAlign.end,
//               style: TextStyle(
//                 color: highlight ? AppColors.warning : AppColors.textPrimary,
//                 fontWeight: FontWeight.bold,
//                 fontSize: highlight ? 16 : 14,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/purchases/purchases_api_service.dart';
import '../../core/theme/app_colors.dart';

// ============================================================
// BUSINESS ACCOUNTS
// ============================================================

const List<String> purchaseBusinessAccounts = [
  'Valarmathi Industries',
  'Sri Valarmathi Industries',
  'Sri Valarmathi Furnitures and Appliances',
];

// ============================================================
// BUSINESS ACCOUNT PREFIX
// ============================================================

String getBusinessAccountPrefix(String businessAccount) {
  switch (businessAccount) {
    case 'Valarmathi Industries':
      return 'VI';
    case 'Sri Valarmathi Industries':
      return 'SVI';
    case 'Sri Valarmathi Furnitures and Appliances':
      return 'SVFA';
    default:
      return 'VI';
  }
}

class PurchaseItemPayment {
  String paymentId;
  double amount;
  DateTime paymentDate;
  String paymentMethod;
  String referenceNumber;
  String notes;

  PurchaseItemPayment({
    this.paymentId = '',
    required this.amount,
    DateTime? paymentDate,
    this.paymentMethod = 'Cash',
    this.referenceNumber = '',
    this.notes = '',
  }) : paymentDate = paymentDate ?? DateTime.now();

  PurchaseItemPayment copy() => PurchaseItemPayment(
    paymentId: paymentId,
    amount: amount,
    paymentDate: paymentDate,
    paymentMethod: paymentMethod,
    referenceNumber: referenceNumber,
    notes: notes,
  );
}

class PurchaseItem {
  String product;
  String productId;
  String purchaseItemId;
  String databaseItemId;
  double quantity;
  double rate;
  double discountAmount;
  double gstRate;
  double returnedQuantity;

  // Dimension in feet (user enters). Inch is calculated.
  double widthFeet;
  double heightFeet;

  // Product-wise payment history
  List<PurchaseItemPayment> payments;

  PurchaseItem({
    required this.product,
    required this.quantity,
    double? totalAmount,
    this.productId = '',
    this.purchaseItemId = '',
    this.databaseItemId = '',
    double? rate,
    this.discountAmount = 0,
    this.gstRate = 0,
    this.returnedQuantity = 0,
    this.widthFeet = 0,
    this.heightFeet = 0,
    List<PurchaseItemPayment>? payments,
  }) : rate =
           rate ??
           ((quantity > 0 && totalAmount != null) ? totalAmount / quantity : 0),
       payments = payments ?? [];

  // feet -> inch (1 ft = 12 in)
  double get widthInch => widthFeet * 12;
  double get heightInch => heightFeet * 12;

  String get dimensionText => (widthFeet <= 0 || heightFeet <= 0)
      ? '-'
      : '${purchaseNumber(widthInch)} × ${purchaseNumber(heightInch)} in';

  double get subtotal => quantity * rate;

  double get taxableAmount =>
      (subtotal - discountAmount).clamp(0, double.infinity).toDouble();

  double get gstAmount => taxableAmount * gstRate / 100;

  double get lineTotal => taxableAmount + gstAmount;

  double get totalAmount => lineTotal;

  // Total paid for this product only
  double get paidAmount =>
      payments.fold(0.0, (sum, payment) => sum + payment.amount);

  // Remaining balance for this product only
  double get pendingAmount =>
      (lineTotal - paidAmount).clamp(0, double.infinity).toDouble();

  // Preserve IDs, dimensions and payment history during editing
  PurchaseItem copy() => PurchaseItem(
    product: product,
    productId: productId,
    purchaseItemId: purchaseItemId,
    databaseItemId: databaseItemId,
    quantity: quantity,
    rate: rate,
    discountAmount: discountAmount,
    gstRate: gstRate,
    returnedQuantity: returnedQuantity,
    widthFeet: widthFeet,
    heightFeet: heightFeet,
    payments: payments.map((payment) => payment.copy()).toList(),
  );
}

// ============================================================
// PURCHASE RETURN ITEM
// ============================================================

class PurchaseReturnItem {
  String product;
  String productId;
  String purchaseItemId;
  double purchasedQuantity;
  double previouslyReturnedQuantity;
  double returnQuantity;
  double rate;
  double discountAmount;
  double gstRate;

  PurchaseReturnItem({
    required this.product,
    required this.productId,
    required this.purchaseItemId,
    required this.purchasedQuantity,
    required this.previouslyReturnedQuantity,
    this.returnQuantity = 0,
    required this.rate,
    required this.discountAmount,
    required this.gstRate,
  });

  double get subtotal => returnQuantity * rate;

  double get taxableAmount {
    final discountPerUnit = purchasedQuantity > 0
        ? discountAmount / purchasedQuantity
        : 0;

    final returnDiscount = discountPerUnit * returnQuantity;

    return (subtotal - returnDiscount).clamp(0, double.infinity).toDouble();
  }

  double get gstAmount => taxableAmount * gstRate / 100;

  double get totalAmount => taxableAmount + gstAmount;
}

// ============================================================
// PURCHASE RETURN
// ============================================================

class PurchaseReturn {
  String returnId;
  String purchaseId;
  String databaseId;
  String supplier;
  String supplierPhone;
  String invoiceNumber;
  String businessAccount;
  DateTime returnDate;
  List<PurchaseReturnItem> items;
  String reason;
  String notes;
  String status;

  PurchaseReturn({
    required this.returnId,
    required this.purchaseId,
    required this.supplier,
    required this.supplierPhone,
    required this.invoiceNumber,
    required this.businessAccount,
    required this.returnDate,
    required this.items,
    required this.reason,
    this.notes = '',
    this.databaseId = '',
    this.status = 'PENDING',
  });

  double get totalAmount =>
      items.fold(0.0, (sum, item) => sum + item.totalAmount);

  double get totalQuantity =>
      items.fold(0.0, (sum, item) => sum + item.returnQuantity);
}

double returnJsonNumber(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? 0;
}

PurchaseReturn purchaseReturnFromDatabase(Map<String, dynamic> row) {
  final rawItems = row['items'];
  final itemRows = rawItems is List ? rawItems : [];

  return PurchaseReturn(
    databaseId: row['id']?.toString() ?? '',
    returnId: row['returnId']?.toString() ?? '',
    purchaseId: row['purchaseId']?.toString() ?? '',
    supplier: row['supplier']?.toString() ?? '',
    supplierPhone: row['supplierPhone']?.toString() ?? '',
    invoiceNumber: row['invoiceNumber']?.toString() ?? '',
    businessAccount: row['businessAccount']?.toString() ?? '',
    returnDate:
        DateTime.tryParse(row['returnDate']?.toString() ?? '') ??
        DateTime.now(),
    reason: row['reason']?.toString() ?? '',
    notes: row['notes']?.toString() ?? '',
    status: (row['status']?.toString() ?? 'PENDING').toUpperCase(),
    items: itemRows.whereType<Map>().map((raw) {
      final item = Map<String, dynamic>.from(raw);

      return PurchaseReturnItem(
        product: item['product']?.toString() ?? '',
        productId: item['productId']?.toString() ?? '',
        purchaseItemId: item['purchaseItemId']?.toString() ?? '',
        purchasedQuantity: returnJsonNumber(item['purchasedQuantity']),
        previouslyReturnedQuantity: returnJsonNumber(
          item['previouslyReturnedQuantity'],
        ),
        returnQuantity: returnJsonNumber(item['returnQuantity']),
        rate: returnJsonNumber(item['rate']),
        discountAmount: returnJsonNumber(item['discountAmount']),
        gstRate: returnJsonNumber(item['gstRate']),
      );
    }).toList(),
  );
}

// ============================================================
// PURCHASE
// ============================================================

class Purchase {
  String purchaseId;
  String databaseId;
  String supplierId;
  String supplier;
  String supplierPhone;
  String supplierAddress;
  String invoiceNumber;
  String businessAccount;
  DateTime purchaseDate;
  List<PurchaseItem> items;
  double paidAmount;
  String notes;
  String purchaseStatus;

  Purchase({
    required this.purchaseId,
    this.databaseId = '',
    required this.supplierId,
    required this.supplier,
    required this.supplierPhone,
    required this.supplierAddress,
    required this.invoiceNumber,
    required this.businessAccount,
    required this.purchaseDate,
    required this.items,
    this.paidAmount = 0,
    this.notes = '',
    this.purchaseStatus = 'DRAFT',
  }) {
    final prefix = getBusinessAccountPrefix(businessAccount);

    for (int i = 0; i < items.length; i++) {
      if (items[i].purchaseItemId.isEmpty) {
        items[i].purchaseItemId =
            '$prefix-$purchaseId-ITEM-${(i + 1).toString().padLeft(3, '0')}';
      }
    }
  }

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.subtotal);

  double get totalDiscount =>
      items.fold(0.0, (sum, item) => sum + item.discountAmount);

  double get taxableAmount =>
      items.fold(0.0, (sum, item) => sum + item.taxableAmount);

  double get gstAmount => items.fold(0.0, (sum, item) => sum + item.gstAmount);

  double get total => items.fold(0.0, (sum, item) => sum + item.lineTotal);

  // Product-wise payment calculation
  double get itemWisePaidAmount =>
      items.fold(0.0, (sum, item) => sum + item.paidAmount);

  // Existing overall payment + product-wise payments
  double get totalPaidAmount => itemWisePaidAmount;

  double get balance =>
      (total - totalPaidAmount).clamp(0, double.infinity).toDouble();

  String get paymentStatus {
    if (totalPaidAmount <= 0) return 'Pending';
    if (totalPaidAmount >= total) return 'Paid';
    return 'Partially Paid';
  }
}

double _purchaseDouble(dynamic value) =>
    double.tryParse(value?.toString() ?? '') ?? 0;

Purchase purchaseFromDatabase(Map<String, dynamic> row) {
  final rawItems = row['items'] as List? ?? [];

  final items = rawItems.map((raw) {
    final item = Map<String, dynamic>.from(raw as Map);

    final rawPayments = item['payments'] as List? ?? [];

    final payments = rawPayments.map((rawPayment) {
      final payment = Map<String, dynamic>.from(rawPayment as Map);

      final dbMethod = payment['method']?.toString() ?? 'cash';

      String displayMethod;

      switch (dbMethod.toLowerCase()) {
        case 'upi':
          displayMethod = 'UPI';
          break;
        case 'bank_transfer':
          displayMethod = 'Bank Transfer';
          break;
        case 'cheque':
          displayMethod = 'Cheque';
          break;
        case 'card':
          displayMethod = 'Card';
          break;
        default:
          displayMethod = 'Cash';
      }

      return PurchaseItemPayment(
        paymentId:
            payment['payment_no']?.toString() ??
            payment['id']?.toString() ??
            '',
        amount: _purchaseDouble(payment['amount']),
        paymentDate:
            DateTime.tryParse(payment['payment_date']?.toString() ?? '') ??
            DateTime.now(),
        paymentMethod: displayMethod,
        referenceNumber: payment['reference_no']?.toString() ?? '',
        notes: payment['notes']?.toString() ?? '',
      );
    }).toList();

    return PurchaseItem(
      product: item['product_name']?.toString() ?? '',
      productId: 'PROD-${item['product_id']}',
      purchaseItemId: item['item_code']?.toString() ?? '',
      databaseItemId: item['id']?.toString() ?? '',
      quantity: _purchaseDouble(item['quantity']),
      rate: _purchaseDouble(item['rate']),
      discountAmount: _purchaseDouble(item['discount_amount']),
      gstRate: _purchaseDouble(item['gst_rate']),
      returnedQuantity: _purchaseDouble(item['returned_quantity']),
      widthFeet: _purchaseDouble(item['width_ft']),
      heightFeet: _purchaseDouble(item['height_ft']),
      payments: payments,
    );
  }).toList();

  return Purchase(
    databaseId: row['id']?.toString() ?? '',
    purchaseId: row['purchase_no']?.toString() ?? row['id']?.toString() ?? '',
    supplierId: 'SUP-${row['supplier_id']}',
    supplier: row['supplier_name']?.toString() ?? '',
    supplierPhone: row['supplier_phone']?.toString() ?? '',
    supplierAddress: row['supplier_address']?.toString() ?? '',
    invoiceNumber: row['supplier_invoice_no']?.toString() ?? '',
    businessAccount: row['business_account']?.toString() ?? '',
    purchaseDate: parsePurchaseDate(row['purchase_date']),
    items: items,
    paidAmount: _purchaseDouble(row['amount_paid']),
    notes: row['notes']?.toString() ?? '',
    purchaseStatus: row['status']?.toString().toUpperCase() ?? 'DRAFT',
  );
}

// ============================================================
// SHARED UI HELPERS
// ============================================================

InputDecoration purchaseDecoration(
  String label,
  IconData icon, {
  String? hint,
}) {
  return InputDecoration(
    labelText: label,
    hintText: hint,
    prefixIcon: Icon(icon, size: 19),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 14),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.4),
    ),
  );
}

Widget purchaseSection({
  required IconData icon,
  required String title,
  required String subtitle,
  required Widget child,
}) {
  return Container(
    width: double.infinity,
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.035),
          blurRadius: 8,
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
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.lightBlueBackground,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: AppColors.primaryBlue, size: 20),
            ),
            const SizedBox(width: 11),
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
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        child,
      ],
    ),
  );
}

Widget purchaseHero({
  required IconData icon,
  required String title,
  required String subtitle,
}) {
  return Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [AppColors.primaryBlue, AppColors.deepBlue],
      ),
      borderRadius: BorderRadius.circular(15),
    ),
    child: Row(
      children: [
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(11),
          ),
          child: Icon(icon, color: Colors.white, size: 25),
        ),
        const SizedBox(width: 13),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.86),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget purchaseFooterButton({
  required String text,
  required VoidCallback onPressed,
  required bool primary,
  IconData? icon,
}) {
  return SizedBox(
    height: 44,
    child: primary
        ? ElevatedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon ?? Icons.save_outlined, size: 17),
            label: Text(text),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.brandGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
          )
        : OutlinedButton(
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryBlue,
              side: const BorderSide(color: AppColors.primaryBlue),
              padding: const EdgeInsets.symmetric(horizontal: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(9),
              ),
            ),
            child: Text(text),
          ),
  );
}

String purchaseMoney(double value) => '₹${value.toStringAsFixed(2)}';

// 72.0 -> "72", 72.5 -> "72.50"
String purchaseNumber(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(2);

String purchaseDateText(DateTime value) =>
    '${value.day.toString().padLeft(2, '0')}/'
    '${value.month.toString().padLeft(2, '0')}/${value.year}';

DateTime parsePurchaseDate(dynamic value) {
  final raw = value?.toString() ?? '';

  if (raw.length >= 10) {
    final datePart = raw.substring(0, 10);
    final parts = datePart.split('-');

    if (parts.length == 3) {
      return DateTime(
        int.parse(parts[0]),
        int.parse(parts[1]),
        int.parse(parts[2]),
      );
    }
  }

  return DateTime.now();
}

// ============================================================
// PURCHASES DASHBOARD
// ============================================================

class PurchasesScreen extends StatefulWidget {
  const PurchasesScreen({super.key});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final searchController = TextEditingController();
  String selectedStatus = 'All';
  String selectedBusinessAccount = 'All';

  final businessAccounts = ['All', ...purchaseBusinessAccounts];
  final statuses = ['All', 'Pending', 'Partially Paid', 'Paid'];
  String selectedPurchaseStatus = 'All';

  final purchaseStatuses = ['All', 'DRAFT', 'RECEIVED', 'CANCELLED'];
  List<PurchaseReturn> purchaseReturns = [];

  String generateReturnId() {
    final year = DateTime.now().year;
    final nextNumber = purchaseReturns.length + 1;

    return 'PR-$year-${nextNumber.toString().padLeft(3, '0')}';
  }

  Future<void> openReturn(Purchase purchase) async {
    final result = await Navigator.push<PurchaseReturn>(
      context,
      MaterialPageRoute(
        builder: (_) => PurchaseReturnScreen(
          purchase: purchase,
          returnId: generateReturnId(),
        ),
      ),
    );

    if (result == null || !mounted) return;
    setState(() {
      purchaseReturns.add(result);
    });
  }

  Future<void> openReturnHistory() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PurchaseReturnHistoryScreen(
          returns: purchaseReturns,
          onStatusChanged: handleReturnStatusChanged,
        ),
      ),
    );
  }

  final List<Purchase> purchases = [];

  bool isLoadingPurchases = false;

  @override
  void initState() {
    super.initState();
    loadPurchases();
  }

  Future<void> loadPurchases() async {
    if (mounted) {
      setState(() => isLoadingPurchases = true);
    }

    try {
      final rows = await PurchasesApiService.instance.getPurchases();

      final loaded = rows.map(purchaseFromDatabase).toList();

      if (!mounted) return;

      setState(() {
        purchases
          ..clear()
          ..addAll(loaded);
        isLoadingPurchases = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => isLoadingPurchases = false);

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Unable to load purchases: $e')));
    }
  }

  Future<void> handleReturnStatusChanged(
    PurchaseReturn returnItem,
    String newStatus,
  ) async {
    if (returnItem.status == 'RETURNED') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This return is already completed')),
      );
      return;
    }

    final expectedStatus = returnItem.status == 'PENDING'
        ? 'APPROVED'
        : returnItem.status == 'APPROVED'
        ? 'RETURNED'
        : '';

    if (newStatus != expectedStatus) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid return status change')),
      );
      return;
    }

    if (returnItem.databaseId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Return database ID is missing')),
      );
      return;
    }

    try {
      await PurchasesApiService.instance.updatePurchaseReturnStatus(
        returnItem.databaseId,
        newStatus,
      );

      if (!mounted) return;

      setState(() {
        returnItem.status = newStatus;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Return status updated to $newStatus')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to update return status: $e')),
      );
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  double get totalPurchase => purchases.fold(0, (s, p) => s + p.total);
  double get totalPaid => purchases.fold(0, (s, p) => s + p.totalPaidAmount);
  double get totalPending => purchases.fold(0, (s, p) => s + p.balance);
  int get pendingCount => purchases.where((p) => p.balance > 0).length;

  List<Purchase> get filteredPurchases {
    final query = searchController.text.trim().toLowerCase();
    return purchases.where((p) {
      final searchMatch =
          query.isEmpty ||
          p.purchaseId.toLowerCase().contains(query) ||
          p.supplier.toLowerCase().contains(query) ||
          p.invoiceNumber.toLowerCase().contains(query) ||
          p.items.any((i) => i.product.toLowerCase().contains(query));
      final statusMatch =
          selectedStatus == 'All' || p.paymentStatus == selectedStatus;
      final businessAccountMatch =
          selectedBusinessAccount == 'All' ||
          p.businessAccount == selectedBusinessAccount;

      final purchaseStatusMatch =
          selectedPurchaseStatus == 'All' ||
          p.purchaseStatus == selectedPurchaseStatus;

      return searchMatch &&
          statusMatch &&
          businessAccountMatch &&
          purchaseStatusMatch;
    }).toList();
  }

  int purchaseSequence = 1;
  int productSequence = 1;

  int getNextSequence(List<String> ids) {
    int maxNumber = 0;

    for (final id in ids) {
      final number = int.tryParse(id.split('-').last);

      if (number != null && number > maxNumber) {
        maxNumber = number;
      }
    }

    return maxNumber + 1;
  }

  String generatePurchaseId() {
    final year = DateTime.now().year;

    return 'PUR-$year-${(purchaseSequence++).toString().padLeft(3, '0')}';
  }

  String generateProductId() {
    final existingIds = purchases
        .expand((p) => p.items)
        .map((item) => item.productId)
        .toList();

    final nextNumber = getNextSequence(existingIds);

    final number = nextNumber > productSequence ? nextNumber : productSequence;

    productSequence = number + 1;

    return 'PROD-${number.toString().padLeft(3, '0')}';
  }

  String getSupplierId(String supplierName) {
    final name = supplierName.trim().toLowerCase();

    for (final purchase in purchases) {
      if (purchase.supplier.trim().toLowerCase() == name) {
        return purchase.supplierId;
      }
    }

    int maxId = 0;

    for (final purchase in purchases) {
      final number = int.tryParse(purchase.supplierId.replaceFirst('SUP-', ''));

      if (number != null && number > maxId) {
        maxId = number;
      }
    }

    return 'SUP-${(maxId + 1).toString().padLeft(3, '0')}';
  }

  Future<void> openForm([Purchase? existing]) async {
    final result = await Navigator.push<Purchase>(
      context,
      MaterialPageRoute(
        builder: (_) => PurchaseFormScreen(
          existing: existing,
          purchaseId: existing?.purchaseId ?? generatePurchaseId(),
          businessAccounts: purchaseBusinessAccounts,
          getSupplierId: getSupplierId,
          generateProductId: generateProductId,
        ),
      ),
    );

    if (result == null || !mounted) return;

    await loadPurchases();
  }

  Future<void> openDetails(Purchase p) async {
    if (p.databaseId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Purchase database ID is missing.')),
      );
      return;
    }

    try {
      final row = await PurchasesApiService.instance.getPurchase(p.databaseId);

      final latestPurchase = purchaseFromDatabase(row);

      if (!mounted) return;

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PurchaseDetailsScreen(purchase: latestPurchase),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to load purchase details: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> openPayment(Purchase p) async {
    if (p.balance <= 0) return;

    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PurchasePaymentScreen(purchase: p)),
    );

    if (saved == true && mounted) {
      await loadPurchases();
    }
  }

  Future<void> deletePurchase(Purchase p) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Purchase'),
        content: Text(
          'Delete ${p.purchaseId}? This purchase will be moved out of the dashboard but its database records will be preserved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    if (p.databaseId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Purchase database ID is missing.')),
      );
      return;
    }

    try {
      await PurchasesApiService.instance.deletePurchase(p.databaseId);

      if (!mounted) return;

      await loadPurchases();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Purchase deleted successfully.'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Purchase delete failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final mobile = width < 600;
            final tablet = width >= 600 && width < 1050;
            return SingleChildScrollView(
              padding: EdgeInsets.all(
                mobile
                    ? 12
                    : tablet
                    ? 16
                    : 24,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  _header(mobile, tablet),
                  SizedBox(height: mobile ? 14 : 20),
                  _statistics(width),
                  SizedBox(height: mobile ? 14 : 20),
                  _filters(width),
                  const SizedBox(height: 12),

                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: openReturnHistory,
                      icon: const Icon(Icons.history, size: 18),
                      label: const Text('Return History'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.brandGreen,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 13,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),
                  width < 850 ? _mobileList() : _desktopTable(),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _header(bool mobile, bool tablet) {
    final button = FilledButton.icon(
      onPressed: () => openForm(),
      icon: const Icon(Icons.add, size: 18),
      label: Text(mobile ? 'Add Purchase' : 'New Purchase'),
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.brandGreen,
        foregroundColor: Colors.white,
        padding: EdgeInsets.symmetric(
          horizontal: mobile ? 14 : 18,
          vertical: 13,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
      ),
    );

    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Purchases',
          style: TextStyle(
            fontSize: mobile
                ? 22
                : tablet
                ? 25
                : 29,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Manage furniture suppliers and purchase payments',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
        ),
      ],
    );

    if (mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [title, const SizedBox(height: 12), button],
      );
    }
    return Row(
      children: [
        Expanded(child: title),
        button,
      ],
    );
  }

  Widget _statistics(double width) {
    final mobile = width < 600;
    final tablet = width >= 600 && width < 1050;
    final columns = mobile
        ? 2
        : tablet
        ? 2
        : 4;
    final cards = [
      _statCard(
        'Total Purchase',
        purchaseMoney(totalPurchase),
        Icons.shopping_bag_outlined,
        AppColors.primaryBlue,
      ),
      _statCard(
        'Amount Paid',
        purchaseMoney(totalPaid),
        Icons.payments_outlined,
        AppColors.success,
      ),
      _statCard(
        'Pending Amount',
        purchaseMoney(totalPending),
        Icons.account_balance_wallet_outlined,
        AppColors.warning,
      ),
      _statCard(
        'Pending Purchases',
        '$pendingCount',
        Icons.pending_actions,
        AppColors.info,
      ),
    ];
    return GridView.count(
      crossAxisCount: columns,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      childAspectRatio: mobile
          ? 1.45
          : tablet
          ? 2.0
          : 2.25,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      children: cards,
    );
  }

  Widget _statCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filters(double width) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final mobile = availableWidth < 600;
        final tablet = availableWidth >= 600 && availableWidth < 900;

        final searchField = SizedBox(
          width: mobile || tablet ? availableWidth : 270,
          child: TextField(
            controller: searchController,
            onChanged: (_) => setState(() {}),
            decoration: purchaseDecoration(
              'Search supplier, product or invoice',
              Icons.search,
            ),
          ),
        );

        final statusField = SizedBox(
          width: mobile
              ? availableWidth
              : tablet
              ? (availableWidth - 10) / 2
              : 165,
          child: _filterDropdown(
            'Payment Status',
            selectedStatus,
            statuses,
            (v) => setState(() => selectedStatus = v ?? 'All'),
          ),
        );
        final purchaseStatusField = SizedBox(
          width: mobile
              ? availableWidth
              : tablet
              ? (availableWidth - 10) / 2
              : 165,
          child: _filterDropdown(
            'Purchase Status',
            selectedPurchaseStatus,
            purchaseStatuses,
            (v) => setState(() => selectedPurchaseStatus = v ?? 'All'),
          ),
        );

        final branchField = SizedBox(
          width: mobile
              ? availableWidth
              : tablet
              ? (availableWidth - 10) / 2
              : 165,
          child: _filterDropdown(
            'Business Account',
            selectedBusinessAccount,
            businessAccounts,
            (v) => setState(() => selectedBusinessAccount = v ?? 'All'),
          ),
        );

        // Mobile: every filter gets the complete available width.
        if (mobile) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchField,
              const SizedBox(height: 10),
              statusField,
              const SizedBox(height: 10),
              purchaseStatusField,
              const SizedBox(height: 10),
              branchField,
            ],
          );
        }
        // Tablet: search on its own row, dropdowns share the next row.
        if (tablet) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              searchField,
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(child: statusField),
                  const SizedBox(width: 10),
                  Expanded(child: purchaseStatusField),
                ],
              ),
              const SizedBox(height: 10),
              branchField,
            ],
          );
        }

        // Laptop / desktop: keep all filters compact in one row.
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            searchField,
            statusField,
            purchaseStatusField,
            branchField,
          ],
        );
      },
    );
  }

  Widget _filterDropdown(
    String label,
    String value,
    List<String> options,
    ValueChanged<String?> onChanged,
  ) {
    return DropdownButtonFormField<String>(
      initialValue: value,
      isExpanded: true,
      decoration: purchaseDecoration(label, Icons.filter_list),
      items: options
          .map(
            (v) => DropdownMenuItem(
              value: v,
              child: Text(v, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: onChanged,
    );
  }

  Widget _desktopTable() {
    final rows = filteredPurchases;

    if (rows.isEmpty) {
      return const Center(child: Text('No purchases found'));
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowColor: WidgetStateProperty.all(
            AppColors.lightBlueBackground,
          ),
          dataRowMinHeight: 68,
          dataRowMaxHeight: 76,
          columnSpacing: 32,
          horizontalMargin: 16,
          columns: const [
            DataColumn(label: Text('S.No.')),
            DataColumn(label: Text('Purchase ID')),
            DataColumn(label: Text('Purchase Item ID')),
            DataColumn(label: Text('Supplier Details')),
            DataColumn(label: Text('Supplier ID')),
            DataColumn(label: Text('Invoice No.')),
            DataColumn(label: Text('Business Account')),
            DataColumn(label: Text('Date')),
            DataColumn(label: Text('Product ID')),
            DataColumn(label: Text('Product Name')),
            DataColumn(label: Text('Dimension')),
            DataColumn(label: Text('Quantity')),
            DataColumn(label: Text('GST')),
            DataColumn(label: Text('Discount')),
            DataColumn(label: Text('Total')),
            DataColumn(label: Text('Amount Paid')),
            DataColumn(label: Text('Balance Amount')),
            DataColumn(label: Text('Payment Status')),
            DataColumn(label: Text('Purchase Status')),
            DataColumn(label: Text('Actions')),
          ],

          rows: rows.expand((p) {
            final serialNo = rows.indexOf(p) + 1;
            return p.items.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;

              return DataRow(
                cells: [
                  DataCell(Text(index == 0 ? serialNo.toString() : '')),
                  // 1 Purchase ID
                  DataCell(Text(p.purchaseId)),

                  // 2 Purchase Item ID
                  DataCell(
                    SizedBox(
                      width: 170,
                      child: Text(
                        item.purchaseItemId.isEmpty ? '-' : item.purchaseItemId,
                      ),
                    ),
                  ),

                  // 3 Supplier Details
                  DataCell(
                    SizedBox(
                      width: 170,
                      child: Text(
                        p.supplier,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),

                  // 4 Supplier ID
                  DataCell(
                    Text(
                      p.supplierId,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  ),

                  // 5 Invoice No.
                  DataCell(Text(p.invoiceNumber)),

                  // 6 Business Account
                  DataCell(
                    SizedBox(
                      width: 180,
                      child: Text(
                        p.businessAccount,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),

                  // 7 Date
                  DataCell(Text(purchaseDateText(p.purchaseDate))),

                  // 8 Product ID
                  DataCell(
                    SizedBox(
                      width: 90,
                      child: Text(
                        item.productId.isEmpty ? '-' : item.productId,
                      ),
                    ),
                  ),

                  // 9 Product Name
                  DataCell(
                    SizedBox(
                      width: 200,
                      child: Text(
                        item.product,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),

                  // 10 Dimension
                  DataCell(Text(item.dimensionText)),

                  // 11 Quantity
                  DataCell(Text(purchaseNumber(item.quantity))),

                  // 12 GST
                  DataCell(Text('${purchaseNumber(item.gstRate)}%')),

                  // 13 Discount
                  DataCell(Text(purchaseMoney(item.discountAmount))),

                  // 14 Product Total
                  DataCell(
                    Text(
                      purchaseMoney(item.lineTotal),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),

                  // 15 Amount Paid
                  DataCell(
                    Text(
                      purchaseMoney(item.paidAmount),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        color: Colors.green,
                      ),
                    ),
                  ),

                  // 16 Balance Amount
                  DataCell(
                    Text(
                      purchaseMoney(item.pendingAmount),
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: item.pendingAmount > 0
                            ? Colors.red
                            : Colors.green,
                      ),
                    ),
                  ),

                  // 17 Payment Status
                  DataCell(_statusBadge(p.paymentStatus)),
                  // 18 Purchase Status
                  DataCell(_purchaseStatusBadge(p.purchaseStatus)),

                  // 19 Actions - only first product row
                  DataCell(
                    index == 0
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'View',
                                onPressed: () => openDetails(p),
                                icon: const Icon(Icons.visibility_outlined),
                              ),
                              IconButton(
                                tooltip: 'Edit',
                                onPressed: () => openForm(p),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                              IconButton(
                                tooltip: 'Record Payment',
                                onPressed: p.balance > 0
                                    ? () => openPayment(p)
                                    : null,
                                icon: const Icon(Icons.payments_outlined),
                              ),
                              if (p.purchaseStatus == 'RECEIVED')
                                IconButton(
                                  tooltip: 'Return',
                                  onPressed: () => openReturn(p),
                                  icon: const Icon(
                                    Icons.assignment_return_outlined,
                                    color: AppColors.warning,
                                  ),
                                ),
                              IconButton(
                                tooltip: 'Delete',
                                onPressed: () => deletePurchase(p),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  color: AppColors.error,
                                ),
                              ),
                            ],
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              );
            });
          }).toList(),
        ),
      ),
    );
  }

  Widget _mobileList() {
    final rows = filteredPurchases;

    if (rows.isEmpty) {
      return const Center(child: Text('No purchases found'));
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(rows.length, (index) {
        final p = rows[index];

        return Card(
          color: Colors.white,
          margin: const EdgeInsets.only(bottom: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          child: Padding(
            padding: const EdgeInsets.all(13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        p.purchaseId,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                    ),
                    _statusBadge(p.paymentStatus),
                  ],
                ),

                const SizedBox(height: 8),

                // Supplier name (shown once)
                Text(
                  p.supplier,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 5),

                Text('Invoice No: ${p.invoiceNumber}'),
                Text('Business Account: ${p.businessAccount}'),
                Text('Date: ${purchaseDateText(p.purchaseDate)}'),

                const Divider(height: 18),

                const Text(
                  'Purchased Products',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryBlue,
                  ),
                ),

                const SizedBox(height: 8),

                ...p.items.map((item) {
                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.product,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 5),
                        Text('Purchase Item ID: ${item.purchaseItemId}'),
                        Text('Dimension: ${item.dimensionText}'),
                        Text('Quantity: ${purchaseNumber(item.quantity)}'),
                        Text('GST: ${purchaseNumber(item.gstRate)}%'),
                        Text('Discount: ${purchaseMoney(item.discountAmount)}'),
                        Text(
                          'Total: ${purchaseMoney(item.lineTotal)}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  );
                }),

                const SizedBox(height: 5),

                Row(
                  children: [
                    const Text(
                      'Payment Status: ',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    _statusBadge(p.paymentStatus),
                  ],
                ),

                const SizedBox(height: 7),

                Row(
                  children: [
                    const Text(
                      'Purchase Status: ',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    _purchaseStatusBadge(p.purchaseStatus),
                  ],
                ),

                const SizedBox(height: 8),

                Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 2,
                  children: [
                    _mobileAction(
                      'View',
                      Icons.visibility_outlined,
                      () => openDetails(p),
                    ),
                    _mobileAction(
                      'Edit',
                      Icons.edit_outlined,
                      () => openForm(p),
                    ),
                    if (p.balance > 0)
                      _mobileAction(
                        'Pay',
                        Icons.payments_outlined,
                        () => openPayment(p),
                      ),
                    if (p.purchaseStatus == 'RECEIVED')
                      _mobileAction(
                        'Return',
                        Icons.assignment_return_outlined,
                        () => openReturn(p),
                        color: AppColors.warning,
                      ),

                    _mobileAction(
                      'Delete',
                      Icons.delete_outline,
                      () => deletePurchase(p),
                      color: AppColors.error,
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _mobileAction(
    String label,
    IconData icon,
    VoidCallback action, {
    Color color = AppColors.primaryBlue,
  }) {
    return TextButton.icon(
      onPressed: action,
      icon: Icon(icon, size: 16, color: color),
      label: Text(label, style: TextStyle(fontSize: 12, color: color)),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }

  Widget _statusBadge(String status) {
    final color = status == 'Paid'
        ? AppColors.success
        : status == 'Partially Paid'
        ? AppColors.warning
        : AppColors.textSecondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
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

  Widget _purchaseStatusBadge(String status) {
    final color = status == 'RECEIVED'
        ? AppColors.success
        : status == 'CANCELLED'
        ? AppColors.error
        : AppColors.warning;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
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
}

// ============================================================
// ADD / EDIT PURCHASE FORM
// ============================================================

class PurchaseFormScreen extends StatefulWidget {
  final Purchase? existing;
  final List<String> businessAccounts;
  final String purchaseId;
  final String Function(String) getSupplierId;
  final String Function() generateProductId;

  const PurchaseFormScreen({
    super.key,
    this.existing,
    required this.businessAccounts,
    required this.purchaseId,
    required this.getSupplierId,
    required this.generateProductId,
  });

  @override
  State<PurchaseFormScreen> createState() => _PurchaseFormScreenState();
}

class _PurchaseFormScreenState extends State<PurchaseFormScreen> {
  final formKey = GlobalKey<FormState>();
  final supplierController = TextEditingController();
  final supplierIdController = TextEditingController();
  final phoneController = TextEditingController();
  final addressController = TextEditingController();
  final invoiceController = TextEditingController();
  final notesController = TextEditingController();

  late List<PurchaseItem> items;
  late String businessAccount;
  late DateTime purchaseDate;
  late String purchaseStatus;

  @override
  void initState() {
    super.initState();

    final p = widget.existing;

    supplierController.text = p?.supplier ?? '';
    supplierIdController.text = p?.supplierId ?? '';
    phoneController.text = p?.supplierPhone ?? '';
    addressController.text = p?.supplierAddress ?? '';
    invoiceController.text = p?.invoiceNumber ?? '';
    notesController.text = p?.notes ?? '';

    if (p != null) {
      // Existing purchase - preserve old IDs, dimensions and payments
      items = p.items.map((i) => i.copy()).toList();
    } else {
      // New purchase - generate automatic IDs
      items = [
        PurchaseItem(
          product: '',
          quantity: 1,
          totalAmount: 0,
          productId: widget.generateProductId(),
        ),
      ];
    }

    businessAccount =
        p?.businessAccount ??
        (widget.businessAccounts.isNotEmpty
            ? widget.businessAccounts.first
            : '');
    purchaseDate = p?.purchaseDate ?? DateTime.now();
    purchaseStatus = p?.purchaseStatus ?? 'DRAFT';
  }

  @override
  void dispose() {
    supplierController.dispose();
    supplierIdController.dispose();
    phoneController.dispose();
    addressController.dispose();
    invoiceController.dispose();
    notesController.dispose();
    super.dispose();
  }

  double get subtotal => items.fold(0.0, (sum, item) => sum + item.subtotal);

  double get totalDiscount =>
      items.fold(0.0, (sum, item) => sum + item.discountAmount);

  double get taxableAmount =>
      items.fold(0.0, (sum, item) => sum + item.taxableAmount);

  double get gstAmount => items.fold(0.0, (sum, item) => sum + item.gstAmount);

  double get total => items.fold(0.0, (sum, item) => sum + item.lineTotal);

  Future<void> pickPurchaseDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: purchaseDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) setState(() => purchaseDate = picked);
  }

  Future<void> savePurchase() async {
    if (!formKey.currentState!.validate()) return;

    if (items.any(
      (i) =>
          i.product.trim().isEmpty ||
          i.quantity <= 0 ||
          i.totalAmount <= 0 ||
          i.widthFeet <= 0 ||
          i.heightFeet <= 0,
    )) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Enter valid product details including width and height.',
          ),
        ),
      );
      return;
    }

    final old = widget.existing;

    final purchaseDateValue =
        '${purchaseDate.year.toString().padLeft(4, '0')}-'
        '${purchaseDate.month.toString().padLeft(2, '0')}-'
        '${purchaseDate.day.toString().padLeft(2, '0')}';

    final payload = {
      'businessAccount': businessAccount,
      'supplier': supplierController.text.trim(),
      'supplierPhone': phoneController.text.trim(),
      'supplierAddress': addressController.text.trim(),
      'invoiceNumber': invoiceController.text.trim(),
      'purchaseDate': purchaseDateValue,
      'purchaseStatus': purchaseStatus,
      'notes': notesController.text.trim(),
      'items': items
          .map(
            (i) => {
              'databaseItemId': i.databaseItemId,
              'product': i.product.trim(),
              'quantity': i.quantity,
              'rate': i.rate,
              'discountAmount': i.discountAmount,
              'gstRate': i.gstRate,
              'widthFeet': i.widthFeet,
              'heightFeet': i.heightFeet,
            },
          )
          .toList(),
    };

    try {
      // --------------------------------
      // EDIT EXISTING PURCHASE
      // --------------------------------

      if (old != null) {
        if (old.databaseId.isEmpty) {
          throw Exception('Purchase database ID is missing.');
        }

        await PurchasesApiService.instance.updatePurchase(
          old.databaseId,
          payload,
        );

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Purchase updated successfully.'),
            backgroundColor: Colors.green,
          ),
        );

        Navigator.pop(
          context,
          Purchase(
            databaseId: old.databaseId,
            purchaseId: old.purchaseId,
            supplierId: old.supplierId,
            supplier: supplierController.text.trim(),
            supplierPhone: phoneController.text.trim(),
            supplierAddress: addressController.text.trim(),
            invoiceNumber: invoiceController.text.trim(),
            businessAccount: businessAccount,
            purchaseDate: purchaseDate,
            items: items.map((i) => i.copy()).toList(),
            paidAmount: old.paidAmount,
            notes: notesController.text.trim(),
            purchaseStatus: purchaseStatus,
          ),
        );

        return;
      }

      // --------------------------------
      // CREATE NEW PURCHASE
      // --------------------------------

      final response = await PurchasesApiService.instance.createPurchase(
        payload,
      );

      if (!mounted) return;

      final saved = response['purchase'];

      if (saved is! Map || saved['purchase_no'] == null) {
        throw Exception('Purchase number missing in server response.');
      }

      final purchaseNo = saved['purchase_no'].toString();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Purchase created successfully.'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(
        context,
        Purchase(
          databaseId: saved['id']?.toString() ?? '',
          purchaseId: purchaseNo,
          supplierId: '',
          supplier: supplierController.text.trim(),
          supplierPhone: phoneController.text.trim(),
          supplierAddress: addressController.text.trim(),
          invoiceNumber: invoiceController.text.trim(),
          businessAccount: businessAccount,
          purchaseDate: purchaseDate,
          items: items.map((i) => i.copy()).toList(),
          paidAmount: 0,
          notes: notesController.text.trim(),
          purchaseStatus: purchaseStatus,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            old != null
                ? 'Purchase update failed: $e'
                : 'Purchase save failed: $e',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.existing != null;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        title: Text(editing ? 'Edit Purchase' : 'New Purchase'),
      ),
      body: Form(
        key: formKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final mobile = width < 600;
            final tablet = width >= 600 && width < 900;
            final compact = mobile;
            return Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(
                      mobile
                          ? 12
                          : tablet
                          ? 18
                          : 24,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1050),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            purchaseHero(
                              icon: Icons.shopping_bag_outlined,
                              title: editing
                                  ? 'Edit Purchase'
                                  : 'Create Purchase',
                              subtitle:
                                  'Enter supplier and purchase information',
                            ),
                            const SizedBox(height: 18),
                            purchaseSection(
                              icon: Icons.store_outlined,
                              title: 'Supplier Details',
                              subtitle:
                                  'Enter supplier and invoice information',
                              child: Column(
                                children: [
                                  _responsiveFields(
                                    compact,
                                    _textField(
                                      supplierController,
                                      'Supplier / Shop Name *',
                                      Icons.store_outlined,
                                      required: true,
                                      onChanged: (value) {
                                        setState(() {
                                          supplierIdController.text =
                                              value.trim().isEmpty
                                              ? ''
                                              : widget.getSupplierId(value);
                                        });
                                      },
                                    ),
                                    _textField(
                                      phoneController,
                                      'Contact Number',
                                      Icons.phone_outlined,
                                      keyboard: TextInputType.phone,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  TextFormField(
                                    controller: supplierIdController,
                                    readOnly: true,
                                    decoration:
                                        purchaseDecoration(
                                          'Supplier ID',
                                          Icons.badge_outlined,
                                        ).copyWith(
                                          hintText: 'Automatically assigned',
                                        ),
                                  ),
                                  const SizedBox(height: 14),
                                  _textField(
                                    addressController,
                                    'Supplier Address',
                                    Icons.location_on_outlined,
                                    maxLines: 2,
                                  ),
                                  const SizedBox(height: 14),
                                  _responsiveFields(
                                    compact,
                                    _textField(
                                      invoiceController,
                                      'Supplier Invoice Number',
                                      Icons.receipt_long_outlined,
                                    ),
                                    _businessAccountDropdown(),
                                  ),
                                  const SizedBox(height: 14),
                                  _responsiveFields(
                                    compact,
                                    _dateField(),
                                    _purchaseIdField(),
                                  ),
                                ],
                              ),
                            ),
                            purchaseSection(
                              icon: Icons.inventory_2_outlined,
                              title: 'Purchase Status',
                              subtitle: 'Select the current purchase status',
                              child: _purchaseStatusDropdown(),
                            ),
                            purchaseSection(
                              icon: Icons.chair_outlined,
                              title: 'Purchase Products',
                              subtitle:
                                  'Add the products purchased from supplier',
                              child: Column(
                                children: [
                                  ...items.asMap().entries.map(
                                    (entry) => _productCard(
                                      entry.key,
                                      entry.value,
                                      compact,
                                    ),
                                  ),
                                  SizedBox(
                                    width: double.infinity,
                                    child: OutlinedButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          items.add(
                                            PurchaseItem(
                                              product: '',
                                              quantity: 1,
                                              totalAmount: 0,
                                              productId: widget
                                                  .generateProductId(),
                                            ),
                                          );
                                        });
                                      },
                                      icon: const Icon(Icons.add),
                                      label: const Text('Add Another Product'),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.primaryBlue,
                                        side: const BorderSide(
                                          color: AppColors.primaryBlue,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 13,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            purchaseSection(
                              icon: Icons.account_balance_wallet_outlined,
                              title: 'Purchase Amount Summary',
                              subtitle: 'Review the purchase total and balance',
                              child: Column(
                                children: [
                                  _formSummaryRow(
                                    'Total Products',
                                    '${items.length}',
                                  ),
                                  _formSummaryRow(
                                    'Subtotal',
                                    purchaseMoney(subtotal),
                                  ),
                                  _formSummaryRow(
                                    'Total Discount',
                                    purchaseMoney(totalDiscount),
                                  ),
                                  _formSummaryRow(
                                    'Taxable Amount',
                                    purchaseMoney(taxableAmount),
                                  ),
                                  _formSummaryRow(
                                    'GST Amount',
                                    purchaseMoney(gstAmount),
                                  ),
                                  const Divider(height: 22),
                                  _formSummaryRow(
                                    'Grand Total',
                                    purchaseMoney(total),
                                    bold: true,
                                  ),
                                  _formSummaryRow(
                                    'Payment Status',
                                    widget.existing?.paymentStatus ?? 'Pending',
                                  ),
                                  if (widget.existing != null) ...[
                                    const Divider(height: 22),
                                    // Includes old overall paid + product-wise payments
                                    _formSummaryRow(
                                      'Already Paid',
                                      purchaseMoney(
                                        widget.existing!.totalPaidAmount,
                                      ),
                                    ),
                                    _formSummaryRow(
                                      'Pending Amount',
                                      purchaseMoney(
                                        (total -
                                                widget
                                                    .existing!
                                                    .totalPaidAmount)
                                            .clamp(0, double.infinity)
                                            .toDouble(),
                                      ),
                                      bold: true,
                                      color: AppColors.warning,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            purchaseSection(
                              icon: Icons.notes_outlined,
                              title: 'Additional Notes',
                              subtitle: 'Add any additional purchase remarks',
                              child: TextFormField(
                                controller: notesController,
                                maxLines: 3,
                                decoration: purchaseDecoration(
                                  'Enter notes (optional)',
                                  Icons.edit_note_outlined,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                _footer(editing, mobile),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _responsiveFields(bool compact, Widget first, Widget second) {
    if (compact) {
      return Column(children: [first, const SizedBox(height: 13), second]);
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 14),
        Expanded(child: second),
      ],
    );
  }

  Widget _textField(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType keyboard = TextInputType.text,
    int maxLines = 1,
    bool required = false,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: keyboard,
      maxLines: maxLines,
      decoration: purchaseDecoration(label, icon),
      validator: required
          ? (v) =>
                v == null || v.trim().isEmpty ? 'This field is required' : null
          : null,
    );
  }

  Widget _businessAccountDropdown() {
    return DropdownButtonFormField<String>(
      initialValue: businessAccount.isEmpty ? null : businessAccount,
      isExpanded: true,
      decoration: purchaseDecoration(
        'Business Account *',
        Icons.business_outlined,
      ),
      items: widget.businessAccounts
          .map(
            (account) => DropdownMenuItem<String>(
              value: account,
              child: Text(account, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      validator: (value) =>
          value == null || value.isEmpty ? 'Select a Business Account' : null,
      onChanged: (value) {
        if (value != null) {
          setState(() => businessAccount = value);
        }
      },
    );
  }

  Widget _purchaseStatusDropdown() {
    const options = ['DRAFT', 'RECEIVED', 'CANCELLED'];

    return DropdownButtonFormField<String>(
      initialValue: purchaseStatus,
      isExpanded: true,
      decoration: purchaseDecoration(
        'Purchase Status *',
        Icons.inventory_2_outlined,
      ),
      items: options
          .map((status) => DropdownMenuItem(value: status, child: Text(status)))
          .toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() => purchaseStatus = value);
        }
      },
    );
  }

  Widget _dateField() {
    return InkWell(
      onTap: pickPurchaseDate,
      child: InputDecorator(
        decoration: purchaseDecoration(
          'Purchase Date',
          Icons.calendar_month_outlined,
        ),
        child: Row(
          children: [
            Expanded(child: Text(purchaseDateText(purchaseDate))),
            const Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: AppColors.primaryBlue,
            ),
          ],
        ),
      ),
    );
  }

  Widget _purchaseIdField() {
    return TextFormField(
      initialValue: widget.purchaseId,
      readOnly: true,
      decoration: purchaseDecoration('Purchase ID', Icons.receipt_outlined),
    );
  }

  Widget _productCard(int index, PurchaseItem item, bool compact) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 13),
      padding: const EdgeInsets.all(13),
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
              Expanded(
                child: Text(
                  'Product ${index + 1}',
                  style: const TextStyle(
                    color: AppColors.primaryBlue,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove Product',
                onPressed: items.length > 1
                    ? () => setState(() => items.removeAt(index))
                    : null,
                icon: const Icon(Icons.delete_outline, color: AppColors.error),
              ),
            ],
          ),
          const SizedBox(height: 8),

          TextFormField(
            key: ValueKey('product-id-$index'),
            initialValue: item.productId,
            decoration: purchaseDecoration(
              'Product ID',
              Icons.qr_code_outlined,
            ),
            onChanged: (v) => item.productId = v,
          ),
          const SizedBox(height: 12),

          TextFormField(
            key: ValueKey('purchase-item-id-$index'),
            initialValue: item.purchaseItemId.isEmpty
                ? 'Assigned on Save'
                : item.purchaseItemId,
            readOnly: true,
            decoration: purchaseDecoration(
              'Purchase Item ID',
              Icons.confirmation_number_outlined,
            ),
          ),
          const SizedBox(height: 12),

          TextFormField(
            key: ValueKey('product-$index'),
            initialValue: item.product,
            decoration: purchaseDecoration(
              'Product Name *',
              Icons.chair_outlined,
            ),
            onChanged: (v) => item.product = v,
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Enter product name' : null,
          ),
          const SizedBox(height: 14),

          // ---------- DIMENSIONS (feet -> inch) ----------
          const Text(
            'Dimensions',
            style: TextStyle(
              color: AppColors.primaryBlue,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          _responsiveFields(
            compact,
            _dimensionField(
              'Width (ft) *',
              item.widthFeet,
              'width-ft-$index',
              (v) => item.widthFeet = v,
            ),
            _dimensionField(
              'Height (ft) *',
              item.heightFeet,
              'height-ft-$index',
              (v) => item.heightFeet = v,
            ),
          ),
          const SizedBox(height: 12),
          _responsiveFields(
            compact,
            _calculatedField('Width (inch)', item.widthInch, 'width-in-$index'),
            _calculatedField(
              'Height (inch)',
              item.heightInch,
              'height-in-$index',
            ),
          ),
          const SizedBox(height: 12),
          _calculatedTextField(
            'Dimension (W × H)',
            item.dimensionText,
            'dimension-$index',
          ),
          const SizedBox(height: 14),

          _responsiveFields(
            compact,
            _numberField(
              'Quantity *',
              item.quantity,
              'quantity-$index',
              (v) => item.quantity = v,
            ),
            _numberField(
              'Rate *',
              item.rate,
              'rate-$index',
              (v) => item.rate = v,
            ),
          ),
          const SizedBox(height: 12),

          _responsiveFields(
            compact,
            _numberField(
              'Discount Amount',
              item.discountAmount,
              'discount-$index',
              (v) => item.discountAmount = v,
              allowZero: true,
            ),
            _numberField(
              'GST Rate (%)',
              item.gstRate,
              'gst-$index',
              (v) => item.gstRate = v,
              allowZero: true,
            ),
          ),
          const SizedBox(height: 12),

          _responsiveFields(
            compact,
            _calculatedField(
              'Taxable Amount',
              item.taxableAmount,
              'taxable-$index',
            ),
            _calculatedField('GST Amount', item.gstAmount, 'gst-amount-$index'),
          ),
          const SizedBox(height: 12),

          _calculatedField('Line Total', item.lineTotal, 'line-total-$index'),
        ],
      ),
    );
  }

  Widget _numberField(
    String label,
    double value,
    String fieldKey,
    ValueChanged<double> onChanged, {
    bool allowZero = false,
  }) {
    return TextFormField(
      key: ValueKey(fieldKey),
      initialValue: value.toString(),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: purchaseDecoration(label, Icons.numbers_outlined),
      onChanged: (v) {
        onChanged(double.tryParse(v) ?? 0);
        setState(() {});
      },
      validator: (v) {
        final number = double.tryParse(v ?? '');
        if (number == null || (allowZero ? number < 0 : number <= 0)) {
          return allowZero
              ? 'Enter zero or a positive value'
              : 'Enter a valid amount';
        }
        return null;
      },
    );
  }

  // Width / Height input in feet. Starts empty, 0 is not allowed.
  Widget _dimensionField(
    String label,
    double value,
    String fieldKey,
    ValueChanged<double> onChanged,
  ) {
    return TextFormField(
      key: ValueKey(fieldKey),
      initialValue: value > 0 ? purchaseNumber(value) : '',
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: purchaseDecoration(
        label,
        Icons.straighten_outlined,
      ).copyWith(hintText: 'e.g. 6 or 6.5'),
      onChanged: (v) {
        onChanged(double.tryParse(v.trim()) ?? 0);
        setState(() {}); // inch values update live
      },
      validator: (v) {
        final number = double.tryParse((v ?? '').trim());
        if (number == null) return 'Enter size in feet';
        if (number <= 0) return 'Must be greater than 0';
        if (number > 100) return 'Value looks too large';
        return null;
      },
    );
  }

  Widget _calculatedField(String label, double value, String fieldKey) {
    return TextFormField(
      key: ValueKey('$fieldKey-${value.toStringAsFixed(2)}'),
      initialValue: value.toStringAsFixed(2),
      readOnly: true,
      decoration: purchaseDecoration(label, Icons.calculate_outlined),
    );
  }

  // Read-only text value (dimension text)
  Widget _calculatedTextField(String label, String value, String fieldKey) {
    return TextFormField(
      key: ValueKey('$fieldKey-$value'),
      initialValue: value,
      readOnly: true,
      decoration: purchaseDecoration(label, Icons.aspect_ratio_outlined),
    );
  }

  Widget _formSummaryRow(
    String label,
    String value, {
    bool bold = false,
    Color? color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color:
                    color ??
                    (bold ? AppColors.primaryBlue : AppColors.textPrimary),
                fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                fontSize: bold ? 16 : 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(bool editing, bool mobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: mobile ? 10 : 18, vertical: 11),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Wrap(
        alignment: mobile ? WrapAlignment.center : WrapAlignment.end,
        spacing: 10,
        runSpacing: 8,
        children: [
          purchaseFooterButton(
            text: 'Cancel',
            primary: false,
            onPressed: () => Navigator.pop(context),
          ),
          purchaseFooterButton(
            text: editing ? 'Save Changes' : 'Create Purchase',
            primary: true,
            icon: Icons.save_outlined,
            onPressed: savePurchase,
          ),
        ],
      ),
    );
  }
}

// ============================================================
// PURCHASE RETURN SCREEN
// ============================================================

class PurchaseReturnScreen extends StatefulWidget {
  final Purchase purchase;
  final String returnId;

  const PurchaseReturnScreen({
    super.key,
    required this.purchase,
    required this.returnId,
  });

  @override
  State<PurchaseReturnScreen> createState() => _PurchaseReturnScreenState();
}

class _PurchaseReturnScreenState extends State<PurchaseReturnScreen> {
  final formKey = GlobalKey<FormState>();

  List<PurchaseReturnItem> returnItems = [];

  final notesController = TextEditingController();

  final reasons = [
    'Damaged',
    'Defective',
    'Wrong Product',
    'Excess Quantity',
    'Other',
  ];

  late String selectedReason;
  String? selectedPurchaseItemId;

  DateTime returnDate = DateTime.now();
  @override
  void initState() {
    super.initState();
    selectedReason = reasons.first;
  }

  void addReturnProduct(PurchaseItem purchaseItem) {
    final alreadyAdded = returnItems.any(
      (item) => item.purchaseItemId == purchaseItem.purchaseItemId,
    );

    if (alreadyAdded) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This product is already added')),
      );
      return;
    }

    final available = purchaseItem.quantity - purchaseItem.returnedQuantity;

    if (available <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No returnable quantity available')),
      );
      return;
    }

    setState(() {
      returnItems.add(
        PurchaseReturnItem(
          product: purchaseItem.product,
          productId: purchaseItem.productId,
          purchaseItemId: purchaseItem.purchaseItemId,
          purchasedQuantity: purchaseItem.quantity,
          previouslyReturnedQuantity: purchaseItem.returnedQuantity,
          returnQuantity: 0,
          rate: purchaseItem.rate,
          discountAmount: purchaseItem.discountAmount,
          gstRate: purchaseItem.gstRate,
        ),
      );
    });
  }

  double get totalReturnQuantity =>
      returnItems.fold(0.0, (sum, item) => sum + item.returnQuantity);

  double get totalReturnAmount =>
      returnItems.fold(0.0, (sum, item) => sum + item.totalAmount);

  Future<void> pickReturnDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: returnDate,
      firstDate: widget.purchase.purchaseDate,
      lastDate: DateTime.now(),
    );

    if (picked != null && mounted) {
      setState(() {
        returnDate = picked;
      });
    }
  }

  Future<void> saveReturn() async {
    if (!formKey.currentState!.validate()) return;

    if (widget.purchase.purchaseStatus != 'RECEIVED') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Only RECEIVED purchases can be returned'),
        ),
      );
      return;
    }

    final selectedItems = returnItems
        .where((item) => item.returnQuantity > 0)
        .toList();

    if (selectedItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter at least one return quantity')),
      );
      return;
    }

    if (widget.purchase.databaseId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Purchase database ID is missing')),
      );
      return;
    }

    try {
      final date =
          '${returnDate.year.toString().padLeft(4, '0')}-'
          '${returnDate.month.toString().padLeft(2, '0')}-'
          '${returnDate.day.toString().padLeft(2, '0')}';

      final response = await PurchasesApiService.instance.createPurchaseReturn({
        'purchaseDbId': widget.purchase.databaseId,
        'returnDate': date,
        'reason': selectedReason,
        'notes': notesController.text.trim(),
        'items': selectedItems.map((item) {
          return {
            'purchaseItemId': item.purchaseItemId,
            'returnQuantity': item.returnQuantity,
          };
        }).toList(),
      });

      if (!mounted) return;

      final savedReturn = purchaseReturnFromDatabase(response);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Purchase return saved successfully'),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, savedReturn);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to save purchase return: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _returnSummaryRow(
    String label,
    String value, {
    bool highlight = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(width: 12),
          Text(
            value,
            style: TextStyle(
              color: highlight ? AppColors.primaryBlue : AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.purchase;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        title: const Text('Purchase Return'),
      ),
      body: Form(
        key: formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 950),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  purchaseHero(
                    icon: Icons.assignment_return_outlined,
                    title: 'Purchase Return',
                    subtitle: 'Return products to the supplier',
                  ),
                  const SizedBox(height: 18),

                  purchaseSection(
                    icon: Icons.receipt_long_outlined,
                    title: 'Purchase Information',
                    subtitle: 'Original purchase details',
                    child: Column(
                      children: [
                        _returnSummaryRow('Return ID', widget.returnId),
                        _returnSummaryRow('Purchase ID', p.purchaseId),
                        _returnSummaryRow('Supplier', p.supplier),
                        _returnSummaryRow('Phone', p.supplierPhone),
                        _returnSummaryRow('Invoice Number', p.invoiceNumber),
                        _returnSummaryRow(
                          'Business Account',
                          p.businessAccount,
                        ),
                      ],
                    ),
                  ),

                  purchaseSection(
                    icon: Icons.inventory_2_outlined,
                    title: 'Products to Return',
                    subtitle: 'Enter return quantity',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          value: selectedPurchaseItemId,
                          decoration: purchaseDecoration(
                            'Select Product',
                            Icons.inventory_2_outlined,
                          ),
                          hint: const Text('Choose a product'),
                          items: widget.purchase.items
                              .where((purchaseItem) {
                                final available =
                                    purchaseItem.quantity -
                                    purchaseItem.returnedQuantity;

                                final alreadyAdded = returnItems.any(
                                  (item) =>
                                      item.purchaseItemId ==
                                      purchaseItem.purchaseItemId,
                                );

                                return available > 0 && !alreadyAdded;
                              })
                              .map((purchaseItem) {
                                return DropdownMenuItem<String>(
                                  value: purchaseItem.purchaseItemId,
                                  child: Text(purchaseItem.product),
                                );
                              })
                              .toList(),
                          onChanged: (value) {
                            setState(() {
                              selectedPurchaseItemId = value;
                            });
                          },
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: selectedPurchaseItemId == null
                                ? null
                                : () {
                                    final selectedItem = widget.purchase.items
                                        .firstWhere(
                                          (item) =>
                                              item.purchaseItemId ==
                                              selectedPurchaseItemId,
                                        );

                                    addReturnProduct(selectedItem);

                                    setState(() {
                                      selectedPurchaseItemId = null;
                                    });
                                  },
                            icon: const Icon(Icons.add, size: 18),
                            label: const Text('Add Product'),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.brandGreen,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: AppColors.border,
                              disabledForegroundColor: AppColors.textSecondary,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(9),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        ...returnItems.map((item) {
                          final available =
                              item.purchasedQuantity -
                              item.previouslyReturnedQuantity;

                          return Card(
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.product,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 16,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Remove Product',
                                        icon: const Icon(
                                          Icons.delete_outline,
                                          color: Colors.red,
                                        ),
                                        onPressed: () {
                                          setState(() {
                                            returnItems.removeWhere(
                                              (returnItem) =>
                                                  returnItem.purchaseItemId ==
                                                  item.purchaseItemId,
                                            );
                                          });
                                        },
                                      ),
                                    ],
                                  ),
                                  _returnSummaryRow(
                                    'Product ID',
                                    item.productId,
                                  ),
                                  _returnSummaryRow(
                                    'Purchase Item ID',
                                    item.purchaseItemId,
                                  ),
                                  _returnSummaryRow(
                                    'Purchased Quantity',
                                    item.purchasedQuantity.toString(),
                                  ),
                                  _returnSummaryRow(
                                    'Already Returned',
                                    item.previouslyReturnedQuantity.toString(),
                                  ),
                                  _returnSummaryRow(
                                    'Available to Return',
                                    available.toString(),
                                  ),
                                  const SizedBox(height: 10),
                                  TextFormField(
                                    keyboardType:
                                        const TextInputType.numberWithOptions(
                                          decimal: true,
                                        ),
                                    decoration: purchaseDecoration(
                                      'Return Quantity',
                                      Icons.assignment_return_outlined,
                                    ).copyWith(hintText: 'Maximum: $available'),
                                    onChanged: (value) {
                                      setState(() {
                                        item.returnQuantity =
                                            double.tryParse(value) ?? 0;
                                      });
                                    },
                                    validator: (value) {
                                      final quantity =
                                          double.tryParse(value ?? '') ?? 0;

                                      if (quantity < 0 ||
                                          quantity > available) {
                                        return 'Maximum return quantity: $available';
                                      }
                                      return null;
                                    },
                                  ),
                                  const SizedBox(height: 8),
                                  _returnSummaryRow(
                                    'Return Amount',
                                    purchaseMoney(item.totalAmount),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),

                  purchaseSection(
                    icon: Icons.calendar_month_outlined,
                    title: 'Return Information',
                    subtitle: 'Date and reason',
                    child: Column(
                      children: [
                        Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text('Return Date'),
                            subtitle: Text(purchaseDateText(returnDate)),
                            trailing: const Icon(Icons.calendar_today),
                            onTap: pickReturnDate,
                          ),
                        ),
                        DropdownButtonFormField<String>(
                          initialValue: selectedReason,
                          decoration: purchaseDecoration(
                            'Return Reason',
                            Icons.info_outline,
                          ),
                          items: reasons.map((reason) {
                            return DropdownMenuItem(
                              value: reason,
                              child: Text(reason),
                            );
                          }).toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setState(() {
                                selectedReason = value;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: notesController,
                          maxLines: 3,
                          decoration: purchaseDecoration(
                            'Additional Notes (Optional)',
                            Icons.notes_outlined,
                          ),
                        ),
                      ],
                    ),
                  ),

                  purchaseSection(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Return Summary',
                    subtitle: 'Total return details',
                    child: Column(
                      children: [
                        _returnSummaryRow(
                          'Total Return Quantity',
                          totalReturnQuantity.toStringAsFixed(2),
                        ),
                        const Divider(),
                        _returnSummaryRow(
                          'Total Return Amount',
                          purchaseMoney(totalReturnAmount),
                          highlight: true,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      purchaseFooterButton(
                        text: 'Cancel',
                        primary: false,
                        onPressed: () => Navigator.pop(context),
                      ),
                      purchaseFooterButton(
                        text: 'Save Return',
                        primary: true,
                        onPressed: saveReturn,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// PURCHASE RETURN HISTORY
// ============================================================

class PurchaseReturnHistoryScreen extends StatefulWidget {
  final List<PurchaseReturn> returns;
  final Future<void> Function(PurchaseReturn, String) onStatusChanged;

  const PurchaseReturnHistoryScreen({
    super.key,
    required this.returns,
    required this.onStatusChanged,
  });

  @override
  State<PurchaseReturnHistoryScreen> createState() =>
      _PurchaseReturnHistoryScreenState();
}

class _PurchaseReturnHistoryScreenState
    extends State<PurchaseReturnHistoryScreen> {
  List<PurchaseReturn> _returns = [];
  final Set<String> _hiddenReturnIds = {};
  static const String _hiddenReturnsKey = 'hidden_purchase_return_ids';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    loadReturnHistory();
  }

  Future<void> loadReturnHistory() async {
    if (mounted) {
      setState(() => _isLoading = true);
    }

    try {
      // Load locally hidden return IDs
      final prefs = await SharedPreferences.getInstance();

      _hiddenReturnIds
        ..clear()
        ..addAll(prefs.getStringList(_hiddenReturnsKey) ?? <String>[]);

      // Fetch return history from database
      final rows = await PurchasesApiService.instance.getPurchaseReturns();

      final loaded = rows.map(purchaseReturnFromDatabase).where((item) {
        final key = item.databaseId.isNotEmpty
            ? item.databaseId
            : item.returnId;

        return !_hiddenReturnIds.contains(key);
      }).toList();

      if (!mounted) return;

      setState(() {
        _returns = loaded;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to load return history: $e')),
      );
    }
  }

  Future<void> updateReturnStatus(PurchaseReturn item, String newStatus) async {
    try {
      await widget.onStatusChanged(item, newStatus);

      if (mounted) {
        await loadReturnHistory();
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to update return: $e')));
    }
  }

  Future<void> hideReturn(PurchaseReturn item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hide Return History?'),
        content: const Text(
          'This return will be hidden from this screen. '
          'The database record will remain unchanged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hide'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    final key = item.databaseId.isNotEmpty ? item.databaseId : item.returnId;

    try {
      final prefs = await SharedPreferences.getInstance();

      _hiddenReturnIds.add(key);

      await prefs.setStringList(_hiddenReturnsKey, _hiddenReturnIds.toList());

      if (!mounted) return;

      setState(() {
        _returns.removeWhere((r) {
          final returnKey = r.databaseId.isNotEmpty ? r.databaseId : r.returnId;

          return returnKey == key;
        });
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Return hidden from history')),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to hide return: $e')));
    }
  }

  Widget statusBadge(String status) {
    final color = status == 'RETURNED'
        ? AppColors.success
        : status == 'APPROVED'
        ? AppColors.primaryBlue
        : AppColors.warning;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Purchase Return History'),
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _returns.isEmpty
          ? const Center(child: Text('No purchase returns found'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _returns.length,
              itemBuilder: (context, index) {
                final item = _returns[index];
                return Card(
                  color: Colors.white,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.returnId,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                            ),
                            statusBadge(item.status),
                            IconButton(
                              tooltip: 'Hide from history',
                              onPressed: () => hideReturn(item),
                              icon: const Icon(
                                Icons.delete_outline,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text('Purchase ID: ${item.purchaseId}'),
                        Text('Supplier: ${item.supplier}'),
                        Text('Invoice: ${item.invoiceNumber}'),
                        Text('Business Account: ${item.businessAccount}'),
                        Text('Reason: ${item.reason}'),
                        Text('Date: ${purchaseDateText(item.returnDate)}'),
                        const Divider(height: 24),
                        const Text(
                          'Returned Products',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...item.items.map((product) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5),
                            child: Row(
                              children: [
                                Expanded(child: Text(product.product)),
                                Text(
                                  'Qty: ${product.returnQuantity}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                        const Divider(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total Return Amount',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                            Text(
                              purchaseMoney(item.totalAmount),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryBlue,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (item.status == 'PENDING')
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: () {
                                updateReturnStatus(item, 'APPROVED');
                              },
                              icon: const Icon(
                                Icons.check_circle_outline,
                                size: 18,
                              ),
                              label: const Text('Approve'),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.brandGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                            ),
                          ),
                        if (item.status == 'APPROVED')
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: () {
                                updateReturnStatus(item, 'RETURNED');
                              },
                              icon: const Icon(
                                Icons.assignment_return,
                                size: 18,
                              ),
                              label: const Text('Mark as Returned'),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.brandGreen,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 13,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

// ============================================================
// PURCHASE DETAILS SCREEN
// ============================================================

class PurchaseDetailsScreen extends StatelessWidget {
  final Purchase purchase;
  const PurchaseDetailsScreen({super.key, required this.purchase});

  @override
  Widget build(BuildContext context) {
    final p = purchase;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        title: const Text('Purchase Details'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 600;
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1050),
              child: ListView(
                padding: EdgeInsets.all(
                  mobile
                      ? 12
                      : constraints.maxWidth < 900
                      ? 18
                      : 24,
                ),
                children: [
                  purchaseHero(
                    icon: Icons.receipt_long_outlined,
                    title: 'Purchase Details',
                    subtitle: 'View complete supplier purchase information',
                  ),
                  const SizedBox(height: 18),
                  purchaseSection(
                    icon: Icons.store_outlined,
                    title: 'Supplier Information',
                    subtitle: 'Supplier and invoice details',
                    child: Column(
                      children: [
                        _detailRow('Purchase ID', p.purchaseId),
                        _detailRow('Supplier / Shop Name', p.supplier),
                        _detailRow('Supplier ID', p.supplierId),
                        _detailRow('Contact Number', p.supplierPhone),
                        _detailRow('Supplier Address', p.supplierAddress),
                        _detailRow('Invoice Number', p.invoiceNumber),
                        _detailRow('Business Account', p.businessAccount),
                        _detailRow(
                          'Purchase Date',
                          purchaseDateText(p.purchaseDate),
                        ),
                      ],
                    ),
                  ),
                  purchaseSection(
                    icon: Icons.inventory_2_outlined,
                    title: 'Purchase Status',
                    subtitle: 'Current purchase status',
                    child: _detailRow(
                      'Purchase Status',
                      p.purchaseStatus,
                      bold: true,
                    ),
                  ),
                  purchaseSection(
                    icon: Icons.chair_outlined,
                    title: 'Purchased Products',
                    subtitle: 'Complete product-wise purchase details',
                    child: Column(
                      children: p.items.asMap().entries.map((entry) {
                        final index = entry.key;
                        final item = entry.value;

                        return Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _detailRow(
                                'Product ${index + 1}',
                                item.product,
                                bold: true,
                              ),
                              _detailRow(
                                'Product ID',
                                item.productId.isEmpty ? '-' : item.productId,
                              ),
                              _detailRow(
                                'Purchase Item ID',
                                item.purchaseItemId.isEmpty
                                    ? '-'
                                    : item.purchaseItemId,
                              ),
                              _detailRow(
                                'Width',
                                '${purchaseNumber(item.widthFeet)} ft  (${purchaseNumber(item.widthInch)} in)',
                              ),
                              _detailRow(
                                'Height',
                                '${purchaseNumber(item.heightFeet)} ft  (${purchaseNumber(item.heightInch)} in)',
                              ),
                              _detailRow('Dimension', item.dimensionText),
                              _detailRow('Quantity', item.quantity.toString()),
                              _detailRow('Rate', purchaseMoney(item.rate)),
                              _detailRow(
                                'Subtotal',
                                purchaseMoney(item.subtotal),
                              ),
                              _detailRow(
                                'Discount Amount',
                                purchaseMoney(item.discountAmount),
                              ),
                              _detailRow(
                                'Taxable Amount',
                                purchaseMoney(item.taxableAmount),
                              ),
                              _detailRow('GST Rate', '${item.gstRate}%'),
                              _detailRow(
                                'GST Amount',
                                purchaseMoney(item.gstAmount),
                              ),
                              const Divider(height: 18),
                              _detailRow(
                                'Line Total',
                                purchaseMoney(item.lineTotal),
                                bold: true,
                              ),
                              _detailRow(
                                'Amount Paid',
                                purchaseMoney(item.paidAmount),
                                bold: true,
                              ),
                              _detailRow(
                                'Balance Amount',
                                purchaseMoney(item.pendingAmount),
                                bold: true,
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  purchaseSection(
                    icon: Icons.account_balance_wallet_outlined,
                    title: 'Payment Summary',
                    subtitle: 'Complete purchase amount and payment breakdown',
                    child: Column(
                      children: [
                        _detailRow('Subtotal', purchaseMoney(p.subtotal)),
                        _detailRow(
                          'Total Discount',
                          purchaseMoney(p.totalDiscount),
                        ),
                        _detailRow(
                          'Taxable Amount',
                          purchaseMoney(p.taxableAmount),
                        ),
                        _detailRow('GST Amount', purchaseMoney(p.gstAmount)),
                        const Divider(height: 22),
                        _detailRow(
                          'Grand Total',
                          purchaseMoney(p.total),
                          bold: true,
                        ),
                        _detailRow(
                          'Amount Paid',
                          purchaseMoney(p.totalPaidAmount),
                        ),
                        _detailRow(
                          'Pending Amount',
                          purchaseMoney(p.balance),
                          bold: true,
                        ),
                        _detailRow(
                          'Payment Status',
                          p.paymentStatus,
                          bold: true,
                        ),
                      ],
                    ),
                  ),
                  if (p.notes.isNotEmpty)
                    purchaseSection(
                      icon: Icons.notes_outlined,
                      title: 'Additional Notes',
                      subtitle: 'Purchase remarks',
                      child: Text(p.notes),
                    ),
                  Center(
                    child: purchaseFooterButton(
                      text: 'Back to Purchases',
                      primary: true,
                      icon: Icons.arrow_back,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: bold ? AppColors.primaryBlue : AppColors.textPrimary,
                fontWeight: bold ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// RECORD SUPPLIER PAYMENT
// ============================================================

class PurchasePaymentScreen extends StatefulWidget {
  final Purchase purchase;

  const PurchasePaymentScreen({super.key, required this.purchase});

  @override
  State<PurchasePaymentScreen> createState() => _PurchasePaymentScreenState();
}

class _PurchasePaymentScreenState extends State<PurchasePaymentScreen> {
  final Map<String, TextEditingController> controllers = {};

  final Map<String, double> paymentAmounts = {};
  final Map<String, String> selectedPaymentMethods = {};
  bool isSaving = false;

  final paymentMethods = ['Cash', 'UPI', 'Bank Transfer', 'Cheque'];

  @override
  void initState() {
    super.initState();

    for (final item in widget.purchase.items) {
      controllers[item.purchaseItemId] = TextEditingController();
      selectedPaymentMethods[item.purchaseItemId] = 'Cash';
    }
  }

  @override
  void dispose() {
    for (final controller in controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  double get totalPayment =>
      paymentAmounts.values.fold(0.0, (sum, amount) => sum + amount);

  double get totalPending =>
      widget.purchase.items.fold(0.0, (sum, item) => sum + item.pendingAmount);

  Future<void> savePayment() async {
    if (isSaving) return;

    if (totalPayment <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter payment amount for at least one product'),
        ),
      );
      return;
    }

    for (final item in widget.purchase.items) {
      final amount = paymentAmounts[item.purchaseItemId] ?? 0;

      if (amount < 0 || amount > item.pendingAmount) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid payment amount for ${item.product}')),
        );
        return;
      }
    }

    final databaseId = int.tryParse(widget.purchase.databaseId);

    if (databaseId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid purchase database ID')),
      );
      return;
    }

    final paymentRows = <Map<String, dynamic>>[];

    for (final item in widget.purchase.items) {
      final amount = paymentAmounts[item.purchaseItemId] ?? 0;

      if (amount <= 0) continue;

      final itemDatabaseId = int.tryParse(item.databaseItemId);

      if (itemDatabaseId == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid database ID for ${item.product}')),
        );
        return;
      }

      final selectedMethod =
          selectedPaymentMethods[item.purchaseItemId] ?? 'Cash';

      String dbMethod;

      switch (selectedMethod) {
        case 'UPI':
          dbMethod = 'upi';
          break;
        case 'Bank Transfer':
          dbMethod = 'bank_transfer';
          break;
        case 'Cheque':
          dbMethod = 'cheque';
          break;
        case 'Card':
          dbMethod = 'card';
          break;
        default:
          dbMethod = 'cash';
      }

      paymentRows.add({
        'purchaseItemId': itemDatabaseId,
        'amount': amount,
        'method': dbMethod,
        'paymentDate': DateTime.now().toIso8601String().split('T').first,
        'referenceNo': '',
        'notes': '',
      });
    }

    setState(() => isSaving = true);

    try {
      await PurchasesApiService.instance.recordPurchasePayments(
        widget.purchase.databaseId,
        paymentRows,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payment saved successfully')),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Unable to save payment: $e')));
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Widget productPaymentCard(PurchaseItem item) {
    final controller = controllers[item.purchaseItemId]!;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.product,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            'Purchase Item ID: ${item.purchaseItemId}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const Divider(height: 22),
          _summaryRow('Product Total', purchaseMoney(item.lineTotal)),
          _summaryRow('Already Paid', purchaseMoney(item.paidAmount)),
          _summaryRow(
            'Pending Amount',
            purchaseMoney(item.pendingAmount),
            highlight: true,
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: selectedPaymentMethods[item.purchaseItemId],
            decoration: purchaseDecoration('Payment Method', Icons.payment),
            items: paymentMethods.map((method) {
              return DropdownMenuItem(value: method, child: Text(method));
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() {
                  selectedPaymentMethods[item.purchaseItemId] = value;
                });
              }
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration:
                purchaseDecoration(
                  'Payment Amount',
                  Icons.currency_rupee,
                ).copyWith(
                  hintText: 'Enter amount for this product',
                  helperText: 'Maximum: ${purchaseMoney(item.pendingAmount)}',
                ),
            onChanged: (value) {
              final amount = double.tryParse(value.trim()) ?? 0;

              setState(() {
                paymentAmounts[item.purchaseItemId] = amount;
              });
            },
          ),
          const SizedBox(height: 10),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, child) {
              final amount = double.tryParse(value.text.trim()) ?? 0;
              final remaining = (item.pendingAmount - amount)
                  .clamp(0, double.infinity)
                  .toDouble();

              return _summaryRow(
                'Balance After Payment',
                purchaseMoney(remaining),
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.purchase;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        title: const Text('Record Supplier Payment'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final mobile = constraints.maxWidth < 600;

          return SingleChildScrollView(
            padding: EdgeInsets.all(mobile ? 12 : 24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    purchaseHero(
                      icon: Icons.payments_outlined,
                      title: 'Record Product-wise Payment',
                      subtitle:
                          'Enter payment amounts separately for each product',
                    ),
                    const SizedBox(height: 18),

                    purchaseSection(
                      icon: Icons.receipt_long_outlined,
                      title: 'Purchase Information',
                      subtitle: 'Purchase and supplier details',
                      child: Column(
                        children: [
                          _summaryRow('Purchase ID', p.purchaseId),
                          _summaryRow('Supplier Name', p.supplier),
                          _summaryRow('Invoice Number', p.invoiceNumber),
                          _summaryRow('Business Account', p.businessAccount),
                        ],
                      ),
                    ),

                    purchaseSection(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Payment Summary',
                      subtitle: 'Overall purchase payment details',
                      child: Column(
                        children: [
                          _summaryRow('Purchase Total', purchaseMoney(p.total)),
                          _summaryRow(
                            'Old Overall Paid',
                            purchaseMoney(p.paidAmount),
                          ),
                          _summaryRow(
                            'New Product-wise Paid',
                            purchaseMoney(p.itemWisePaidAmount),
                          ),
                          _summaryRow(
                            'Total Pending',
                            purchaseMoney(p.balance),
                            highlight: true,
                          ),
                        ],
                      ),
                    ),

                    purchaseSection(
                      icon: Icons.inventory_2_outlined,
                      title: 'Product-wise Payments',
                      subtitle:
                          'Enter the amount you are paying for each product',
                      child: Column(
                        children: p.items.map(productPaymentCard).toList(),
                      ),
                    ),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      margin: const EdgeInsets.only(bottom: 18),
                      decoration: BoxDecoration(
                        color: AppColors.lightBlueBackground,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Total Payment Now',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            purchaseMoney(totalPayment),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ],
                      ),
                    ),

                    Wrap(
                      alignment: mobile
                          ? WrapAlignment.center
                          : WrapAlignment.end,
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        purchaseFooterButton(
                          text: 'Cancel',
                          primary: false,
                          onPressed: () => Navigator.pop(context),
                        ),
                        purchaseFooterButton(
                          text: 'Save Payment',
                          primary: true,
                          icon: Icons.save_outlined,
                          onPressed: savePayment,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

Widget _summaryRow(String label, String value, {bool highlight = false}) {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: highlight ? AppColors.warning : AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: highlight ? 16 : 14,
            ),
          ),
        ),
      ],
    ),
  );
}
