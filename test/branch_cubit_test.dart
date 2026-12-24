import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/features/branch/data/model/branch_model.dart';
import 'package:new_coffee/features/branch/data/repositories/branch_repository.dart';
import 'package:new_coffee/features/branch/presentation/manager/branch/branch_cubit.dart';

/// Branches come from the database only. The old repository invented a seeded
/// MAIN/JEDDAH list offline; that fallback was removed on purpose so a fake
/// branch can never drive real pricing and fulfilment.
const _main = Branch(
  id: '00000000-0000-4000-8000-000000000101',
  code: 'MAIN',
  nameAr: 'الفرع الرئيسي',
  nameEn: 'Main Branch',
);
const _jeddah = Branch(
  id: '00000000-0000-4000-8000-000000000102',
  code: 'JEDDAH',
  nameAr: 'فرع جدة',
  nameEn: 'Jeddah Branch',
);

class _FakeBranchRepository implements BranchRepository {
  const _FakeBranchRepository(this._branches);

  final List<Branch> _branches;

  @override
  Future<List<Branch>> activeBranches() async => _branches;
}

class _RefreshingBranchRepository extends _FakeBranchRepository {
  _RefreshingBranchRepository() : super(const [_main, _jeddah]);

  final Completer<List<Branch>> refreshResult = Completer<List<Branch>>();
  int calls = 0;

  @override
  Future<List<Branch>> activeBranches() {
    calls++;
    if (calls == 1) return super.activeBranches();
    return refreshResult.future;
  }
}

class _FailingBranchRepository implements BranchRepository {
  @override
  Future<List<Branch>> activeBranches() async =>
      throw StateError('private branch query details');
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('customer branch keeps the admin-saved address and map coordinates', () {
    final branch = Branch.fromDatabase({
      'id': 'branch-id',
      'code': 'MAIN',
      'name_ar': 'الفرع الرئيسي',
      'name_en': 'Main Branch',
      'address': 'شارع الملك فهد، الرياض',
      'address_ar': 'شارع الملك فهد، الرياض',
      'address_en': 'King Fahd Road, Riyadh',
      'latitude': '24.7136',
      'longitude': 46.6753,
    });

    expect(branch.latitude, 24.7136);
    expect(branch.longitude, 46.6753);
    expect(branch.addressAr, 'شارع الملك فهد، الرياض');
    expect(branch.addressEn, 'King Fahd Road, Riyadh');
  });

  test('without a backend the branch list is not invented', () async {
    const repository = BranchRepositoryImpl();
    await expectLater(repository.activeBranches(), throwsA(isA<StateError>()));
  });

  test('branch load state does not retain backend exception details', () async {
    final cubit = BranchCubit(repository: _FailingBranchRepository());
    await cubit.stream.firstWhere((state) => !state.isLoading);

    expect(cubit.state.error, S.couldNotLoadBranches);
    expect(cubit.state.error, isNot(contains('private branch query details')));
    await cubit.close();
  });

