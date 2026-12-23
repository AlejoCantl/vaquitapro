import '../entities/models.dart';
import '../errors/domain_exception.dart';

/// Open/Closed Principle (O):
/// New expense splitting rules can be added by implementing [SplitStrategy]
/// without modifying existing allocation logic or use cases.
abstract interface class SplitStrategy {
  SplitType get type;

  List<SplitAllocation> allocate({
    required int totalAmountMinor,
    required List<String> memberIds,
    Map<String, num> inputs = const {},
  });
}

class EqualSplitStrategy implements SplitStrategy {
  const EqualSplitStrategy();

  @override
  SplitType get type => SplitType.equal;

  @override
  List<SplitAllocation> allocate({
    required int totalAmountMinor,
    required List<String> memberIds,
    Map<String, num> inputs = const {},
  }) {
    if (totalAmountMinor <= 0) {
      throw const InvalidSplitException('El monto del gasto debe ser mayor a cero.');
    }
    if (memberIds.isEmpty) {
      throw const InvalidSplitException('Selecciona al menos un participante.');
    }

    final baseShare = totalAmountMinor ~/ memberIds.length;
    final remainder = totalAmountMinor % memberIds.length;

    return List<SplitAllocation>.generate(memberIds.length, (index) {
      final extra = index < remainder ? 1 : 0;
      return SplitAllocation(
        memberId: memberIds[index],
        amountMinor: baseShare + extra,
      );
    });
  }
}

class PercentageSplitStrategy implements SplitStrategy {
  const PercentageSplitStrategy();

  @override
  SplitType get type => SplitType.percentage;

  @override
  List<SplitAllocation> allocate({
    required int totalAmountMinor,
    required List<String> memberIds,
    Map<String, num> inputs = const {},
  }) {
    if (totalAmountMinor <= 0) {
      throw const InvalidSplitException('El monto del gasto debe ser mayor a cero.');
    }
    if (memberIds.isEmpty) {
      throw const InvalidSplitException('Selecciona al menos un participante.');
    }

    double sumPercent = 0;
    for (final id in memberIds) {
      final pct = (inputs[id] ?? 0).toDouble();
      if (pct < 0) {
        throw const InvalidSplitException('Los porcentajes no pueden ser negativos.');
      }
      sumPercent += pct;
    }

    if ((sumPercent - 100.0).abs() > 0.05) {
      throw InvalidSplitException(
        'Los porcentajes deben sumar 100 % (actual: ${sumPercent.toStringAsFixed(1)} %).',
      );
    }

    // Largest-remainder method ensures exact integer conservation.
    final rawEntries = <({String memberId, int floorVal, double frac})>[];
    int allocated = 0;
    for (final id in memberIds) {
      final pct = (inputs[id] ?? 0).toDouble();
      final exact = totalAmountMinor * (pct / 100.0);
      final floored = exact.floor();
      allocated += floored;
      rawEntries.add((memberId: id, floorVal: floored, frac: exact - floored));
    }

    int remaining = totalAmountMinor - allocated;
    final sortedByRemainder = List<int>.generate(rawEntries.length, (i) => i)
      ..sort((a, b) => rawEntries[b].frac.compareTo(rawEntries[a].frac));

    final extras = List<int>.filled(rawEntries.length, 0);
    for (int i = 0; i < remaining && i < sortedByRemainder.length; i++) {
      extras[sortedByRemainder[i]] += 1;
    }

    return List<SplitAllocation>.generate(rawEntries.length, (i) {
      return SplitAllocation(
        memberId: rawEntries[i].memberId,
        amountMinor: rawEntries[i].floorVal + extras[i],
      );
    }).where((a) => a.amountMinor > 0).toList();
  }
}

class ExactAmountSplitStrategy implements SplitStrategy {
  const ExactAmountSplitStrategy();

  @override
  SplitType get type => SplitType.exact;

  @override
  List<SplitAllocation> allocate({
    required int totalAmountMinor,
    required List<String> memberIds,
    Map<String, num> inputs = const {},
  }) {
    if (totalAmountMinor <= 0) {
      throw const InvalidSplitException('El monto del gasto debe ser mayor a cero.');
    }
    if (memberIds.isEmpty) {
      throw const InvalidSplitException('Selecciona al menos un participante.');
    }

    final allocations = <SplitAllocation>[];
    int sum = 0;
    for (final id in memberIds) {
      final val = (inputs[id] ?? 0).round();
      if (val < 0) {
        throw const InvalidSplitException('Los montos individuales no pueden ser negativos.');
      }
      sum += val;
      if (val > 0) {
        allocations.add(SplitAllocation(memberId: id, amountMinor: val));
      }
    }

    if (sum != totalAmountMinor) {
      throw const InvalidSplitException(
        'La suma de los montos exactos debe coincidir con el total del gasto.',
      );
    }

    return allocations;
  }
}

class SplitStrategyRegistry {
  SplitStrategyRegistry(List<SplitStrategy> strategies)
      : _strategies = {for (final s in strategies) s.type: s};

  factory SplitStrategyRegistry.defaults() => SplitStrategyRegistry(const [
        EqualSplitStrategy(),
        PercentageSplitStrategy(),
        ExactAmountSplitStrategy(),
      ]);

  final Map<SplitType, SplitStrategy> _strategies;

  SplitStrategy resolve(SplitType type) {
    final strategy = _strategies[type];
    if (strategy == null) {
      throw InvalidSplitException('Estrategia de reparto no soportada: ${type.id}');
    }
    return strategy;
  }
}
