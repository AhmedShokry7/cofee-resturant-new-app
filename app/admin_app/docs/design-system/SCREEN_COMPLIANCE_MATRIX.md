# Admin screen compliance matrix

The full Admin source inventory contains 35 feature areas and 973 feature Dart files. All routes receive the centralized `ThemeClass` Material 3 theme at the app root. The following shared shell and component files were migrated to semantic theme roles and density-aware dimensions as part of this implementation:

| Surface | Source | Centralized treatment | Rendered route verification |
|---|---|---|---|
| Global theme | `core/theme/theme_class.dart` | M3 ColorScheme, TextTheme and component themes | Gallery rendered |
| Sidebar and app bar | `features/shell/.../admin_sidebar_item.dart`, `admin_app_bar.dart` | Density, navigation type and dimensions | Shell widget tests pass; signed-in shell needs live session |
| Page headers and toolbars | `shared/widgets/admin_page_header.dart`, `admin_toolbar.dart` | Semantic type/color, responsive density and controls | Gallery rendered |
| KPI cards and status | `admin_metric_card.dart`, `admin_status_badge.dart` | Semantic status/value roles and common surfaces | Gallery rendered |
| Dialog chrome and fields | `admin_dialog_chrome.dart`, `custom_text_form_field.dart`, `custom_btn.dart` | M3 theme roles, shared shape, focus and density | Gallery rendered |
| Directory/data panel | `admin_directory_panel.dart`, `admin_surface.dart` | Surface, outline, shadow and typography roles | Gallery populated with synthetic rows |

| Feature area (all use root M3 theme) | Route examples / module |
|---|---|
| Access and startup | auth, startup, shell |
| Operations | dashboard, orders, carts, kitchen, delivery, delivery_zones, tables, pos |
| Catalog and stock | catalog, bundles, option_groups, inventory |
| People | customers, staff, hr, roles |
| Growth and customer voice | coupons, loyalty, subscriptions_admin, subscription_plans_admin, reviews |
| Content and appearance | content, banners, appearance, visual_editor, email_design, websites |
| Administration and assistance | branches, notifications, audit, admin_assistant, ai_knowledge |

Root theme inheritance preserves existing business logic and destinations. A source inventory is not a substitute for visiting every authenticated state: live route coverage remains pending because this isolated worktree has no authenticated tenant/session and the gallery has no authority to grant permissions. Use synthetic fixtures with the project’s existing session/test harness before asserting route-level visual completion. Customer and Supabase files were not modified.
