import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';
import 'package:new_coffee/features/auth/presentation/manager/current_user/current_user_cubit.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.user, this.error});

  AuthUser? user;
  Object? error;

  @override
  Future<AuthUser?> currentUser() async {
    if (error != null) throw error!;
    return user;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _GatedAuthRepository implements AuthRepository {
  _GatedAuthRepository(this.gate);

  final Completer<AuthUser?> gate;

  @override
  Future<AuthUser?> currentUser() => gate.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

void main() {
  group('CurrentUserCubit', () {
    test('the name is read from the session', () async {
      final cubit = CurrentUserCubit(
        repository: _FakeAuthRepository(
          user: const AuthUser(id: 'u1', name: '  Ahmed  '),
        ),
      );
      addTearDown(cubit.close);
      await cubit.load();

      expect(cubit.state.name, 'Ahmed');
      expect(cubit.state.isLoading, isFalse);
    });

    test('an unreadable session leaves no name and no spinner', () async {
      final cubit = CurrentUserCubit(
        repository: _FakeAuthRepository(error: StateError('offline')),
      );
      addTearDown(cubit.close);
      await cubit.load();

      expect(cubit.state.name, isEmpty);
      expect(cubit.state.isLoading, isFalse);
    });

    test(
      'a signed-out customer clears the name a previous read left',
      () async {
        final repository = _FakeAuthRepository(
          user: const AuthUser(id: 'u1', name: 'Ahmed'),
        );
        final cubit = CurrentUserCubit(repository: repository);
        addTearDown(cubit.close);
        await cubit.load();
        expect(cubit.state.name, 'Ahmed');

        repository.user = null;
        await cubit.load();
        expect(cubit.state.user, isNull);
        expect(cubit.state.name, isEmpty);
      },
    );

    test('a failed refresh preserves the last confirmed profile', () async {
      final repository = _FakeAuthRepository(
        user: const AuthUser(id: 'u1', name: 'Ahmed'),
      );
      final cubit = CurrentUserCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();

      repository.error = StateError('offline');
      await cubit.load();

      expect(cubit.state.user?.id, 'u1');
      expect(cubit.state.name, 'Ahmed');
      expect(cubit.state.isLoading, isFalse);
    });

    test('an older profile read cannot overwrite a newer one', () async {
      final first = Completer<AuthUser?>();
      final second = Completer<AuthUser?>();
      var calls = 0;
      final repository = _SequencedAuthRepository(
        () => switch (calls++) {
          0 => first.future,
          _ => second.future,
        },
      );
      final cubit = CurrentUserCubit(repository: repository);
      addTearDown(cubit.close);

      final firstLoad = cubit.load();
      final secondLoad = cubit.load();
      second.complete(const AuthUser(id: 'u2', name: 'New profile'));
      await secondLoad;
      first.complete(const AuthUser(id: 'u1', name: 'Old profile'));
      await firstLoad;

      expect(cubit.state.user?.id, 'u2');
      expect(cubit.state.name, 'New profile');
    });

    test('a read that lands after the tab closed is dropped', () async {
      final gate = Completer<AuthUser?>();
      final cubit = CurrentUserCubit(repository: _GatedAuthRepository(gate));
      final loading = cubit.load();

      await cubit.close();
      gate.complete(const AuthUser(id: 'u1', name: 'Ahmed'));
      await loading;

      expect(cubit.state.user, isNull);
    });
  });
}

class _SequencedAuthRepository implements AuthRepository {
  _SequencedAuthRepository(this.read);

  final Future<AuthUser?> Function() read;

  @override
  Future<AuthUser?> currentUser() => read();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
