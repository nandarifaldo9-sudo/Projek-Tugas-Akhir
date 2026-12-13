import 'package:flutter/material.dart' hide Text;
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../l10n/translated_text.dart';
import '../providers/finance_provider.dart';
import '../utils/format.dart';
import '../widgets/app_card.dart';
import '../widgets/empty_state.dart';
import '../widgets/goal_card.dart';
import 'goal_detail_screen.dart';
import 'goal_form_screen.dart';

class TargetScreen extends StatelessWidget {
  const TargetScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final f = context.watch<FinanceProvider>();
    final totalSaved = f.goals.fold<int>(
      0,
      (total, goal) => total + f.savedFor(goal.id!),
    );
    final monthlyGoal = f.goals.fold<int>(
      0,
      (total, goal) => total + f.monthlyGoalContribution(goal),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Target'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: tr('Target baru'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const GoalFormScreen()),
            ),
          ),
        ],
      ),
      body: f.goals.isEmpty
          ? EmptyState(
              icon: Icons.flag_outlined,
              title: 'Belum ada target',
              message: 'Buat target, lalu catat setoranmu.',
              actionLabel: 'Target baru',
              onAction: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const GoalFormScreen()),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Total tabungan target',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        rupiah(totalSaved),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (monthlyGoal > 0) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Estimasi setoran: ${rupiah(monthlyGoal)} per bulan '
                          '(sekitar ${rupiah((monthlyGoal * 12 + 51) ~/ 52)} per minggu)',
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                for (final g in f.goals)
                  GoalCard(
                    goal: g,
                    saved: f.savedFor(g.id!),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => GoalDetailScreen(goalId: g.id!),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
