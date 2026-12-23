import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/features/auth/data/model/auth_user.dart';
import 'package:new_coffee/features/auth/data/repositories/auth_repository.dart';

part 'current_user_state.dart';

/// The signed-in customer, read through the manager layer.
///
/// The home greeting and the profile page each used to start their own
/// `currentUser()` future inside a widget and rebuild with `setState`, so the
/// same row was read twice per tab and a name the customer edited only reached
/// the screen that happened to re-read it.
class CurrentUserCubit extends Cubit<CurrentUserState> {
  CurrentUserCubit({required this._repository})
    : super(const CurrentUserState());

  final AuthRepository _repository;
  int _loadGeneration = 0;

  /// Reads the session's customer.
  ///
  /// A stale read cannot replace a newer refresh, and a transient read failure
  /// does not erase the last confirmed profile. A successful signed-out read
  /// still clears the prior account's profile.
  Future<void> load() async {
    if (isClosed) return;
    final generation = ++_loadGeneration;
    emit(state.copyWith(isLoading: true));
    AuthUser? user;
    var readSucceeded = false;
    try {
      user = await _repository.currentUser();
      readSucceeded = true;
    } catch (_) {
      // A transient network failure must not erase the last confirmed profile.
    }
    if (isClosed || generation != _loadGeneration) return;
    emit(
      state.copyWith(
        user: user,
        isLoading: false,
        clearUser: readSucceeded && user == null,
      ),
    );
  }
}
