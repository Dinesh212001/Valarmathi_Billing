import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../models/returns/return_enums.dart';

/// Compact pill badge rendering semantic colors for return statuses and types.
class ReturnStatusBadge extends StatelessWidget {
  /// Text displayed inside the pill.
  final String label;

  /// Foreground text/border accent color.
  final Color color;

  /// Soft pill fill color.
  final Color backgroundColor;

  /// Optional leading icon inside the badge.
  final IconData? icon;

  /// Creates a generic [ReturnStatusBadge].
  const ReturnStatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.backgroundColor,
    this.icon,
  });

  /// Creates a badge for [ReturnStatus].
  factory ReturnStatusBadge.approval(ReturnStatus status, {Key? key}) {
    switch (status) {
      case ReturnStatus.pending:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.warning,
          backgroundColor: AppColors.warningBackground,
        );
      case ReturnStatus.approved:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.info,
          backgroundColor: AppColors.infoBackground,
        );
      case ReturnStatus.completed:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.success,
          backgroundColor: AppColors.successBackground,
        );
      case ReturnStatus.rejected:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.error,
          backgroundColor: AppColors.errorBackground,
        );
      case ReturnStatus.cancelled:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.textSecondary,
          backgroundColor: AppColors.divider,
        );
    }
  }

  /// Creates a badge distinguishing [ReturnType.sales] vs [ReturnType.purchase].
  factory ReturnStatusBadge.type(ReturnType type, {Key? key}) {
    switch (type) {
      case ReturnType.sales:
        return ReturnStatusBadge(
          key: key,
          label: type.shortLabel,
          color: AppColors.primaryBlue,
          backgroundColor: AppColors.lightBlueBackground,
        );
      case ReturnType.purchase:
        return ReturnStatusBadge(
          key: key,
          label: type.shortLabel,
          color: AppColors.darkGreen,
          backgroundColor: AppColors.lightGreenBackground,
        );
    }
  }

  /// Creates a badge for [StockMovementStatus].
  factory ReturnStatusBadge.stock(StockMovementStatus status, {Key? key}) {
    switch (status) {
      case StockMovementStatus.pending:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.warning,
          backgroundColor: AppColors.warningBackground,
        );
      case StockMovementStatus.readyForDispatch:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.info,
          backgroundColor: AppColors.infoBackground,
        );
      case StockMovementStatus.completed:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.success,
          backgroundColor: AppColors.successBackground,
        );
      case StockMovementStatus.cancelled:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.textSecondary,
          backgroundColor: AppColors.divider,
        );
    }
  }

  /// Creates a badge for [SettlementStatus].
  factory ReturnStatusBadge.settlement(SettlementStatus status, {Key? key}) {
    switch (status) {
      case SettlementStatus.pending:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.warning,
          backgroundColor: AppColors.warningBackground,
        );
      case SettlementStatus.partial:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.info,
          backgroundColor: AppColors.infoBackground,
        );
      case SettlementStatus.completed:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.success,
          backgroundColor: AppColors.successBackground,
        );
      case SettlementStatus.cancelled:
        return ReturnStatusBadge(
          key: key,
          label: status.label,
          color: AppColors.textSecondary,
          backgroundColor: AppColors.divider,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
