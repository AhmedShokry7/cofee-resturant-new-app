import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/features/notifications/data/services/notifications_realtime_feed.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification_delivery.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification_bulk_delete.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification_composer.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_notification_metrics.dart';
import 'package:admin_app/features/notifications/domain/entities/admin_push_health.dart';
import 'package:admin_app/features/notifications/data/repositories/admin_notifications_repository.dart';
import 'package:admin_app/features/notifications/domain/repositories/notifications_repository.dart';
import 'package:admin_app/features/notifications/presentation/manager/admin_notifications_cubit.dart';
import 'package:admin_app/features/notifications/presentation/manager/admin_notifications_state.dart';
import 'package:admin_app/features/notifications/presentation/models/notification_filters.dart';

AdminNotification _notification(String id) => AdminNotification(
  id: id,
  type: AdminNotificationType.promo,
  customer: AdminNotificationCustomer(id: 'u-$id', fullName: 'Customer $id'),
  push: const AdminNotificationPush(state: AdminNotificationPushState.sent),
  titleEn: 'Title $id',
  bodyEn: 'Body $id',
  createdAt: DateTime.utc(2026, 10, 1, 9, 30),
);

class _FakeNotificationsRepository extends AdminNotificationsRepository {
  _FakeNotificationsRepository();

  List<AdminNotification> rows = const <AdminNotification>[];
  int total = 0;
  AdminNotificationMetrics metrics = AdminNotificationMetrics.empty;
  AdminPushHealth health = const AdminPushHealth();
  bool failRows = false;
  bool failMetrics = false;

  int loadCalls = 0;
  int metricsCalls = 0;
  int healthCalls = 0;
  String? lastSearch;
  String? lastType;
  bool? lastRead;
  String? lastPush;
  int? lastPage;
  int? lastPageSize;

  AdminSendResult sendResult = const AdminSendResult(
    ok: true,
    recipients: 3,
    pushReady: 2,
  );
  AdminResendResult resendResult = const AdminResendResult(
    ok: true,
    queued: true,
  );
  NotificationMutationOutcome mutation = NotificationMutationOutcome.success;
  AdminNotificationDraft? sentDraft;
  String? resentId;
  String? lastReadId;
  bool? lastReadValue;
  String? deletedId;
  bool imageDeleteFails = false;
  final List<String> uploadedImageNames = <String>[];
  final List<String> deletedImageUrls = <String>[];
  AdminNotificationMatchingIds matching = const AdminNotificationMatchingIds(
    total: 0,
    tooMany: false,
  );
  bool failMatching = false;
  int matchingCalls = 0;
  final List<List<String>> bulkBatches = <List<String>>[];
  AdminNotificationBulkDeleteBatch Function(List<String> ids)? bulkHandler;
  bool failBulk = false;
  AdminNotificationDeliveryPage deliveryPage =
      const AdminNotificationDeliveryPage();
  int deliveryCalls = 0;
  String? lastDeliveryCampaignId;
  String? lastDeliverySearch;
  int? lastDeliveryOffset;

  @override
  Future<AdminNotificationPage> loadNotifications({
    String? search,
    AdminNotificationType? type,
    bool? isRead,
    String? pushState,
    String? source,
    DateTime? dateFrom,
    DateTime? dateTo,
    int page = 0,
    int pageSize = 10,
  }) async {
    loadCalls += 1;
    lastSearch = search;
    lastType = type?.value;
    lastRead = isRead;
    lastPush = pushState;
    lastPage = page;
    lastPageSize = pageSize;
    if (failRows) throw StateError('rows failed');
    return AdminNotificationPage(total: total, rows: rows);
  }

  @override
  Future<AdminNotificationDeliveryPage> loadCampaignDeliveries({
    required String campaignId,
    String? search,
    int offset = 0,
    int limit = 25,
  }) async {
    deliveryCalls++;
    lastDeliveryCampaignId = campaignId;
    lastDeliverySearch = search;
    lastDeliveryOffset = offset;
    return deliveryPage;
  }

  @override
  Future<AdminNotificationMetrics> loadMetrics() async {
    metricsCalls += 1;
    if (failMetrics) throw StateError('metrics failed');
    return metrics;
  }

  @override
  Future<AdminPushHealth> loadPushHealth() async {
    healthCalls += 1;
    return health;
  }

  @override
  Future<String> uploadCampaignImage({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
  }) async {
    uploadedImageNames.add(fileName);
    return 'https://example.test/storage/v1/object/public/product-images/products/notifications/$fileName';
  }

