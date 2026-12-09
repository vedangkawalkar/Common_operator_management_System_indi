import 'package:flutter/material.dart';

import '../models/customer.dart';
import '../models/payment.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    this.icon,
    this.compact = false,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final IconData? icon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 12 : 14, color: foregroundColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: foregroundColor,
              fontSize: compact ? 11 : 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Renders one or more badges describing a customer's financial & cycle status
/// (Overdue, Overpaid, Active / Expired).
class CustomerStatusBadges extends StatelessWidget {
  const CustomerStatusBadges({
    super.key,
    required this.customer,
    this.compact = false,
    this.now,
  });

  final Customer customer;
  final bool compact;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final effectiveNow = now ?? DateTime.now();
    final isExpired = customer.isExpiredAt(effectiveNow);
    final badges = <Widget>[];

    if (customer.isOverdue) {
      badges.add(
        StatusPill(
          label: 'Overdue ${formatCurrency(customer.balanceDue)}',
          backgroundColor: const Color(0xFFFEE2E2),
          foregroundColor: AppTheme.lossColor,
          icon: Icons.warning_amber_rounded,
          compact: compact,
        ),
      );
    } else if (customer.isOverpaid) {
      badges.add(
        StatusPill(
          label: 'Overpaid ${formatCurrency(customer.balanceDue.abs())}',
          backgroundColor: const Color(0xFFCCFBF1),
          foregroundColor: AppTheme.creditColor,
          icon: Icons.savings_outlined,
          compact: compact,
        ),
      );
    }

    badges.add(
      StatusPill(
        label: isExpired ? 'Expired' : 'Active',
        backgroundColor:
            isExpired ? const Color(0xFFFEF3C7) : const Color(0xFFDCFCE7),
        foregroundColor:
            isExpired ? AppTheme.warningColor : AppTheme.profitColor,
        icon: isExpired ? Icons.event_busy_outlined : Icons.check_circle_outline,
        compact: compact,
      ),
    );

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: badges,
    );
  }
}

class PaymentMethodBadge extends StatelessWidget {
  const PaymentMethodBadge({super.key, required this.method});

  final PaymentMethod method;

  @override
  Widget build(BuildContext context) {
    final isUpi = method == PaymentMethod.upi;
    return StatusPill(
      label: method.label,
      backgroundColor:
          isUpi ? const Color(0xFFE0E7FF) : const Color(0xFFECFCCB),
      foregroundColor:
          isUpi ? const Color(0xFF3730A3) : const Color(0xFF3F6212),
      icon: isUpi ? Icons.qr_code_2_rounded : Icons.payments_outlined,
      compact: true,
    );
  }
}