  test('a stored branch is restored, but none is invented', () async {
    SharedPreferences.setMockInitialValues({'selected_branch_v1': _main.id});

    final cubit = BranchCubit(
      repository: const _FakeBranchRepository([_main, _jeddah]),
    );
    await cubit.stream.firstWhere((state) => !state.isLoading);
    expect(cubit.state.selected?.code, 'MAIN');

    await cubit.select(cubit.state.branches.last);
    expect(cubit.state.selected?.code, 'JEDDAH');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('selected_branch_v1'), _jeddah.id);
    await cubit.close();
  });

  test(
    'a pending refresh cannot overwrite a newer customer selection',
    () async {
      SharedPreferences.setMockInitialValues({'selected_branch_v1': _main.id});
      final repository = _RefreshingBranchRepository();
      final cubit = BranchCubit(repository: repository);
      await cubit.stream.firstWhere((state) => !state.isLoading);

      final refresh = cubit.load();
      final selection = cubit.select(_jeddah);
      expect(cubit.state.isLoading, isFalse);
      repository.refreshResult.complete(const [_main, _jeddah]);
      await Future.wait([refresh, selection]);

      final prefs = await SharedPreferences.getInstance();
      expect(cubit.state.selected?.id, _jeddah.id);
      expect(prefs.getString('selected_branch_v1'), _jeddah.id);
      await cubit.close();
    },
  );

  test('load and select after close are ignored', () async {
    SharedPreferences.setMockInitialValues({});
    final cubit = BranchCubit(repository: const _FakeBranchRepository([_main]));
    await cubit.stream.firstWhere((state) => !state.isLoading);
    await cubit.close();

    await expectLater(cubit.load(), completes);
    await expectLater(cubit.select(_jeddah), completes);
  });

  test(
    'a failed old refresh cannot overwrite a newer branch selection',
    () async {
      final repository = _RefreshingBranchRepository();
      final cubit = BranchCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.stream.firstWhere((state) => !state.isLoading);
      final refresh = cubit.load();
      await cubit.select(_jeddah);
      repository.refreshResult.completeError(StateError('old request failed'));
      await refresh;
      expect(cubit.state.selected?.id, _jeddah.id);
      expect(cubit.state.error, isNull);
    },
  );

  test('concurrent branch retries share one request', () async {
    final repository = _RefreshingBranchRepository();
    final cubit = BranchCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.stream.firstWhere((state) => !state.isLoading);
    final refresh = cubit.load();
    expect(identical(cubit.load(), refresh), isTrue);
    expect(repository.calls, 2);
    repository.refreshResult.complete(const [_main, _jeddah]);
    await refresh;
  });

  test(
    'without a stored choice only the sole branch is auto-selected',
    () async {
      SharedPreferences.setMockInitialValues({});

      final soleBranchCubit = BranchCubit(
        repository: const _FakeBranchRepository([_main]),
      );
      await soleBranchCubit.stream.firstWhere((state) => !state.isLoading);
      expect(soleBranchCubit.state.selected?.id, _main.id);
      await soleBranchCubit.settled;
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('selected_branch_v1'), _main.id);
      await soleBranchCubit.close();

      SharedPreferences.setMockInitialValues({});
      final multipleBranchesCubit = BranchCubit(
        repository: const _FakeBranchRepository([_main, _jeddah]),
      );
      await multipleBranchesCubit.stream.firstWhere(
        (state) => !state.isLoading,
      );
      expect(multipleBranchesCubit.state.branches.length, 2);
      expect(multipleBranchesCubit.state.selected, isNull);
      await multipleBranchesCubit.close();
    },
  );

  test(
    'first use picks the closest branch and persists the later manual choice',
    () async {
      const near = Branch(
        id: 'near',
        code: 'N',
        nameAr: 'قريب',
        nameEn: 'Near',
        latitude: 17.03,
        longitude: 43.04,
      );
      const far = Branch(
        id: 'far',
        code: 'F',
        nameAr: 'بعيد',
        nameEn: 'Far',
        latitude: 16.92,
        longitude: 43.08,
      );
      final cubit = BranchCubit(
        repository: const _FakeBranchRepository([far, near]),
        locate: () async => (latitude: 17.031, longitude: 43.041),
      );
      await cubit.settled;
      expect(cubit.state.selected?.id, 'near');
      await cubit.select(far);
      await cubit.close();
      final reopened = BranchCubit(
        repository: const _FakeBranchRepository([far, near]),
        locate: () async =>
            throw StateError('saved choices must not ask for location'),
      );
      await reopened.settled;
      expect(reopened.state.selected?.id, 'far');
      await reopened.close();
    },
  );

  test('late location cannot replace a manual choice', () async {
    final gps = Completer<({double latitude, double longitude})?>();
    final cubit = BranchCubit(
      repository: const _FakeBranchRepository([_main, _jeddah]),
      locate: () => gps.future,
    );
    await cubit.stream.firstWhere((s) => !s.isLoading);
    await cubit.select(_jeddah);
    gps.complete((latitude: 0.0, longitude: 0.0));
    await cubit.settled;
    expect(cubit.state.selected?.id, _jeddah.id);
    await cubit.close();
  });

  test('each customer keeps a separate last branch', () async {
    var user = 'a';
    final cubit = BranchCubit(
      repository: const _FakeBranchRepository([_main, _jeddah]),
      currentUserIdProvider: () => user,
    );
    await cubit.settled;
    await cubit.select(_main);
    user = 'b';
    await cubit.load();
    expect(cubit.state.selected, isNull);
    await cubit.select(_jeddah);
    user = 'a';
    await cubit.load();
    expect(cubit.state.selected?.id, _main.id);
    await cubit.close();
  });

  test(
    'legacy choice is migrated before a later guest changes the device choice',
    () async {
      SharedPreferences.setMockInitialValues({'selected_branch_v1': _main.id});
      final cubit = BranchCubit(
        repository: const _FakeBranchRepository([_main, _jeddah]),
        currentUserIdProvider: () => 'customer',
      );
      await cubit.settled;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('selected_branch_v1', _jeddah.id);
      await cubit.load();
      expect(cubit.state.selected?.id, _main.id);
      await cubit.close();
    },
  );
}