  @override
  Future<void> deleteCampaignImageFile(String? imageUrl) async {
    if (imageUrl == null) return;
    if (imageDeleteFails) throw StateError('the bucket refused it');
    deletedImageUrls.add(imageUrl);
  }

  @override
  Future<AdminSendResult> sendNotification({
    required AdminNotificationType type,
    required String titleAr,
    required String titleEn,
    required String bodyAr,
    required String bodyEn,
    required AdminNotificationAudience audience,
    String? customerId,
    Map<String, dynamic> payload = const <String, dynamic>{},
  }) async {
    sentDraft = AdminNotificationDraft(
      type: type,
      titleAr: titleAr,
      titleEn: titleEn,
      bodyAr: bodyAr,
      bodyEn: bodyEn,
      audience: audience,
      customerId: customerId,
      imageUrl: payload['image_url'] as String?,
      destination: AdminNotificationDestination.fromValue(
        payload['destination'],
      ),
    );
    return sendResult;
  }

  @override
  Future<AdminResendResult> resendNotification(String notificationId) async {
    resentId = notificationId;
    return resendResult;
  }

  @override
  Future<NotificationMutationOutcome> setRead(
    String notificationId,
    bool read,
  ) async {
    lastReadId = notificationId;
    lastReadValue = read;
    return mutation;
  }

  @override
  Future<AdminNotificationMatchingIds> loadMatchingDeletableIds({
    String? search,
    AdminNotificationType? type,
    bool? isRead,
    String? pushState,
    String? source,
    DateTime? dateFrom,
    DateTime? dateTo,
  }) async {
    matchingCalls++;
    if (failMatching) throw StateError('matching failed');
    return matching;
  }

  @override
  Future<AdminNotificationBulkDeleteBatch> deleteNotificationsBatch(
    List<String> notificationIds,
  ) async {
    bulkBatches.add(List<String>.from(notificationIds));
    if (failBulk) throw StateError('bulk failed');
    final handler = bulkHandler;
    if (handler != null) return handler(notificationIds);
    final deleted = notificationIds
        .where((id) => rows.any((row) => row.id == id))
        .toList();
    rows = rows.where((row) => !deleted.contains(row.id)).toList();
    total = rows.length;
    return AdminNotificationBulkDeleteBatch(deletedIds: deleted);
  }

  @override
  Future<NotificationMutationOutcome> deleteNotification(
    String notificationId,
  ) async {
    deletedId = notificationId;
    if (mutation == NotificationMutationOutcome.success) {
      rows = rows.where((row) => row.id != notificationId).toList();
      total = rows.length;
    }
    return mutation;
  }
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 1));

/// A feed that records the subscriptions instead of opening a realtime channel.
class _FakeNotificationsFeed extends NotificationsRealtimeFeed {
  VoidCallback? _handler;
  int starts = 0;
  int disposes = 0;

  @override
  bool get isActive => starts > disposes;

  @override
  void start(VoidCallback onChanged) {
    starts += 1;
    _handler = onChanged;
  }

  @override
  Future<void> dispose() async {
    disposes += 1;
    _handler = null;
  }

  void emitChange() => _handler?.call();
}

