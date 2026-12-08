class CustomerWebsite {
  const CustomerWebsite({
    required this.id,
    required this.userId,
    required this.title,
    required this.description,
    required this.contactEmail,
    required this.contactPhone,
    required this.theme,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String userId;
  final String title;
  final String description;
  final String contactEmail;
  final String contactPhone;
  final String theme;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

class CustomerWebsitePage {
  const CustomerWebsitePage({required this.records, required this.totalCount});

  final List<CustomerWebsite> records;
  final int totalCount;
}
