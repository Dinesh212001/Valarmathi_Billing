import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/returns/return_record_model.dart';
import 'return_formatters.dart';
import 'return_status_badge.dart';

/// Compact mobile card item representing one [ReturnRecordModel] row.
class ReturnListItemCard extends StatelessWidget {
  final ReturnRecordModel record;
  final VoidCallback onView;

  const ReturnListItemCard({
    super.key,
    required this.record,
    required this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final itemCount = record.items.length;
    final amountText = formatPaiseAsRupees(returnDisplayAmountPaise(record));

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onView,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.returnNumber,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${record.returnId} • ${record.sourceDocumentNumber}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ReturnStatusBadge.approval(record.status),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  ReturnStatusBadge.type(record.returnType),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      record.partyName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${formatReturnDate(record.returnDate)} • '
                      '$itemCount item${itemCount == 1 ? '' : 's'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    amountText,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: onView,
                    icon: const Icon(Icons.visibility_outlined, size: 20),
                    tooltip: 'View Return Details',
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
