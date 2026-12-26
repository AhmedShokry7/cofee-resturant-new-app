import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:new_coffee/core/locale/app_strings.dart';
import 'package:new_coffee/core/services/supabase_service.dart';
import 'package:new_coffee/core/services/shared_pref.dart';
import 'package:new_coffee/features/profile/data/model/profile_photo_exception.dart';
import 'package:new_coffee/features/profile/data/repositories/profile_photo_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthChangeEvent, AuthState;

part 'profile_state.dart';

/// Owns the customer's profile photo.
///
/// The photo is a [ProfilePhotoRepository] concern; this cubit only decides what
/// is on screen and when. It keeps two sources apart instead of treating them
/// as one image:
///
///   * [ProfileState.imageBytes]  the image itself, held in memory. It is the
///                                bytes the customer just picked, or the bytes
///                                read back from Storage.
///   * [ProfileState.avatarPath]  the Storage path persisted on the profile.
///                                This is the source of truth.
///
/// The bucket is private, so the image is read back with the customer's own
/// session instead of through a signed URL. A signed URL would have to be
/// minted before every read, expires after an hour, and changes on every
/// refresh, which defeats every image cache in the app. Holding the bytes
/// renders the avatar instantly and needs no network at all after the first
/// read.
///
/// Everything the customer sees is keyed to the signed-in identity. Signing out
/// or switching accounts drops all of it, so one customer's photo can never be
/// rendered for another.
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit({required this._repository}) : super(const ProfileState()) {
    // Seeded from the same source the repository reads, so restoring the
    // session that is already present is not mistaken for a switch to it.
    _identity = SupabaseService.isReady
        ? SupabaseService.client.auth.currentUser?.id
        : null;
    if (SupabaseService.isReady) {
      _authSubscription = SupabaseService.client.auth.onAuthStateChange.listen(
        _onAuthStateChanged,
      );
    }
    load();
  }

  final ProfilePhotoRepository _repository;

  StreamSubscription<AuthState>? _authSubscription;

  /// Identity whose photo is currently in state. Null means guest.
  String? _identity;

  /// Monotonic id of the newest operation. Only the holder may write state, so a
  /// slow upload cannot land after a sign-out cleared the avatar.
  int _generation = 0;

  @override
  Future<void> close() {
    _authSubscription?.cancel();
    return super.close();
  }

  /// Reads the persisted path and downloads the photo behind it.
  ///
  /// Called on app start, on sign-in, and whenever the page is opened. A guest
  /// or an account without a photo ends with nothing to show, which is the
  /// intended fallback rather than an error.
  Future<void> load() async {
    if (isClosed) return;
    final generation = ++_generation;
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      // Show this account's last verified image immediately while the profile
      // path and private Storage object are checked in the background.
      final userId = _identity;
      final cacheKey = userId == null ? null : _cacheKey(userId);
      String? cachedPath;
      if (cacheKey != null) {
        final rawCache = await SharedPref.getValue(key: cacheKey);
        if (isClosed || generation != _generation) return;
        if (rawCache != null) {
          try {
            final cached = jsonDecode(rawCache) as Map<String, dynamic>;
            cachedPath = cached['path']?.toString();
            final encoded = cached['bytes']?.toString();
            if (encoded != null && encoded.isNotEmpty) {
              emit(
                state.copyWith(
                  imageBytes: base64Decode(encoded),
                  avatarPath: cachedPath,
                  isLoading: true,
                ),
              );
            }
          } catch (_) {
            await SharedPref.setValue(key: cacheKey, value: '');
          }
        }
      }
      final path = (await _repository.loadAvatarPath())?.trim();
      if (isClosed || generation != _generation) return;
      if (path == null || path.isEmpty) {
        emit(state.copyWith(clearAvatar: true, isLoading: false));
        if (cacheKey != null) {
          try {
            await SharedPref.setValue(key: cacheKey, value: '');
          } catch (_) {
            // A local cache failure cannot override the authoritative profile.
          }
        }
        return;
      }
      if (cachedPath == path && state.imageBytes != null) {
        emit(state.copyWith(avatarPath: path, isLoading: false));
        return;
      }
      final bytes = await _repository.downloadAvatar(path);
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(imageBytes: bytes, avatarPath: path, isLoading: false),
      );
      if (cacheKey != null) {
        try {
          await SharedPref.setValue(
            key: cacheKey,
            value: jsonEncode({'path': path, 'bytes': base64Encode(bytes)}),
          );
        } catch (_) {
          // The downloaded profile photo is already visible; cache is optional.
        }
      }
    } on ProfilePhotoException catch (error) {
      if (isClosed || generation != _generation) return;
      if (error.failure == ProfilePhotoFailure.notSignedIn) {
        // Nobody is signed in, so there is no photo to show and nothing
        // failed. A guest reaching this point is the normal case after a
        // sign-out, not something the customer has to read about.
        emit(
          state.copyWith(clearAvatar: true, isLoading: false, clearError: true),
        );
        return;
      }
      if (state.imageBytes != null) {
        emit(state.copyWith(isLoading: false, clearError: true));
        return;
      }
      // Keep the path: the photo may still exist and a later refresh can
      // recover. Drop the bytes so a dead image is never rendered.
      emit(
        state.copyWith(
          clearImage: true,
          isLoading: false,
          error: error.failure.name,
        ),
      );
    } catch (error, stackTrace) {
      if (isClosed || generation != _generation) return;
      if (state.imageBytes != null) {
        emit(state.copyWith(isLoading: false, clearError: true));
        return;
      }
      emit(
        state.copyWith(
          clearImage: true,
          isLoading: false,
          error: ProfilePhotoFailure.photoLoadFailed.name,
        ),
      );
      addError(error, stackTrace);
    }
  }

  /// Stores a freshly picked image and records it on the profile.
  ///
  /// The picked bytes stay on screen for the whole round trip so the avatar does
  /// not blink back to the old photo. If anything fails the preview is dropped
  /// and whatever was persisted takes over again.
  Future<void> upload(Uint8List bytes) async {
    if (isClosed) return;
    // Rejected locally so an unsupported container never costs a round trip.
    // The repository checks again: the bucket's allowlist is the real limit.
    if (detectProfileImageFormat(bytes) == null) {
      emit(
        state.copyWith(
          clearImage: true,
          isUploading: false,
          error: ProfilePhotoFailure.unsupportedFormat.name,
        ),
      );
      return;
    }
    // The photo that is on screen right now. It comes back if the upload fails,
    // so a failure never leaves the customer with no avatar at all.
    final previousBytes = state.imageBytes;
    final generation = ++_generation;
    emit(
      state.copyWith(imageBytes: bytes, isUploading: true, clearError: true),
    );
    try {
      final path = await _repository.uploadAvatar(bytes);
      if (isClosed || generation != _generation) return;
      // The bytes that were just uploaded are the saved photo, so there is
      // nothing to download: the preview simply becomes the saved photo.
      emit(
        state.copyWith(
          imageBytes: bytes,
          avatarPath: path,
          isUploading: false,
          isLoading: false,
        ),
      );
      final userId = _identity;
      if (userId != null) {
        // The database path is authoritative. A device cache failure after a
        // successful upload must never roll the visible avatar back to the
        // previous photo or report the saved upload as failed.
        try {
          await SharedPref.setValue(
            key: _cacheKey(userId),
            value: jsonEncode({'path': path, 'bytes': base64Encode(bytes)}),
          );
        } catch (_) {
          // The next load will compare the cached path with the saved path and
          // download the current photo from Storage.
        }
      }
    } on ProfilePhotoException catch (error) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          imageBytes: previousBytes,
          clearImage: previousBytes == null,
          isUploading: false,
          error: error.failure.name,
        ),
      );
    } catch (error, stackTrace) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          imageBytes: previousBytes,
          clearImage: previousBytes == null,
          isUploading: false,
          error: ProfilePhotoFailure.uploadFailed.name,
        ),
      );
      addError(error, stackTrace);
    }
  }

  /// Drops everything about the current photo. Used on sign-out and on an
  /// account switch, so no cached image outlives the session that produced it.
  void clear() {
    _generation++;
    emit(const ProfileState(isLoading: false));
  }

  static String _cacheKey(String userId) => 'profile_avatar_v1_$userId';

  /// Whether the signed-in customer changed, in which case everything about the
  /// previous customer's photo must be dropped.
  ///
  /// Returns true when this really was a different identity. An ordinary
  /// refresh, a token rotation or a profile edit leaves the photo alone.
  @visibleForTesting
  bool applyIdentityTransition(String? identity) {
    if (identity == _identity) return false;
    _identity = identity;
    // Invalidate anything in flight under the previous identity before it can
    // write the previous customer's image into this one's state.
    _generation++;
    emit(const ProfileState(isLoading: false));
    return true;
  }

  /// `signedIn` brings a different customer's photo and must adopt it.
  /// `signedOut` must drop the signed-in customer's photo entirely.
  /// `passwordRecovery` belongs with `signedIn`: GoTrue emits it instead of
  /// `signedIn` when a recovery link establishes the session. `initialSession` is
  /// ignored because the auth stream replays its latest event to every new
  /// listener and the constructor load already read that same session.
  /// `tokenRefreshed` rotates a token and `userUpdated` edits the profile;
  /// neither can change whose photo this is.
  @visibleForTesting
  bool shouldReloadOnAuthEvent(AuthState auth) =>
      auth.event == AuthChangeEvent.signedIn ||
      auth.event == AuthChangeEvent.passwordRecovery ||
      auth.event == AuthChangeEvent.signedOut;

  @visibleForTesting
  void handleAuthStateChanged(AuthState auth) {
    if (!shouldReloadOnAuthEvent(auth)) return;
    applyIdentityTransition(auth.session?.user.id);
    if (isClosed) return;
    if (auth.event == AuthChangeEvent.signedOut) {
      // A signed-out customer has no photo. Reloading would ask the backend
      // for a path nobody is allowed to read, and the refusal was reported to
      // the customer as "the photo could not be saved" while they were simply
      // signing out.
      emit(const ProfileState(isLoading: false));
      return;
    }
    unawaited(load());
  }

  void _onAuthStateChanged(AuthState auth) => handleAuthStateChanged(auth);
}
