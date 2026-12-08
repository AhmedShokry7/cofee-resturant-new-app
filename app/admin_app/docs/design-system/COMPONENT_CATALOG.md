# Admin shared component catalog

| Area | Approved shared implementation | Contract |
|---|---|---|
| App shell | `AdminAppBar`, sidebar and `AdminSidebarItem` | Theme-owned surface, navigation states, density-aware rows and accessible touch sizing |
| Page structure | `AdminPageFrame`, `AdminPageHeader` | Responsive content bounds, shared title/description roles, progress state and action order |
| Search and filters | `AdminToolbar`, `AdminSearchField`, `AdminFilterButton`, `AdminRefreshAction` | Shared responsive height, theme colors, clear focus and consistent loading states |
| Buttons | `CustomBtn`, `AdminCreateButton`, `AdminToolbarButton` | M3 filled/outlined/text roles, common shape, density sizing and keyboard activation |
| Forms | `CustomTextFormField`, `AdminSelectionCheckBox`, `AdminSegmentedControl` | Theme input/focus/error roles, labels and platform touch minimum |
| Data surfaces | `AdminDirectoryPanel`, `AdminSurface`, `AdminLabeledValue` | Common surface, border, spacing and elevation |
| Tables | Flutter `DataTable` theme plus shared table tokens | Shared header typography, divider, row density and cell padding; preserve narrow card/list fallback |
| KPIs and charts | `AdminMetricCard`, `AdminTrendChart`, `AdminDonutChart`, progress widgets | Semantic KPI typography and positive/negative roles; chart motion token |
| Status | `AdminStatusBadge` | Status pair from `AdminSemanticColors`; status is also labeled textually |
| Dialogs | `AdminDialogHeader`, `AdminDialogFooter`, dialog theme | Shared title, close action, focus/error roles, dimensions and button styles |
| States | `AdminEmptyState`, `AdminInlineError`, `AdminErrorBanner`, progress widgets | Consistent loading, empty, offline/error and read-only treatment |

The development gallery is `lib/dev_gallery.dart`. It includes typography, status colors, icons, buttons, forms, toolbar, page header, KPI, status, dialog chrome, states, a populated synthetic data table, charts, motion and page composition samples. Its controls switch Arabic/English, light/dark, text scale, density and reduced motion.
