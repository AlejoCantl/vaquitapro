import '../entities/models.dart';

/// Single Responsibility Principle (S):
/// Dedicated strictly to computing net member balances and simplifying debts
/// into the minimum number of settlement transfers.
class DebtSimplifier {
  const DebtSimplifier();

  List<MemberBalance> computeBalances({
    required List<Member> members,
    required List<Expense> expenses,
  }) {
    final paidMap = <String, int>{for (final m in members) m.id: 0};
    final owedMap = <String, int>{for (final m in members) m.id: 0};

    for (final expense in expenses) {
      if (paidMap.containsKey(expense.paidByMemberId)) {
        paidMap[expense.paidByMemberId] =
            paidMap[expense.paidByMemberId]! + expense.amountMinor;
      }
      for (final alloc in expense.allocations) {
        if (owedMap.containsKey(alloc.memberId)) {
          owedMap[alloc.memberId] = owedMap[alloc.memberId]! + alloc.amountMinor;
        }
      }
    }

    return members
        .map(
          (m) => MemberBalance(
            member: m,
            paidMinor: paidMap[m.id] ?? 0,
            owedMinor: owedMap[m.id] ?? 0,
          ),
        )
        .toList();
  }

  List<SettlementTransfer> simplifyDebts(List<MemberBalance> balances) {
    final debtors = <({Member member, int amount})>[];
    final creditors = <({Member member, int amount})>[];

    for (final b in balances) {
      if (b.netMinor < 0) {
        debtors.add((member: b.member, amount: -b.netMinor));
      } else if (b.netMinor > 0) {
        creditors.add((member: b.member, amount: b.netMinor));
      }
    }

    // Greedy min-cash-flow matching: match largest debtor with largest creditor.
    debtors.sort((a, b) => b.amount.compareTo(a.amount));
    creditors.sort((a, b) => b.amount.compareTo(a.amount));

    final transfers = <SettlementTransfer>[];
    int d = 0;
    int c = 0;
    final debtorRem = debtors.map((e) => e.amount).toList();
    final creditorRem = creditors.map((e) => e.amount).toList();

    while (d < debtors.length && c < creditors.length) {
      final settle = debtorRem[d] < creditorRem[c] ? debtorRem[d] : creditorRem[c];
      if (settle > 0) {
        transfers.add(
          SettlementTransfer(
            fromMember: debtors[d].member,
            toMember: creditors[c].member,
            amountMinor: settle,
          ),
        );
        debtorRem[d] -= settle;
        creditorRem[c] -= settle;
      }
      if (debtorRem[d] == 0) d++;
      if (creditorRem[c] == 0) c++;
    }

    return transfers;
  }
}
