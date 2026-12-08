import 'package:admin_app/features/websites/domain/customer_website.dart';

abstract interface class CustomerWebsiteRepository {
  Future<CustomerWebsitePage> loadPage({
    required int page,
    required int pageSize,
    required String search,
  });
}
