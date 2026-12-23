import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../domain/entities/models.dart';
import '../../domain/errors/domain_exception.dart';
import '../controllers/vaquita_controller.dart';
import 'add_expense_screen.dart';

class GroupDetailScreen extends StatelessWidget {
  const GroupDetailScreen({
    super.key,
    required this.controller,
    required this.groupId,
  });

  final VaquitaController controller;
  final String groupId;

  @override
  Widget build(BuildContext context) {
    final fmt = controller.deps.currencyFormatter;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final summary = controller.activeSummary;
        if (summary == null || summary.group.id != groupId) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final group = summary.group;
        final memberById = {for (final m in group.members) m.id: m};
        final theme = Theme.of(context);

        return DefaultTabController(
          length: 3,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                group.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              actions: [
                IconButton(
                  tooltip: 'Copiar resumen para WhatsApp',
                  icon: const Icon(Icons.share_outlined),
                  onPressed: () async {
                    final text = controller.deps.shareSummaryFormatter
                        .formatWhatsAppSummary(summary);
                    await Clipboard.setData(ClipboardData(text: text));
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Resumen copiado listo para pegar en WhatsApp'),
                      ),
                    );
                  },
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(106),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Total gastado',
                                  style: theme.textTheme.labelSmall,
                                ),
                                Text(
                                  fmt.format(
                                    summary.totalSpentMinor,
                                    group.currency,
                                  ),
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            Chip(
                              label: Text(
                                summary.transfers.isEmpty
                                    ? 'A paz y salvo'
                                    : '${summary.transfers.length} pagos mínimos',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const TabBar(
                      tabs: [
                        Tab(text: 'Gastos'),
                        Tab(text: 'Saldos'),
                        Tab(text: 'Integrantes'),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            body: TabBarView(
              children: [
                // TAB 1: EXPENSES
                _ExpensesTab(
                  group: group,
                  memberById: memberById,
                  controller: controller,
                ),
                // TAB 2: BALANCES & OPTIMAL TRANSFERS
                _BalancesTab(
                  summary: summary,
                  controller: controller,
                ),
                // TAB 3: MEMBERS
                _MembersTab(
                  group: group,
                  controller: controller,
                ),
              ],
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => AddExpenseScreen(
                      controller: controller,
                      group: group,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.receipt_long_outlined),
              label: const Text('Nuevo gasto'),
            ),
          ),
        );
      },
    );
  }
}

class _ExpensesTab extends StatelessWidget {
  const _ExpensesTab({
    required this.group,
    required this.memberById,
    required this.controller,
  });

  final Group group;
  final Map<String, Member> memberById;
  final VaquitaController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = controller.deps.currencyFormatter;

    if (group.expenses.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Aún no hay gastos registrados.\nToca «Nuevo gasto» para empezar.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      itemCount: group.expenses.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final exp = group.expenses[index];
        final payerName = memberById[exp.paidByMemberId]?.name ?? 'Desconocido';

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(14, 6, 8, 6),
            title: Text(
              exp.description,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Pagó $payerName · ${exp.splitType.label} (${exp.allocations.length})',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  fmt.format(exp.amountMinor, group.currency, includeCode: false),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                IconButton(
                  tooltip: 'Eliminar gasto',
                  icon: const Icon(Icons.delete_outline, size: 19),
                  onPressed: () => controller.deleteExpense(group.id, exp.id),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BalancesTab extends StatelessWidget {
  const _BalancesTab({
    required this.summary,
    required this.controller,
  });

  final GroupSummary summary;
  final VaquitaController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = controller.deps.currencyFormatter;
    final c = summary.group.currency;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        Text(
          'Plan óptimo de pagos',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        if (summary.transfers.isEmpty)
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            child: const Padding(
              padding: EdgeInsets.all(16),
              child: Row(
                children: [
                  Icon(Icons.check_circle_outline),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text('Todas las cuentas están cuadradas. No hay transferencias pendientes.'),
                  ),
                ],
              ),
            ),
          )
        else ...[
          ...summary.transfers.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                elevation: 0,
                color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  leading: const Icon(Icons.swap_horiz_rounded),
                  title: Text(
                    '${t.fromMember.name} → ${t.toMember.name}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  trailing: Text(
                    fmt.format(t.amountMinor, c),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: () async {
              final text = controller.deps.shareSummaryFormatter
                  .formatWhatsAppSummary(summary);
              await Clipboard.setData(ClipboardData(text: text));
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Resumen copiado para WhatsApp')),
              );
            },
            icon: const Icon(Icons.copy_all_outlined),
            label: const Text('Copiar liquidación para WhatsApp'),
          ),
        ],
        const SizedBox(height: 20),
        Text(
          'Balance por integrante',
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        ...summary.balances.map((b) {
          final isPositive = b.netMinor > 0;
          final isNegative = b.netMinor < 0;
          final statusColor = isPositive
              ? Colors.green.shade700
              : isNegative
                  ? theme.colorScheme.error
                  : theme.colorScheme.onSurfaceVariant;
          final statusText = isPositive
              ? 'Le deben ${fmt.format(b.netMinor, c, includeCode: false)}'
              : isNegative
                  ? 'Debe ${fmt.format(-b.netMinor, c, includeCode: false)}'
                  : 'Al día';

          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: ListTile(
                title: Text(
                  b.member.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  'Pagó ${fmt.format(b.paidMinor, c, includeCode: false)} · Le toca ${fmt.format(b.owedMinor, c, includeCode: false)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                trailing: Text(
                  statusText,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _MembersTab extends StatefulWidget {
  const _MembersTab({
    required this.group,
    required this.controller,
  });

  final Group group;
  final VaquitaController controller;

  @override
  State<_MembersTab> createState() => _MembersTabState();
}

class _MembersTabState extends State<_MembersTab> {
  final _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    try {
      await widget.controller.addMember(widget.group.id, _nameCtrl.text);
      _nameCtrl.clear();
    } on DomainException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nuevo integrante',
                  hintText: 'Ej. Laura',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submit(),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: _submit,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Text('Agregar'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ...widget.group.members.map(
          (m) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(m.name.isNotEmpty ? m.name[0].toUpperCase() : '?'),
                ),
                title: Text(
                  m.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
