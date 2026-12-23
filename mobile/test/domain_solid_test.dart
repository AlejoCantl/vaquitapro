import 'package:flutter_test/flutter_test.dart';
import 'package:vaquitapro/data/memory/in_memory_repositories.dart';
import 'package:vaquitapro/domain/entities/models.dart';
import 'package:vaquitapro/domain/errors/domain_exception.dart';
import 'package:vaquitapro/domain/services/currency_formatter.dart';
import 'package:vaquitapro/domain/services/debt_simplifier.dart';
import 'package:vaquitapro/domain/services/share_summary_formatter.dart';
import 'package:vaquitapro/domain/strategies/split_strategy.dart';
import 'package:vaquitapro/domain/usecases/vaquita_usecases.dart';

void main() {
  group('Open/Closed SplitStrategy implementations', () {
    test('EqualSplitStrategy conserves exact integer total with remainder', () {
      const strategy = EqualSplitStrategy();
      final result = strategy.allocate(
        totalAmountMinor: 10000,
        memberIds: ['a', 'b', 'c'],
      );
      expect(result.length, 3);
      expect(result.fold<int>(0, (s, a) => s + a.amountMinor), 10000);
      expect(result.map((a) => a.amountMinor).toList(), [3334, 3333, 3333]);
    });

    test('PercentageSplitStrategy uses largest-remainder and validates 100%', () {
      const strategy = PercentageSplitStrategy();
      final result = strategy.allocate(
        totalAmountMinor: 100000,
        memberIds: ['a', 'b', 'c'],
        inputs: {'a': 50, 'b': 30, 'c': 20},
      );
      expect(result.fold<int>(0, (s, a) => s + a.amountMinor), 100000);
      expect(result.firstWhere((x) => x.memberId == 'a').amountMinor, 50000);

      expect(
        () => strategy.allocate(
          totalAmountMinor: 100000,
          memberIds: ['a', 'b'],
          inputs: {'a': 40, 'b': 40},
        ),
        throwsA(isA<InvalidSplitException>()),
      );
    });

    test('ExactAmountSplitStrategy validates exact sum', () {
      const strategy = ExactAmountSplitStrategy();
      final result = strategy.allocate(
        totalAmountMinor: 75000,
        memberIds: ['a', 'b'],
        inputs: {'a': 50000, 'b': 25000},
      );
      expect(result.length, 2);
      expect(result.fold<int>(0, (s, a) => s + a.amountMinor), 75000);

      expect(
        () => strategy.allocate(
          totalAmountMinor: 75000,
          memberIds: ['a', 'b'],
          inputs: {'a': 50000, 'b': 10000},
        ),
        throwsA(isA<InvalidSplitException>()),
      );
    });
  });

  group('Single Responsibility DebtSimplifier', () {
    const simplifier = DebtSimplifier();

    test('reduces multi-person cross-debts to minimal transfers with zero residue', () async {
      final store = InMemoryVaquitaStore();
      final createGroup = CreateGroupUseCase(store);
      final addExpense = AddExpenseUseCase(
        groupReader: store,
        expenseWriter: store,
        strategyRegistry: SplitStrategyRegistry.defaults(),
      );
      final computeSummary = ComputeGroupSummaryUseCase(
        groupReader: store,
        expenseReader: store,
        debtSimplifier: simplifier,
      );

      final group = await createGroup(
        name: 'Cartagena',
        currency: CurrencyCode.cop,
        memberNames: ['Ana', 'Carlos', 'Sofía'],
      );
      final ana = group.members[0].id;
      final carlos = group.members[1].id;
      final sofia = group.members[2].id;

      // Ana pays 90.000 split equally (30.000 each)
      await addExpense(
        groupId: group.id,
        description: 'Almuerzo',
        amountMinor: 90000,
        paidByMemberId: ana,
        splitType: SplitType.equal,
        participantIds: [ana, carlos, sofia],
      );

      // Carlos pays 30.000 split equally (10.000 each)
      await addExpense(
        groupId: group.id,
        description: 'Taxis',
        amountMinor: 30000,
        paidByMemberId: carlos,
        splitType: SplitType.equal,
        participantIds: [ana, carlos, sofia],
      );

      final summary = await computeSummary(group.id);
      expect(summary.totalSpentMinor, 120000);
      // Net: Ana +50k, Carlos -10k, Sofia -40k => 2 transfers to Ana
      expect(summary.transfers.length, 2);
      final totalTransferred = summary.transfers.fold<int>(0, (s, t) => s + t.amountMinor);
      expect(totalTransferred, 50000);

      // Verify balances settle strictly to 0
      final netAfter = <String, int>{
        for (final b in summary.balances) b.member.id: b.netMinor,
      };
      for (final t in summary.transfers) {
        netAfter[t.fromMember.id] = netAfter[t.fromMember.id]! + t.amountMinor;
        netAfter[t.toMember.id] = netAfter[t.toMember.id]! - t.amountMinor;
      }
      for (final val in netAfter.values) {
        expect(val, 0);
      }

      // Share summary text contains key details
      final text = ShareSummaryFormatter(const CurrencyFormatter())
          .formatWhatsAppSummary(summary);
      expect(text, contains('Cartagena'));
      expect(text, contains(r'$120.000 COP'));
      expect(text, contains('Sofía → Ana'));
    });
  });

  group('CurrencyFormatter', () {
    const fmt = CurrencyFormatter();

    test('formats COP without decimals and USD with two decimals', () {
      expect(fmt.format(125000, CurrencyCode.cop), r'$125.000 COP');
      expect(fmt.format(1250, CurrencyCode.usd), r'$12.50 USD');
      expect(fmt.format(805, CurrencyCode.eur), '€8.05 EUR');
    });

    test('parses user input safely into integer minor units', () {
      expect(fmt.parseToMinor('45.000', CurrencyCode.cop), 45000);
      expect(fmt.parseToMinor('19.95', CurrencyCode.usd), 1995);
    });
  });
}
