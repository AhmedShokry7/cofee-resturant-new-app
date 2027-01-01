import 'package:admin_app/features/notifications/domain/entities/admin_notification_delivery.dart';
import 'package:admin_app/features/notifications/domain/repositories/notifications_repository.dart';

class LoadCampaignDeliveriesUseCase {
  const LoadCampaignDeliveriesUseCase(this._repository);

  final NotificationsRepository _repository;

  Future<AdminNotificationDeliveryPage> call({
    required String campaignId,
    String? search,
    int offset = 0,
    int limit = 25,
  }) => _repository.loadCampaignDeliveries(
    campaignId: campaignId,
    search: search,
    offset: offset,
    limit: limit,
  );
}
