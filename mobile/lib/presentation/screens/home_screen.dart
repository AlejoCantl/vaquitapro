import 'package:material_ui/material_ui.dart';

import '../../domain/entities/models.dart';
import '../../domain/errors/domain_exception.dart';
import '../controllers/vaquita_controller.dart';
import 'group_detail_screen.dart';
import 'sync_settings_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.controller});

  final VaquitaController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fmt = controller.deps.currencyFormatter;

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final groups = controller.groups;
        return Scaffold(
          appBar: AppBar(
            title: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/icon/vaquitapro_logo.png',
                    width: 34,
                    height: 34,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 10),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('VaquitaPro', style: TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      'Gastos compartidos · SQLite + Neon',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w400),
                    ),
                  ],
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: 'Sincronización Neon PostgreSQL',
                icon: Icon(
                  controller.neonApiUrl.isNotEmpty
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_sync_outlined,
                ),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SyncSettingsScreen(controller: controller),
                    ),
                  );
                },
              ),
            ],
          ),
          body: controller.loading
              ? const Center(child: CircularProgressIndicator())
              : groups.isEmpty
                  ? _EmptyState(
                      onCreateGroup: () => _showCreateGroupSheet(context),
                      onLoadSample: () async {
                        final g = await controller.createSampleTrip();
                        if (!context.mounted) return;
                        await _navigateToGroup(context, g.id);
                      },
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      itemCount: groups.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final g = groups[index];
                        final total = g.expenses.fold<int>(
                          0,
                          (acc, e) => acc + e.amountMinor,
                        );
                        return Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: BorderSide(
                              color: theme.colorScheme.outlineVariant,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () => _navigateToGroup(context, g.id),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      CircleAvatar(
                                        backgroundColor:
                                            theme.colorScheme.primaryContainer,
                                        foregroundColor:
                                            theme.colorScheme.onPrimaryContainer,
                                        child: Text(
                                          g.name.isNotEmpty
                                              ? g.name[0].toUpperCase()
                                              : 'V',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              g.name,
                                              style: theme.textTheme.titleMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '${g.members.length} integrantes · ${g.expenses.length} gastos',
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: 'Eliminar vaquita',
                                        icon: const Icon(Icons.delete_outline,
                                            size: 20),
                                        onPressed: () =>
                                            _confirmDelete(context, g),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  Container(
                                    width: double.infinity,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme
                                          .colorScheme.surfaceContainerHighest
                                          .withValues(alpha: 0.45),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Total acumulado',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                        Text(
                                          fmt.format(total, g.currency),
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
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
                      },
                    ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _showCreateGroupSheet(context),
            icon: const Icon(Icons.add),
            label: const Text('Nueva vaquita'),
          ),
        );
      },
    );
  }

  Future<void> _navigateToGroup(BuildContext context, String groupId) async {
    await controller.openGroup(groupId);
    if (!context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GroupDetailScreen(
          controller: controller,
          groupId: groupId,
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, Group group) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Eliminar vaquita?'),
        content: Text('Se borrarán "${group.name}" y todos sus gastos locales.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await controller.deleteGroup(group.id);
    }
  }

  Future<void> _showCreateGroupSheet(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final membersCtrl = TextEditingController();
    CurrencyCode selectedCurrency = CurrencyCode.cop;
    String? errorMsg;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                20,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Crear nueva vaquita',
                    style: Theme.of(ctx)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: nameCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Nombre del viaje o evento',
                      hintText: 'Ej. Paseo a Cartagena, Asado sábado',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<CurrencyCode>(
                    initialValue: selectedCurrency,
                    decoration: const InputDecoration(
                      labelText: 'Moneda',
                      border: OutlineInputBorder(),
                    ),
                    items: CurrencyCode.values
                        .map(
                          (c) => DropdownMenuItem(
                            value: c,
                            child: Text(c.label),
                          ),
                        )
                        .toList(),
                    onChanged: (c) {
                      if (c != null) setState(() => selectedCurrency = c);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: membersCtrl,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Integrantes (separados por coma)',
                      hintText: 'Ana, Carlos, Sofía, Mateo',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMsg!,
                      style: TextStyle(
                        color: Theme.of(ctx).colorScheme.error,
                        fontSize: 13,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () async {
                      try {
                        final names = membersCtrl.text.split(',');
                        final created = await controller.createGroup(
                          name: nameCtrl.text,
                          currency: selectedCurrency,
                          memberNames: names,
                        );
                        if (!ctx.mounted) return;
                        Navigator.of(ctx).pop();
                        if (!context.mounted) return;
                        await _navigateToGroup(context, created.id);
                      } on DomainException catch (e) {
                        setState(() => errorMsg = e.message);
                      }
                    },
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Text('Crear vaquita'),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.onCreateGroup,
    required this.onLoadSample,
  });

  final VoidCallback onCreateGroup;
  final VoidCallback onLoadSample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Image.asset(
                'assets/icon/vaquitapro_logo.png',
                width: 84,
                height: 84,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Cuadra cuentas sin enredos',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Divide gastos por partes iguales, porcentajes o montos exactos. VaquitaPro calcula los pagos mínimos y guarda todo en SQLite con respaldo a Neon PostgreSQL.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: onCreateGroup,
                icon: const Icon(Icons.add),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Crear mi primera vaquita'),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onLoadSample,
                icon: const Icon(Icons.auto_awesome_outlined),
                label: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text('Probar con ejemplo (Guatapé)'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
