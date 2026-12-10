import 'package:flutter/material.dart' hide Text;

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../utils/format.dart';

class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.total,
    required this.accounts,
    this.hidden = false,
    this.onToggleHidden,
    this.onAccountTap,
    required this.onAddTransaction,
  });

  final int total;
  final List<MapEntry<String, int>> accounts;
  final bool hidden;
  final VoidCallback? onToggleHidden;
  final ValueChanged<String>? onAccountTap;
  final VoidCallback onAddTransaction;

  String _money(int value) => hidden ? 'Rp ••••••' : rupiah(value);

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF173742), Color(0xFF205A58)]
              : const [Color(0xFF112E41), Color(0xFF10635F)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: dark
            ? null
            : const [
                BoxShadow(
                  color: Color(0x24142D4E),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Stack(
        children: [
          for (final diameter in [128.0, 188.0, 248.0])
            Positioned(
              right: 10 - diameter / 2,
              top: 55 - diameter / 2,
              child: IgnorePointer(
                child: Container(
                  width: diameter,
                  height: diameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0x20AAEEE0)),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.account_balance_wallet_outlined,
                      size: 18,
                      color: Color(0xFFAAE9DB),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Total saldo',
                        style: TextStyle(
                          color: Color(0xFFDBF4EE),
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (onToggleHidden != null)
                      IconButton(
                        onPressed: onToggleHidden,
                        tooltip: hidden
                            ? tr('Tampilkan saldo')
                            : tr('Sembunyikan saldo'),
                        icon: Icon(
                          hidden
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                  ],
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _money(total),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 36,
                      letterSpacing: -1.2,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: onAddTransaction,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFBCF3DE),
                    foregroundColor: const Color(0xFF123C37),
                    minimumSize: const Size(0, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  label: const Text('Tambah transaksi'),
                ),
                if (accounts.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  const Divider(color: Color(0x40FFFFFF)),
                  const SizedBox(height: 4),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final account in accounts)
                          _AccountChip(
                            account.key,
                            _money(account.value),
                            onTap: onAccountTap == null
                                ? null
                                : () => onAccountTap!(account.key),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountChip extends StatelessWidget {
  const _AccountChip(this.name, this.balanceText, {this.onTap});

  final String name;
  final String balanceText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              children: [
                Text(
                  '$name  $balanceText',
                  translate: false,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
                if (onTap != null)
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: Color(0xFFAAE9DB),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
