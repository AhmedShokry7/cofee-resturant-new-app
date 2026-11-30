import 'package:material_ui/material_ui.dart';

import 'package:admin_app/core/locale/app_locale.dart';
import 'package:admin_app/core/theme/app_color.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/features/marketing/presentation/manager/marketing_cubit.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

Future<void> showMarketingCampaignBuilder(
  BuildContext context,
  MarketingCubit cubit,
) async {
  final name = TextEditingController();
  final titleAr = TextEditingController();
  final titleEn = TextEditingController();
  final bodyAr = TextEditingController();
  final bodyEn = TextEditingController();
  var channel = 'push';
  var purpose = 'promotions';
  var saving = false;
  var error = '';
  String? savedDraftId;
  final ar = AppLocale.instance.isArabic;
  try {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760, maxHeight: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(24, 22, 18, 18),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColor.adminAccentSurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const AppIcon(
                          AppIcons.promotion,
                          color: AppColor.adminAccent,
                          size: 19,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              ar ? 'إنشاء حملة' : 'Create a campaign',
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              ar
                                  ? 'جهّز المحتوى العربي والإنجليزي واحفظه كمسودة للمراجعة.'
                                  : 'Prepare Arabic and English content and save a draft for review.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: ar ? 'إغلاق' : 'Close',
                        onPressed: saving
                            ? null
                            : () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          ar ? 'تفاصيل الحملة' : 'Campaign details',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: name,
                          decoration: InputDecoration(
                            labelText: ar ? 'اسم الحملة' : 'Campaign name',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            SizedBox(
                              width: 300,
                              child: DropdownButtonFormField<String>(
                                initialValue: channel,
                                decoration: InputDecoration(
                                  labelText: ar ? 'القناة' : 'Channel',
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: [
                                  DropdownMenuItem(
                                    value: 'push',
                                    child: Text(
                                      ar ? 'إشعارات التطبيق' : 'App push',
                                    ),
                                  ),
                                  DropdownMenuItem(
                                    value: 'email',
                                    child: Text(
                                      ar ? 'البريد الإلكتروني' : 'Email',
                                    ),
                                  ),
                                ],
                                onChanged: saving
                                    ? null
                                    : (value) => setState(
                                        () => channel = value ?? channel,
                                      ),
                              ),
                            ),
                            SizedBox(
                              width: 300,
                              child: DropdownButtonFormField<String>(
                                initialValue: purpose,
                                decoration: InputDecoration(
                                  labelText: ar ? 'الغرض' : 'Purpose',
                                  border: const OutlineInputBorder(),
                                  isDense: true,
                                ),
                                items: [
                                  DropdownMenuItem(
                                    value: 'promotions',
                                    child: Text(ar ? 'ترويج' : 'Promotions'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'offers',
                                    child: Text(ar ? 'عروض' : 'Offers'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'loyalty_marketing',
                                    child: Text(ar ? 'الولاء' : 'Loyalty'),
                                  ),
                                ],
                                onChanged: saving
                                    ? null
                                    : (value) => setState(
                                        () => purpose = value ?? purpose,
                                      ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        Text(
                          ar ? 'المحتوى العربي' : 'Arabic content',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: titleAr,
                          textDirection: TextDirection.rtl,
                          decoration: InputDecoration(
                            labelText: ar ? 'العنوان' : 'Title',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: bodyAr,
                          textDirection: TextDirection.rtl,
                          minLines: 3,
                          maxLines: 5,
                          decoration: InputDecoration(
                            labelText: ar ? 'نص الرسالة' : 'Message',
                            border: const OutlineInputBorder(),
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          ar ? 'المحتوى الإنجليزي' : 'English content',
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: titleEn,
                          textDirection: TextDirection.ltr,
                          decoration: InputDecoration(
                            labelText: 'Title',
                            border: const OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: bodyEn,
                          textDirection: TextDirection.ltr,
                          minLines: 3,
                          maxLines: 5,
                          decoration: InputDecoration(
                            labelText: 'Message',
                            border: const OutlineInputBorder(),
                            alignLabelWithHint: true,
                          ),
                        ),
                        if (error.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            error,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 16),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: saving
                            ? null
                            : () => Navigator.pop(dialogContext),
                        child: Text(ar ? 'إلغاء' : 'Cancel'),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: saving
                            ? null
                            : () async {
                                if (name.text.trim().isEmpty ||
                                    titleAr.text.trim().isEmpty ||
                                    titleEn.text.trim().isEmpty ||
                                    bodyAr.text.trim().isEmpty ||
                                    bodyEn.text.trim().isEmpty) {
                                  setState(
                                    () => error = ar
                                        ? 'أكمل اسم الحملة والمحتوى باللغتين.'
                                        : 'Enter a campaign name and complete both language versions.',
                                  );
                                  return;
                                }
                                setState(() {
                                  saving = true;
                                  error = '';
                                });
                                final id =
                                    savedDraftId ??
                                    await cubit.createCampaignDraft(
                                      name: name.text.trim(),
                                      channel: channel,
                                      purpose: purpose,
                                    );
                                savedDraftId = id;
                                if (id != null) {
                                  await cubit.createVersion(
                                    campaignId: id,
                                    titleAr: titleAr.text.trim(),
                                    titleEn: titleEn.text.trim(),
                                    bodyAr: bodyAr.text.trim(),
                                    bodyEn: bodyEn.text.trim(),
                                  );
                                }
                                if (!context.mounted) return;
                                final actionError = cubit.state.actionError;
                                if (id != null && actionError == null) {
                                  Navigator.pop(dialogContext);
                                } else {
                                  setState(() {
                                    saving = false;
                                    error =
                                        actionError ??
                                        (ar
                                            ? 'تعذر حفظ المسودة.'
                                            : 'The draft could not be saved.');
                                  });
                                }
                              },
                        icon: saving
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined, size: 18),
                        label: Text(ar ? 'حفظ كمسودة' : 'Save draft'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  } finally {
    name.dispose();
    titleAr.dispose();
    titleEn.dispose();
    bodyAr.dispose();
    bodyEn.dispose();
  }
}
