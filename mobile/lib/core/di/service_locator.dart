import '../../data/local/sqlite_database.dart';
import '../../data/local/sqlite_repositories.dart';
import '../../data/memory/in_memory_repositories.dart';
import '../../data/remote/neon_api_sync_gateway.dart';
import '../../domain/repositories/contracts.dart';
import '../../domain/services/currency_formatter.dart';
import '../../domain/services/debt_simplifier.dart';
import '../../domain/services/share_summary_formatter.dart';
import '../../domain/strategies/split_strategy.dart';
import '../../domain/usecases/vaquita_usecases.dart';

/// Dependency Inversion Principle (D) Composition Root:
/// Wires concrete infrastructure (SQLite or InMemory + Neon HTTP gateway)
/// into abstract domain contracts without leaking infra types into domain or UI.
class AppDependencies {
  AppDependencies._({
    required this.groupReader,
    required this.groupWriter,
    required this.expenseReader,
    required this.expenseWriter,
    required this.syncGateway,
    required this.strategyRegistry,
    required this.debtSimplifier,
    required this.currencyFormatter,
    required this.shareSummaryFormatter,
    required this.createGroup,
    required this.addMember,
    required this.addExpense,
    required this.deleteExpense,
    required this.computeGroupSummary,
    required this.syncWithNeon,
  });

  factory AppDependencies.sqlite({SyncGateway? syncGateway}) {
    final repo = SqliteVaquitaRepository(SqliteDatabaseHelper());
    return AppDependencies._fromRepositories(
      groupReader: repo,
      groupWriter: repo,
      expenseReader: repo,
      expenseWriter: repo,
      syncGateway: syncGateway ?? NeonApiSyncGateway(),
    );
  }

  factory AppDependencies.inMemory({SyncGateway? syncGateway}) {
    final store = InMemoryVaquitaStore();
    return AppDependencies._fromRepositories(
      groupReader: store,
      groupWriter: store,
      expenseReader: store,
      expenseWriter: store,
      syncGateway: syncGateway ?? NeonApiSyncGateway(),
    );
  }

  factory AppDependencies._fromRepositories({
    required GroupReader groupReader,
    required GroupWriter groupWriter,
    required ExpenseReader expenseReader,
    required ExpenseWriter expenseWriter,
    required SyncGateway syncGateway,
  }) {
    final strategyRegistry = SplitStrategyRegistry.defaults();
    const debtSimplifier = DebtSimplifier();
    const currencyFormatter = CurrencyFormatter();
    const shareSummaryFormatter = ShareSummaryFormatter(currencyFormatter);

    return AppDependencies._(
      groupReader: groupReader,
      groupWriter: groupWriter,
      expenseReader: expenseReader,
      expenseWriter: expenseWriter,
      syncGateway: syncGateway,
      strategyRegistry: strategyRegistry,
      debtSimplifier: debtSimplifier,
      currencyFormatter: currencyFormatter,
      shareSummaryFormatter: shareSummaryFormatter,
      createGroup: CreateGroupUseCase(groupWriter),
      addMember: AddMemberUseCase(groupReader, groupWriter),
      addExpense: AddExpenseUseCase(
        groupReader: groupReader,
        expenseWriter: expenseWriter,
        strategyRegistry: strategyRegistry,
      ),
      deleteExpense: DeleteExpenseUseCase(expenseWriter),
      computeGroupSummary: ComputeGroupSummaryUseCase(
        groupReader: groupReader,
        expenseReader: expenseReader,
        debtSimplifier: debtSimplifier,
      ),
      syncWithNeon: SyncWithNeonUseCase(
        groupReader: groupReader,
        expenseReader: expenseReader,
        groupWriter: groupWriter,
        expenseWriter: expenseWriter,
        syncGateway: syncGateway,
      ),
    );
  }

  final GroupReader groupReader;
  final GroupWriter groupWriter;
  final ExpenseReader expenseReader;
  final ExpenseWriter expenseWriter;
  final SyncGateway syncGateway;
  final SplitStrategyRegistry strategyRegistry;
  final DebtSimplifier debtSimplifier;
  final CurrencyFormatter currencyFormatter;
  final ShareSummaryFormatter shareSummaryFormatter;
  final CreateGroupUseCase createGroup;
  final AddMemberUseCase addMember;
  final AddExpenseUseCase addExpense;
  final DeleteExpenseUseCase deleteExpense;
  final ComputeGroupSummaryUseCase computeGroupSummary;
  final SyncWithNeonUseCase syncWithNeon;
}