void main() {
  setUp(() => AppLocale.instance.debugSet(AppLanguage.english));
  tearDown(() => AppLocale.instance.debugSet(AppLanguage.english));

  test(
    'the cubit loads the rows with the metrics and the push health',
    () async {
      final repository = _FakeNotificationsRepository()
        ..rows = [_notification('n1'), _notification('n2')]
        ..total = 12
        ..metrics = const AdminNotificationMetrics(total: 12, unread: 2)
        ..health = const AdminPushHealth(vaultAvailable: true);
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);

      await cubit.load();

      expect(cubit.state.status, AdminNotificationsPageStatus.ready);
      expect(cubit.state.notifications.map((row) => row.id), ['n1', 'n2']);
      expect(cubit.state.total, 12);
      expect(cubit.state.pages, 2);
      expect(cubit.state.metrics.total, 12);
      expect(cubit.state.pushHealth.vaultAvailable, isTrue);
      expect(repository.loadCalls, 1);
      expect(repository.metricsCalls, 1);
      expect(repository.healthCalls, 1);
      expect(repository.lastPage, 0);
      expect(repository.lastPageSize, 10);
      expect(repository.lastSearch, '');
      expect(repository.lastType, isNull);
      expect(repository.lastRead, isNull);
      expect(repository.lastPush, isNull);
    },
  );

  test('the filters reset the page and reach the server', () async {
    final repository = _FakeNotificationsRepository()..total = 30;
    final cubit = AdminNotificationsCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.load();

    cubit.setPage(2);
    await _settle();
    expect(cubit.state.page, 2);

    cubit.setType(NotificationTypeFilter.promo);
    await _settle();
    expect(cubit.state.type, NotificationTypeFilter.promo);
    expect(cubit.state.page, 0);
    expect(repository.lastType, 'promo');
    expect(cubit.state.isRefreshingRows, isFalse);

    cubit.setReadFilter(NotificationReadFilter.unread);
    await _settle();
    expect(cubit.state.readFilter, NotificationReadFilter.unread);
    expect(repository.lastRead, isFalse);

    cubit.setPushFilter(NotificationPushFilter.failed);
    await _settle();
    expect(cubit.state.pushFilter, NotificationPushFilter.failed);
    expect(repository.lastPush, 'failed');

    cubit.clearFilters();
    await _settle();
    expect(cubit.state.hasActiveFilters, isFalse);
    expect(repository.lastType, isNull);
    expect(repository.lastRead, isNull);
    expect(repository.lastPush, isNull);
  });

  test(
    'typing searches after a pause and clearing it refreshes at once',
    () async {
      final repository = _FakeNotificationsRepository();
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();

      final callsAfterLoad = repository.loadCalls;
      cubit.updateSearch('mona');
      expect(cubit.state.search, 'mona');
      expect(cubit.state.page, 0);
      expect(repository.loadCalls, callsAfterLoad);
      expect(repository.lastSearch, '');

      cubit.updateSearch('');
      await _settle();

      expect(cubit.state.search, '');
      expect(repository.loadCalls, callsAfterLoad + 1);
      expect(repository.lastSearch, '');
    },
  );

  test('the page is clamped to the available server pages', () async {
    final repository = _FakeNotificationsRepository()
      ..rows = [
        for (var index = 0; index < 10; index++) _notification('n$index'),
      ]
      ..total = 25;
    final cubit = AdminNotificationsCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.load();

    expect(cubit.state.pages, 3);
    cubit.setPage(1);
    await _settle();
    expect(cubit.state.page, 1);
    expect(repository.lastPage, 1);

    cubit.setPage(9);
    await _settle();
    expect(cubit.state.page, 2);
    expect(repository.lastPage, 2);
  });

  test('read, resend and delete mutations refresh the directory', () async {
    final repository = _FakeNotificationsRepository()
      ..rows = [_notification('n1'), _notification('n2')]
      ..total = 2;
    final cubit = AdminNotificationsCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.load();

    final read = await cubit.setRead('n1', true);
    expect(read, NotificationMutationOutcome.success);
    expect(repository.lastReadId, 'n1');
    expect(repository.lastReadValue, isTrue);
    expect(repository.loadCalls, 2);

    final resend = await cubit.resend('n2');
    expect(resend.queued, isTrue);
    expect(repository.resentId, 'n2');
    expect(repository.loadCalls, 3);

    final deleted = await cubit.delete('n1');
    expect(deleted, NotificationMutationOutcome.success);
    expect(repository.deletedId, 'n1');
    expect(repository.loadCalls, 4);
    expect(cubit.state.notifications.map((row) => row.id), ['n2']);
    expect(cubit.state.total, 1);
  });

  test('a successful send resets the page and refreshes the summary', () async {
    final repository = _FakeNotificationsRepository()
      ..total = 4
      ..metrics = const AdminNotificationMetrics(total: 4);
    final cubit = AdminNotificationsCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.load();
    cubit.setPage(2);
    await _settle();

    final result = await cubit.send(
      const AdminNotificationDraft(
        type: AdminNotificationType.loyalty,
        titleAr: 'هدية',
        titleEn: 'A gift',
        bodyAr: 'لك نقاط إضافية',
        bodyEn: 'Extra points for you',
        audience: AdminNotificationAudience.pushEnabled,
        imageUrl: 'https://example.test/storage/v1/object/public/product-images/products/notifications/a.png',
        destination: AdminNotificationDestination.loyalty,
      ),
    );

    expect(result.ok, isTrue);
    expect(result.recipients, 3);
    expect(repository.sentDraft?.type, AdminNotificationType.loyalty);
    expect(
      repository.sentDraft?.audience,
      AdminNotificationAudience.pushEnabled,
    );
    expect(
      repository.sentDraft?.payload['destination'],
      AdminNotificationDestination.loyalty.value,
    );
    expect(repository.sentDraft?.payload['image_url'], isNotNull);
    expect(cubit.state.page, 0);
    expect(repository.loadCalls, 2);
    expect(repository.metricsCalls, 2);
  });

  test('the rows still load when the summary requests fail', () async {
    final repository = _FakeNotificationsRepository()
      ..rows = [_notification('n1')]
      ..total = 1
      ..failMetrics = true;
    final cubit = AdminNotificationsCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state.status, AdminNotificationsPageStatus.ready);
    expect(cubit.state.notifications, hasLength(1));
    expect(cubit.state.metrics.total, 0);
  });

  test('a refused send leaves the directory untouched', () async {
    final repository = _FakeNotificationsRepository()
      ..total = 4
      ..sendResult = const AdminSendResult(ok: false, reason: 'no_recipients');
    final cubit = AdminNotificationsCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.load();

    final result = await cubit.send(
      const AdminNotificationDraft(
        type: AdminNotificationType.promo,
        titleAr: 'عرض',
        titleEn: 'A deal',
        bodyAr: 'خصم',
        bodyEn: 'A discount',
        audience: AdminNotificationAudience.pushEnabled,
      ),
    );

    expect(result.ok, isFalse);
    expect(result.reason, 'no_recipients');
    expect(repository.loadCalls, 1);
    expect(repository.metricsCalls, 1);
  });

  test('a read the database refused keeps the rows and reports it', () async {
    final repository = _FakeNotificationsRepository()
      ..rows = [_notification('n1')]
      ..total = 1
      ..mutation = NotificationMutationOutcome.failed;
    final cubit = AdminNotificationsCubit(repository: repository);
    addTearDown(cubit.close);
    await cubit.load();

    final outcome = await cubit.setRead('n1', true);

    expect(outcome, NotificationMutationOutcome.failed);
    expect(repository.loadCalls, 1);
    expect(cubit.state.notifications, hasLength(1));
  });

  test('a failing rows request becomes a failure state', () async {
    final repository = _FakeNotificationsRepository()..failRows = true;
    final cubit = AdminNotificationsCubit(repository: repository);
    addTearDown(cubit.close);

    await cubit.load();

    expect(cubit.state.status, AdminNotificationsPageStatus.failure);
    expect(cubit.state.errorMessage, isNotNull);
    expect(cubit.state.notifications, isEmpty);
  });

  group('campaign delivery details', () {
    test('the cubit forwards campaign search and page offset', () async {
      final repository = _FakeNotificationsRepository();
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);

      await cubit.loadCampaignDeliveries(
        campaignId: 'campaign-1',
        search: 'Mona',
        offset: 25,
      );

      expect(repository.deliveryCalls, 1);
      expect(repository.lastDeliveryCampaignId, 'campaign-1');
      expect(repository.lastDeliverySearch, 'Mona');
      expect(repository.lastDeliveryOffset, 25);
    });
  });

  group('the live feed', () {
    test(
      'one channel serves the page and each event reloads it quietly',
      () async {
        final repository = _FakeNotificationsRepository()
          ..rows = [_notification('n1')]
          ..total = 1;
        final feed = _FakeNotificationsFeed();
        final cubit = AdminNotificationsCubit(
          repository: repository,
          realtimeFeed: feed,
        );
        addTearDown(cubit.close);
        await cubit.load();

        cubit.startLiveUpdates();
        cubit.startLiveUpdates();
        expect(feed.starts, 1);

        feed.emitChange();
        await _settle();

        expect(repository.loadCalls, 2);
        expect(repository.metricsCalls, 2);
        expect(repository.healthCalls, 2);
        expect(cubit.state.isRefreshingRows, isFalse);
        expect(cubit.state.status, AdminNotificationsPageStatus.ready);
      },
    );

    test(
      'closing releases the channel and a late event reloads nothing',
      () async {
        final repository = _FakeNotificationsRepository()..total = 1;
        final feed = _FakeNotificationsFeed();
        final cubit = AdminNotificationsCubit(
          repository: repository,
          realtimeFeed: feed,
        );
        await cubit.load();
        cubit.startLiveUpdates();

        await cubit.close();

        expect(feed.disposes, 1);
        expect(cubit.isClosed, isTrue);
        final callsBefore = repository.loadCalls;
        feed.emitChange();
        await _settle();
        expect(repository.loadCalls, callsBefore);
      },
    );
  });

  group('the picture and the screen a campaign carries', () {
    test('the cubit puts the picked file in the bucket', () async {
      final repository = _FakeNotificationsRepository();
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);

      final url = await cubit.uploadCampaignImage(
        bytes: Uint8List.fromList(<int>[1, 2, 3]),
        fileName: 'offer.png',
        contentType: 'image/png',
      );

      expect(repository.uploadedImageNames, ['offer.png']);
      expect(url, contains('offer.png'));
    });

    test(
      'a picture that will not be thrown away is still not a failure',
      () async {
        final repository = _FakeNotificationsRepository()
          ..imageDeleteFails = true;
        final cubit = AdminNotificationsCubit(repository: repository);
        addTearDown(cubit.close);

        await expectLater(
          cubit.discardCampaignImage(
            'https://example.test/storage/v1/object/public/product-images/'
            'products/notifications/offer.png',
          ),
          completes,
        );
      },
    );

    test('a campaign carries only what the admin chose', () {
      const plain = AdminNotificationDraft(
        type: AdminNotificationType.promo,
        titleAr: 'ع',
        titleEn: 'a',
        bodyAr: 'ع',
        bodyEn: 'a',
        audience: AdminNotificationAudience.all,
        imageUrl: '   ',
        destination: AdminNotificationDestination.none,
      );
      final dressed = const AdminNotificationDraft(
        type: AdminNotificationType.promo,
        titleAr: 'ع',
        titleEn: 'a',
        bodyAr: 'ع',
        bodyEn: 'a',
        audience: AdminNotificationAudience.all,
        imageUrl: 'https://example.test/storage/v1/object/public/product-images/a.png',
        destination: AdminNotificationDestination.offers,
      );

      expect(plain.payload, isEmpty);
      expect(dressed.payload.keys.toSet(), {'image_url', 'destination'});
      expect(
        dressed.payload['image_url'],
        'https://example.test/storage/v1/object/public/product-images/a.png',
      );
      expect(dressed.payload['destination'], 'offers');
    });

    test('only the screens the customer app registers are destinations', () {
      expect(AdminNotificationDestination.fromValue('offers').value, 'offers');
      expect(AdminNotificationDestination.fromValue('orders').value, 'orders');
      expect(
        AdminNotificationDestination.fromValue('loyalty').value,
        'loyalty',
      );
      expect(
        AdminNotificationDestination.fromValue('subscription').value,
        'subscription',
      );
      expect(
        AdminNotificationDestination.fromValue('notifications').value,
        'notifications',
      );
      expect(
        AdminNotificationDestination.fromValue(null),
        AdminNotificationDestination.none,
      );
      expect(
        AdminNotificationDestination.fromValue('settings'),
        AdminNotificationDestination.settings,
      );
      expect(
        AdminNotificationDestination.fromValue('/orders'),
        AdminNotificationDestination.none,
      );
      expect(
        AdminNotificationDestination.fromValue('orders?id=7'),
        AdminNotificationDestination.none,
      );
    });
  });

  group('bulk delete selection', () {
    test('row, page and clear selection, campaign summary excluded', () async {
      final repository = _FakeNotificationsRepository()
        ..rows = [
          _notification('n1'),
          AdminNotification(
            id: 'summary',
            type: AdminNotificationType.promo,
            customer: AdminNotificationCustomer(id: 'u', fullName: 'C'),
            push: const AdminNotificationPush(
              state: AdminNotificationPushState.sent,
            ),
            campaign: const AdminNotificationCampaign(
              id: 'c1',
              isSummary: true,
            ),
          ),
        ]
        ..total = 2;
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();

      cubit.toggleRowSelection('summary');
      expect(cubit.state.selectedIds, isEmpty);
      cubit.toggleRowSelection('n1');
      expect(cubit.state.selectedIds, {'n1'});
      cubit.setPageSelection(false);
      expect(cubit.state.selectedIds, isEmpty);
      cubit.setPageSelection(true);
      expect(cubit.state.selectedIds, {'n1'});
      cubit.clearSelection();
      expect(cubit.state.selectedIds, isEmpty);
    });

    test('changing a filter clears the selection', () async {
      final repository = _FakeNotificationsRepository()
        ..rows = [_notification('n1')]
        ..total = 1;
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();
      cubit.toggleRowSelection('n1');
      cubit.setType(NotificationTypeFilter.promo);
      await _settle();
      expect(cubit.state.selectedIds, isEmpty);
      expect(cubit.state.selectedAllMatching, isFalse);
    });

    test('select all matching covers every page and flags the scope', () async {
      final repository = _FakeNotificationsRepository()
        ..rows = [_notification('n1')]
        ..total = 5
        ..matching = const AdminNotificationMatchingIds(
          total: 5,
          tooMany: false,
          ids: ['n1', 'n2', 'n3', 'n4', 'n5'],
        );
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();
      final outcome = await cubit.selectAllMatching();
      expect(outcome, NotificationBulkSelectOutcome.selected);
      expect(cubit.state.selectedIds, {'n1', 'n2', 'n3', 'n4', 'n5'});
      expect(cubit.state.selectedAllMatching, isTrue);
      expect(cubit.state.isBulkBusy, isFalse);
    });

    test('select all matching reports too many, none and failure', () async {
      final repository = _FakeNotificationsRepository()
        ..rows = [_notification('n1')]
        ..total = 1;
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();
      repository.matching = const AdminNotificationMatchingIds(
        total: 2000,
        tooMany: true,
      );
      expect(
        await cubit.selectAllMatching(),
        NotificationBulkSelectOutcome.tooMany,
      );
      expect(cubit.state.selectedIds, isEmpty);
      repository.matching = const AdminNotificationMatchingIds(
        total: 0,
        tooMany: false,
      );
      expect(
        await cubit.selectAllMatching(),
        NotificationBulkSelectOutcome.none,
      );
      repository.failMatching = true;
      expect(
        await cubit.selectAllMatching(),
        NotificationBulkSelectOutcome.failed,
      );
      expect(cubit.state.isBulkBusy, isFalse);
    });

    test(
      'bulk delete removes rows, updates total and clears selection',
      () async {
        final repository = _FakeNotificationsRepository()
          ..rows = [
            _notification('n1'),
            _notification('n2'),
            _notification('n3'),
          ]
          ..total = 3;
        final cubit = AdminNotificationsCubit(repository: repository);
        addTearDown(cubit.close);
        await cubit.load();
        cubit.setPageSelection(true);
        final result = await cubit.deleteSelected();
        expect(result?.deletedCount, 3);
        expect(repository.bulkBatches, [
          ['n1', 'n2', 'n3'],
        ]);
        expect(cubit.state.selectedIds, isEmpty);
        expect(cubit.state.isBulkBusy, isFalse);
        // _fetch reloads from the fake, which now has no rows.
        expect(cubit.state.notifications, isEmpty);
        expect(cubit.state.total, 0);
      },
    );

    test('partial bulk failure keeps unprocessed ids selected', () async {
      final repository = _FakeNotificationsRepository()
        ..rows = [_notification('n1'), _notification('n2')]
        ..total = 2
        ..bulkHandler = (ids) =>
            const AdminNotificationBulkDeleteBatch(deletedIds: ['n1']);
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();
      cubit.setPageSelection(true);
      final result = await cubit.deleteSelected();
      expect(result?.deletedCount, 1);
      expect(cubit.state.selectedIds, {'n2'});
    });

    test('a thrown bulk failure keeps the whole selection', () async {
      final repository = _FakeNotificationsRepository()
        ..rows = [_notification('n1')]
        ..total = 1
        ..failBulk = true;
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();
      cubit.toggleRowSelection('n1');
      final result = await cubit.deleteSelected();
      expect(result?.deletedCount, 0);
      expect(result?.unprocessedIds, ['n1']);
      expect(cubit.state.selectedIds, {'n1'});
    });

    test('busy state blocks repeat bulk actions', () async {
      final repository = _FakeNotificationsRepository()
        ..rows = [_notification('n1')]
        ..total = 1;
      final cubit = AdminNotificationsCubit(repository: repository);
      addTearDown(cubit.close);
      await cubit.load();
      expect(await cubit.deleteSelected(), isNull);
      cubit.toggleRowSelection('n1');
      // Simulate an in-flight bulk operation.
      cubit.emit(cubit.state.copyWith(isBulkBusy: true));
      expect(await cubit.deleteSelected(), isNull);
      expect(
        await cubit.selectAllMatching(),
        NotificationBulkSelectOutcome.busy,
      );
      cubit.toggleRowSelection('n1');
      expect(cubit.state.selectedIds, {'n1'});
    });
  });
}
