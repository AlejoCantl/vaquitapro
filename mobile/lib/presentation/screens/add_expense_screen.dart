import 'package:material_ui/material_ui.dart';

import '../../domain/entities/models.dart';
import '../../domain/errors/domain_exception.dart';
import '../controllers/vaquita_controller.dart';

class AddExpenseScreen extends StatefulWidget {
  const AddExpenseScreen({
    super.key,
    required this.controller,
    required this.group,
  });

  final VaquitaController controller;
  final Group group;

  @override
  State<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends State<AddExpenseScreen> {
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  late String _paidByMemberId;
  SplitType _splitType = SplitType.equal;
  late Set<String> _selectedIds;
  final Map<String, TextEditingController> _inputCtrls = {};
  String? _errorMsg;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _paidByMemberId = widget.group.members.first.id;
    _selectedIds = widget.group.members.map((m) => m.id).toSet();
    for (final m in widget.group.members) {
      _inputCtrls[m.id] = TextEditingController();
    }
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _amountCtrl.dispose();
    for (final c in _inputCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _prefillPercentages() {
    if (_selectedIds.isEmpty) return;
    final even = (100 / _selectedIds.length).toStringAsFixed(1);
    for (final id in _selectedIds) {
      _inputCtrls[id]!.text = even;
    }
  }

  Future<void> _save() async {
    setState(() {
      _errorMsg = null;
      _saving = true;
    });
    try {
      final fmt = widget.controller.deps.currencyFormatter;
      final amountMinor = fmt.parseToMinor(
        _amountCtrl.text,
        widget.group.currency,
      );
      final participants = widget.group.members
          .where((m) => _selectedIds.contains(m.id))
          .map((m) => m.id)
          .toList();

      final splitInputs = <String, num>{};
      if (_splitType == SplitType.percentage) {
        for (final id in participants) {
          final raw = _inputCtrls[id]!.text.trim().replaceAll(',', '.');
          splitInputs[id] = double.tryParse(raw) ?? 0;
        }
      } else if (_splitType == SplitType.exact) {
        for (final id in participants) {
          splitInputs[id] = fmt.parseToMinor(
            _inputCtrls[id]!.text,
            widget.group.currency,
          );
        }
      }

      await widget.controller.addExpense(
        groupId: widget.group.id,
        description: _descCtrl.text,
        amountMinor: amountMinor,
        paidByMemberId: _paidByMemberId,
        splitType: _splitType,
        participantIds: participants,
        splitInputs: splitInputs,
      );

      if (!mounted) return;
      Navigator.of(context).pop();
    } on DomainException catch (e) {
      setState(() => _errorMsg = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = widget.group.currency;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nuevo gasto'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          TextField(
            controller: _descCtrl,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: '¿En qué se gastó?',
              hintText: 'Ej. Mercado, Cena, Transporte',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Monto (${currency.code})',
              prefixText: '${currency.symbol} ',
              hintText: currency.decimalDigits == 0 ? '85000' : '45.50',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _paidByMemberId,
            decoration: const InputDecoration(
              labelText: '¿Quién pagó?',
              border: OutlineInputBorder(),
            ),
            items: widget.group.members
                .map(
                  (m) => DropdownMenuItem(
                    value: m.id,
                    child: Text(m.name),
                  ),
                )
                .toList(),
            onChanged: (v) {
              if (v != null) setState(() => _paidByMemberId = v);
            },
          ),
          const SizedBox(height: 18),
          Text(
            'Estrategia de reparto (SOLID — Open/Closed)',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 8),
          SegmentedButton<SplitType>(
            segments: const [
              ButtonSegment(
                value: SplitType.equal,
                label: Text('Iguales'),
              ),
              ButtonSegment(
                value: SplitType.percentage,
                label: Text('%'),
              ),
              ButtonSegment(
                value: SplitType.exact,
                label: Text('Exacto'),
              ),
            ],
            selected: {_splitType},
            onSelectionChanged: (selection) {
              setState(() {
                _splitType = selection.first;
                if (_splitType == SplitType.percentage) {
                  _prefillPercentages();
                }
              });
            },
          ),
          const SizedBox(height: 16),
          Text(
            'Participantes',
            style: theme.textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          ...widget.group.members.map((m) {
            final checked = _selectedIds.contains(m.id);
            return Card(
              elevation: 0,
              margin: const EdgeInsets.only(bottom: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    Checkbox(
                      value: checked,
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selectedIds.add(m.id);
                          } else {
                            _selectedIds.remove(m.id);
                          }
                        });
                      },
                    ),
                    Expanded(
                      child: Text(
                        m.name,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                    ),
                    if (checked && _splitType != SplitType.equal)
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _inputCtrls[m.id],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            isDense: true,
                            hintText: _splitType == SplitType.percentage
                                ? '25'
                                : '20000',
                            suffixText:
                                _splitType == SplitType.percentage ? '%' : null,
                            prefixText: _splitType == SplitType.exact
                                ? currency.symbol
                                : null,
                            border: const OutlineInputBorder(),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }),
          if (_errorMsg != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _errorMsg!,
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: _saving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Guardar gasto'),
            ),
          ),
        ],
      ),
    );
  }
}
