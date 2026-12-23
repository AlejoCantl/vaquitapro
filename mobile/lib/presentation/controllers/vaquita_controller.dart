import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/di/service_locator.dart';
import '../../data/remote/neon_api_sync_gateway.dart';
import '../../domain/entities/models.dart';
import '../../domain/repositories/contracts.dart';

class VaquitaController extends ChangeNotifier {
  VaquitaController(this.deps);

  static const _apiUrlPrefKey = 'vaquitapro_neon_api_url';
  static const _bearerTokenPrefKey = 'vaquitapro_neon_bearer_token';

  final AppDependencies deps;

  List<Group> _groups = const [];
  GroupSummary? _activeSummary;
  bool _loading = false;
  String _neonApiUrl = NeonDataApiSyncGateway.defaultProjectDataApiUrl;
  String _neonBearerToken = '';

  List<Group> get groups => _groups;
  GroupSummary? get activeSummary => _activeSummary;
  bool get loading => _loading;
  String get neonApiUrl => _neonApiUrl;
  String get neonBearerToken => _neonBearerToken;

  Future<void> initialize() async {
    _setLoading(true);
    try {
      try {
        final prefs = await SharedPreferences.getInstance();
        final savedUrl = prefs.getString(_apiUrlPrefKey);
        if (savedUrl != null && savedUrl.trim().isNotEmpty) {
          _neonApiUrl = savedUrl;
        }
        _neonBearerToken = prefs.getString(_bearerTokenPrefKey) ?? '';
      } catch (_) {
        _neonBearerToken = '';
      }
      await refreshGroups();
    } finally {
      _setLoading(false);
    }
  }

  Future<void> refreshGroups() async {
    _groups = await deps.groupReader.getAllGroups();
    notifyListeners();
  }

  Future<void> openGroup(String groupId) async {
    _activeSummary = await deps.computeGroupSummary(groupId);
    notifyListeners();
  }

  Future<Group> createGroup({
    required String name,
    required CurrencyCode currency,
    required List<String> memberNames,
  }) async {
    final group = await deps.createGroup(
      name: name,
      currency: currency,
      memberNames: memberNames,
    );
    await refreshGroups();
    return group;
  }

  Future<void> deleteGroup(String groupId) async {
    await deps.groupWriter.deleteGroup(groupId);
    if (_activeSummary?.group.id == groupId) {
      _activeSummary = null;
    }
    await refreshGroups();
  }

  Future<void> addMember(String groupId, String memberName) async {
    await deps.addMember(groupId: groupId, memberName: memberName);
    await openGroup(groupId);
    await refreshGroups();
  }

  Future<void> addExpense({
    required String groupId,
    required String description,
    required int amountMinor,
    required String paidByMemberId,
    required SplitType splitType,
    required List<String> participantIds,
    Map<String, num> splitInputs = const {},
  }) async {
    await deps.addExpense(
      groupId: groupId,
      description: description,
      amountMinor: amountMinor,
      paidByMemberId: paidByMemberId,
      splitType: splitType,
      participantIds: participantIds,
      splitInputs: splitInputs,
    );
    await openGroup(groupId);
    await refreshGroups();
  }

  Future<void> deleteExpense(String groupId, String expenseId) async {
    await deps.deleteExpense(expenseId);
    await openGroup(groupId);
    await refreshGroups();
  }

  Future<void> saveSyncSettings({
    required String url,
    required String bearerToken,
  }) async {
    _neonApiUrl = url.trim();
    _neonBearerToken = bearerToken.trim();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_apiUrlPrefKey, _neonApiUrl);
      await prefs.setString(_bearerTokenPrefKey, _neonBearerToken);
    } catch (_) {}
    notifyListeners();
  }

  Future<SyncCheckResult> testNeonConnection({
    required String url,
    required String bearerToken,
  }) async {
    await saveSyncSettings(url: url, bearerToken: bearerToken);
    return deps.syncGateway.checkHealth(
      SyncConfig(baseUrl: _neonApiUrl, bearerToken: _neonBearerToken),
    );
  }

  Future<int> pushToNeon({
    required String url,
    required String bearerToken,
  }) async {
    await saveSyncSettings(url: url, bearerToken: bearerToken);
    return deps.syncWithNeon.pushAll(
      SyncConfig(baseUrl: _neonApiUrl, bearerToken: _neonBearerToken),
    );
  }

  Future<int> pullFromNeon({
    required String url,
    required String bearerToken,
  }) async {
    await saveSyncSettings(url: url, bearerToken: bearerToken);
    final count = await deps.syncWithNeon.pullAll(
      SyncConfig(baseUrl: _neonApiUrl, bearerToken: _neonBearerToken),
    );
    await refreshGroups();
    return count;
  }

  Future<String> exportBackupJson() async {
    final all = await deps.groupReader.getAllGroups();
    final hydrated = <Map<String, dynamic>>[];
    for (final g in all) {
      final expenses = await deps.expenseReader.getExpensesByGroup(g.id);
      hydrated.add(g.copyWith(expenses: expenses).toJson());
    }
    return const JsonEncoder.withIndent('  ').convert({'groups': hydrated});
  }

  Future<Group> createSampleTrip() async {
    final group = await createGroup(
      name: 'Paseo a Guatapé',
      currency: CurrencyCode.cop,
      memberNames: const ['Mateo', 'Valentina', 'Camila', 'Santiago'],
    );
    final m = group.members;
    await addExpense(
      groupId: group.id,
      description: 'Cabaña fin de semana',
      amountMinor: 480000,
      paidByMemberId: m[0].id,
      splitType: SplitType.equal,
      participantIds: m.map((e) => e.id).toList(),
    );
    await addExpense(
      groupId: group.id,
      description: 'Almuerzo bandeja paisa',
      amountMinor: 160000,
      paidByMemberId: m[1].id,
      splitType: SplitType.percentage,
      participantIds: m.map((e) => e.id).toList(),
      splitInputs: {m[0].id: 25, m[1].id: 25, m[2].id: 25, m[3].id: 25},
    );
    await addExpense(
      groupId: group.id,
      description: 'Gasolina y peajes',
      amountMinor: 95000,
      paidByMemberId: m[2].id,
      splitType: SplitType.exact,
      participantIds: [m[0].id, m[1].id, m[2].id, m[3].id],
      splitInputs: {m[0].id: 25000, m[1].id: 25000, m[2].id: 25000, m[3].id: 20000},
    );
    return group;
  }

  void _setLoading(bool v) {
    _loading = v;
    notifyListeners();
  }
}
