enum CurrencyCode {
  cop(code: 'COP', symbol: r'$', decimalDigits: 0, minorFactor: 1, label: 'Peso colombiano (COP)'),
  usd(code: 'USD', symbol: r'$', decimalDigits: 2, minorFactor: 100, label: 'Dólar (USD)'),
  eur(code: 'EUR', symbol: '€', decimalDigits: 2, minorFactor: 100, label: 'Euro (EUR)');

  const CurrencyCode({
    required this.code,
    required this.symbol,
    required this.decimalDigits,
    required this.minorFactor,
    required this.label,
  });

  final String code;
  final String symbol;
  final int decimalDigits;
  final int minorFactor;
  final String label;

  static CurrencyCode fromCode(String raw) {
    return CurrencyCode.values.firstWhere(
      (c) => c.code.toUpperCase() == raw.toUpperCase(),
      orElse: () => CurrencyCode.cop,
    );
  }
}

enum SplitType {
  equal(id: 'equal', label: 'Partes iguales'),
  percentage(id: 'percentage', label: 'Porcentajes'),
  exact(id: 'exact', label: 'Montos exactos');

  const SplitType({required this.id, required this.label});

  final String id;
  final String label;

  static SplitType fromId(String raw) {
    return SplitType.values.firstWhere(
      (t) => t.id == raw,
      orElse: () => SplitType.equal,
    );
  }
}

class Member {
  const Member({
    required this.id,
    required this.groupId,
    required this.name,
  });

  final String id;
  final String groupId;
  final String name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'groupId': groupId,
        'name': name,
      };

  factory Member.fromJson(Map<String, dynamic> json) => Member(
        id: json['id'] as String,
        groupId: json['groupId'] as String,
        name: json['name'] as String,
      );
}

class SplitAllocation {
  const SplitAllocation({
    required this.memberId,
    required this.amountMinor,
  });

  final String memberId;
  final int amountMinor;

  Map<String, dynamic> toJson() => {
        'memberId': memberId,
        'amountMinor': amountMinor,
      };

  factory SplitAllocation.fromJson(Map<String, dynamic> json) => SplitAllocation(
        memberId: json['memberId'] as String,
        amountMinor: (json['amountMinor'] as num).toInt(),
      );
}

class Expense {
  const Expense({
    required this.id,
    required this.groupId,
    required this.description,
    required this.amountMinor,
    required this.paidByMemberId,
    required this.splitType,
    required this.allocations,
    required this.createdAt,
  });

  final String id;
  final String groupId;
  final String description;
  final int amountMinor;
  final String paidByMemberId;
  final SplitType splitType;
  final List<SplitAllocation> allocations;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'groupId': groupId,
        'description': description,
        'amountMinor': amountMinor,
        'paidByMemberId': paidByMemberId,
        'splitType': splitType.id,
        'allocations': allocations.map((a) => a.toJson()).toList(),
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'] as String,
        groupId: json['groupId'] as String,
        description: json['description'] as String,
        amountMinor: (json['amountMinor'] as num).toInt(),
        paidByMemberId: json['paidByMemberId'] as String,
        splitType: SplitType.fromId(json['splitType'] as String? ?? 'equal'),
        allocations: (json['allocations'] as List<dynamic>? ?? const [])
            .map((e) => SplitAllocation.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        createdAt: DateTime.parse(json['createdAt'] as String),
      );
}

class Group {
  const Group({
    required this.id,
    required this.name,
    required this.currency,
    required this.createdAt,
    this.members = const [],
    this.expenses = const [],
  });

  final String id;
  final String name;
  final CurrencyCode currency;
  final DateTime createdAt;
  final List<Member> members;
  final List<Expense> expenses;

  Group copyWith({
    String? name,
    CurrencyCode? currency,
    List<Member>? members,
    List<Expense>? expenses,
  }) {
    return Group(
      id: id,
      name: name ?? this.name,
      currency: currency ?? this.currency,
      createdAt: createdAt,
      members: members ?? this.members,
      expenses: expenses ?? this.expenses,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'currency': currency.code,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'members': members.map((m) => m.toJson()).toList(),
        'expenses': expenses.map((e) => e.toJson()).toList(),
      };

  factory Group.fromJson(Map<String, dynamic> json) => Group(
        id: json['id'] as String,
        name: json['name'] as String,
        currency: CurrencyCode.fromCode(json['currency'] as String? ?? 'COP'),
        createdAt: DateTime.parse(json['createdAt'] as String),
        members: (json['members'] as List<dynamic>? ?? const [])
            .map((m) => Member.fromJson(Map<String, dynamic>.from(m as Map)))
            .toList(),
        expenses: (json['expenses'] as List<dynamic>? ?? const [])
            .map((e) => Expense.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

class MemberBalance {
  const MemberBalance({
    required this.member,
    required this.paidMinor,
    required this.owedMinor,
  });

  final Member member;
  final int paidMinor;
  final int owedMinor;

  int get netMinor => paidMinor - owedMinor;
}

class SettlementTransfer {
  const SettlementTransfer({
    required this.fromMember,
    required this.toMember,
    required this.amountMinor,
  });

  final Member fromMember;
  final Member toMember;
  final int amountMinor;
}

class GroupSummary {
  const GroupSummary({
    required this.group,
    required this.totalSpentMinor,
    required this.balances,
    required this.transfers,
  });

  final Group group;
  final int totalSpentMinor;
  final List<MemberBalance> balances;
  final List<SettlementTransfer> transfers;
}
