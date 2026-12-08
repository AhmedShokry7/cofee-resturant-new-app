import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';

import 'package:admin_app/core/error/admin_error_message.dart';
import 'package:admin_app/features/banners/di/banners_dependencies.dart';
import 'package:admin_app/features/banners/domain/entities/admin_banner.dart';
import 'package:admin_app/features/banners/domain/repositories/banner_repository.dart';
import 'package:admin_app/features/banners/domain/usecases/create_banner.dart';
import 'package:admin_app/features/banners/domain/usecases/delete_banner.dart';
import 'package:admin_app/features/banners/domain/usecases/delete_banner_image_file.dart';
import 'package:admin_app/features/banners/domain/usecases/load_banners.dart';
import 'package:admin_app/features/banners/domain/usecases/set_published.dart';
import 'package:admin_app/features/banners/domain/usecases/update_banner.dart';
import 'package:admin_app/features/banners/domain/usecases/update_banner_image.dart';
import 'package:admin_app/features/banners/domain/usecases/upload_banner_image.dart';
import 'package:admin_app/features/banners/presentation/manager/admin_banner_state.dart';

class AdminBannerCubit extends Cubit<AdminBannerState> {
  AdminBannerCubit({BannerRepository? repository})
    : this._withUseCases(repository ?? BannersDependencies.repository);

  AdminBannerCubit._withUseCases(BannerRepository repository)
    : _loadBanners = LoadBannersUseCase(repository),
      _createBanner = CreateBannerUseCase(repository),
      _updateBanner = UpdateBannerUseCase(repository),
      _deleteBanner = DeleteBannerUseCase(repository),
      _setPublished = SetPublishedUseCase(repository),
      _updateBannerImage = UpdateBannerImageUseCase(repository),
      _uploadBannerImage = UploadBannerImageUseCase(repository),
      _deleteBannerImageFile = DeleteBannerImageFileUseCase(repository),
      super(const AdminBannerState());

  final LoadBannersUseCase _loadBanners;
  final CreateBannerUseCase _createBanner;
  final UpdateBannerUseCase _updateBanner;
  final DeleteBannerUseCase _deleteBanner;
  final SetPublishedUseCase _setPublished;
  final UpdateBannerImageUseCase _updateBannerImage;
  final UploadBannerImageUseCase _uploadBannerImage;
  final DeleteBannerImageFileUseCase _deleteBannerImageFile;

  Future<void> load() async {
    if (isClosed) return;
    emit(state.copyWith(status: AdminBannerStatus.loading, clearError: true));
    try {
      final banners = await _loadBanners();
      if (isClosed) return;
      emit(
        state.copyWith(
          status: AdminBannerStatus.ready,
          banners: banners,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: AdminBannerStatus.failure,
          errorMessage: adminErrorMessage(error),
        ),
      );
    }
  }

  /// يُنشئ البانر ويضيفه إلى القائمة، ويترك الرفض يمرّ كما تمرّ سائر كتابات
  /// هذه القاعدة: من يستدعي هذا الأمر هو من يرى السبب، لا حالةٌ صامتة هنا.
  Future<AdminBanner> createBanner(AdminBanner banner) async {
    if (isClosed) return banner;
    final created = await _createBanner(banner);
    if (isClosed) return created;
    emit(
      state.copyWith(
        banners: <AdminBanner>[...state.banners, created],
        clearError: true,
      ),
    );
    return created;
  }

  Future<void> updateBanner(AdminBanner banner) async {
    if (isClosed) return;
    await _updateBanner(banner);
    if (isClosed) return;
    emit(
      state.copyWith(
        banners: state.banners
            .map((entry) => entry.id == banner.id ? banner : entry)
            .toList(growable: false),
        clearError: true,
      ),
    );
  }

  Future<void> deleteBanner(String id) async {
    if (isClosed) return;
    await _deleteBanner(id);
    if (isClosed) return;
    emit(
      state.copyWith(
        banners: state.banners
            .where((entry) => entry.id != id)
            .toList(growable: false),
        clearError: true,
      ),
    );
  }

  Future<void> togglePublished(AdminBanner banner) async {
    if (isClosed) return;
    final next = !banner.isPublished;
    await _setPublished(banner.id, next);
    if (isClosed) return;
    emit(
      state.copyWith(
        banners: state.banners
            .map(
              (entry) => entry.id == banner.id
                  ? entry.copyWith(isPublished: next)
                  : entry,
            )
            .toList(growable: false),
        clearError: true,
      ),
    );
  }

  Future<void> updateBannerImage(String bannerId, String? imageUrl) async {
    if (isClosed) return;
    await _updateBannerImage(bannerId, imageUrl);
    if (isClosed) return;
    emit(
      state.copyWith(
        banners: state.banners
            .map(
              (entry) => entry.id == bannerId
                  ? entry.copyWith(imageUrl: imageUrl ?? '')
                  : entry,
            )
            .toList(growable: false),
        clearError: true,
      ),
    );
  }

  Future<String> uploadBannerImage({
    required String? bannerId,
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) async {
    if (isClosed) return '';
    final url = await _uploadBannerImage(
      bannerId: bannerId,
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
    );
    if (bannerId != null && !isClosed) {
      await updateBannerImage(bannerId, url);
    }
    return url;
  }

  Future<void> deleteBannerImageFile(String? imageUrl) async {
    if (isClosed) return;
    await _deleteBannerImageFile(imageUrl);
  }
}
