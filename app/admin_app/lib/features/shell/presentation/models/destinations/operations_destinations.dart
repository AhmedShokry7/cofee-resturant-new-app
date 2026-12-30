import 'package:admin_app/core/locale/app_strings.dart';
import 'package:admin_app/core/navigation/admin_destination.dart';
import 'package:admin_app/core/theme/app_icons.dart';

/// The operations domain: the counter, the kitchen, stock, stock movements and
/// payments.
List<AdminDestination> get operationsDestinations => <AdminDestination>[
  AdminDestination(
    id: 'pos',
    label: S.pos,
    icon: AppIcons.cashier,
    searchHint: S.posSearchHint,
    permission: 'pos.manage',
    section: S.sectionOperations,
    immersive: true,
    tables: <String>[
      'orders.orders',
      'orders.order_items',
      'orders.order_item_options',
      'payments.payment_transactions',
    ],
  ),
  AdminDestination(
    id: 'kitchen',
    label: S.kitchen,
    icon: AppIcons.chefHat,
    searchHint: S.searchKitchenHint,
    permission: 'kitchen.read',
    section: S.sectionOperations,
    tables: <String>['kitchen.tickets', 'kitchen.ticket_items'],
  ),
  AdminDestination(
    id: 'delivery',
    label: S.deliveryCenter,
    icon: AppIcons.deliveryTruck01,
    searchHint: S.searchOrdersHint,
    permission: 'delivery.manage',
    section: S.sectionOperations,
    tables: <String>[
      'orders.delivery_representatives',
      'orders.delivery_assignments',
      'orders.orders',
    ],
  ),
  AdminDestination(
    id: 'tables',
    label: S.tables,
    icon: AppIcons.restaurantTable,
    searchHint: S.tablesSearchHint,
    permission: 'tables.read',
    anyPermissions: <String>['tables.read', 'tables.manage'],
    section: S.sectionOperations,
    tables: <String>['floor.tables', 'floor.reservations'],
  ),
  AdminDestination(
    id: 'reservations',
    label: S.reservations,
    icon: AppIcons.calendar01,
    // The unified reservation center has its own filters, so hide global search.
    searchHint: '',
    anyPermissions: <String>['tables.read', 'tables.manage'],
    section: S.sectionOperations,
    tables: <String>['floor.reservations', 'floor.customer_event_requests'],
  ),
  AdminDestination(
    id: 'inventory',
    label: S.inventory,
    icon: AppIcons.package,
    searchHint: S.searchInventoryHint,
    permission: 'inventory.read',
    section: S.sectionOperations,
    tables: <String>['inventory.raw_materials', 'inventory.raw_material_stock'],
  ),
  AdminDestination(
    id: 'stockMovements',
    label: S.stockMovements,
    icon: AppIcons.exchange01,
    searchHint: S.searchStockMovementsHint,
    permission: 'inventory.read',
    section: S.sectionOperations,
    tables: <String>['inventory.raw_material_movements'],
  ),
  AdminDestination(
    id: 'payments',
    label: S.payments,
    icon: AppIcons.payment01,
    searchHint: S.searchPaymentsHint,
    permission: 'payments.read',
    section: S.sectionOperations,
    tables: <String>[
      'payments.payment_transactions',
      'payments.payment_attempts',
      'payments.payment_methods',
      'payments.payment_events',
    ],
  ),
];
