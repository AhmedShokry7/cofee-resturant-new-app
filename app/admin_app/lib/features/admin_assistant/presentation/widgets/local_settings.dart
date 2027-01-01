import 'dart:async';
import 'dart:io';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:admin_app/core/constants/app_dimensions.dart';
import 'package:admin_app/core/theme/app_icons.dart';
import 'package:admin_app/shared/widgets/app_icon.dart';

import '../../local/controller.dart';
import '../../local/agent.dart';
import '../../local/android_budget.dart';
import '../../local/models.dart';

class DeviceSettingsButton extends StatelessWidget {
  const DeviceSettingsButton({super.key});
  @override
  Widget build(BuildContext context) {
    final ai = LocalAi.instance;
    final ar = Directionality.of(context) == TextDirection.rtl;
    return BlocBuilder<LocalAi, Phase>(
      bloc: ai,
      builder: (context, state) {
        final stop = ai.busy && state != Phase.downloading;
        return IconButton(
          tooltip: stop
              ? (ar ? 'إلغاء الطلب' : 'Cancel request')
              : (ar ? 'الذكاء المحلي' : 'On-device AI'),
          icon: AppIcon(
            stop ? AppIcons.cancel01 : AppIcons.settings01,
            size: 18,
          ),
          onPressed: stop
              ? ai.cancel
              : () => showDialog<void>(
                  context: context,
                  builder: (_) => const DeviceSettings(),
                ),
        );
      },
    );
  }
}

class DeviceSettings extends StatefulWidget {
  const DeviceSettings({super.key, this.controller});
  final LocalAi? controller;
  @override
  State<DeviceSettings> createState() => _DeviceSettingsState();
}

class _DeviceSettingsState extends State<DeviceSettings> {
  late final ai = widget.controller ?? LocalAi.instance;
  bool loaded = false, failed = false;
  bool benchmarking = false, benchmarkCancelled = false;
  String? benchmarkReport;
  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    try {
      await ai.init();
      await ai.refresh();
      loaded = true;
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  Future<void> save({Mode? mode, Model? model, int? n}) async {
    try {
      await ai.configure(mode ?? ai.mode, model ?? ai.model, n ?? ai.cores);
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() {});
  }

  Future<void> runBenchmark() async {
    if (benchmarking || ai.busy || !Platform.isAndroid || !ai.ready) return;
    final arabicUi = Directionality.of(context) == TextDirection.rtl;
    String t(String en, String arabic) => arabicUi ? arabic : en;
    setState(() {
      benchmarking = true;
      benchmarkCancelled = false;
      benchmarkReport = null;
    });
    final samples = <AndroidProcessSample>[];
    final timings = <String>[];
    AndroidProcessSample? before;
    var sampling = false;
    Timer? sampler;
    Future<String?>? activeRequest;
    String format(LocalRequestMetrics? m) {
      if (m == null) return t('timing unavailable', 'القياسات غير متاحة');
      final hash = m.fullHash
          ? t('full SHA-256', 'فحص SHA-256 كامل')
          : t('cached SHA-256', 'فحص SHA-256 محفوظ');
      return '${t('verify', 'التحقق')} ${m.verification.inMilliseconds}ms ($hash); '
          '${t('model read + SHA', 'قراءة النموذج وSHA')} ${m.fileRead.inMilliseconds}ms '
          '/ ${(m.verificationBytes / 1048576).toStringAsFixed(1)} MiB; '
          '${t('load', 'التحميل')} ${m.modelLoadWall.inMilliseconds}ms '
          '(${t('native', 'المحرك')} ${m.modelLoadNative.inMilliseconds}ms); '
          '${t('prompt eval', 'تقييم الطلب')} ${m.promptEvaluation.inMilliseconds}ms / ${m.promptTokens}; '
          '${t('generation', 'التوليد')} ${m.tokenGeneration.inMilliseconds}ms / ${m.generatedTokens} '
          '(${m.generatedTokensPerSecond.toStringAsFixed(1)} tok/s); '
          '${t('tools', 'الأدوات')} ${m.toolExecution.inMilliseconds}ms / ${m.toolCalls}; '
          '${t('dispose', 'التحرير')} ${m.disposal.inMilliseconds}ms; '
          '${t('complete', 'الإجمالي')} ${m.elapsed.inMilliseconds}ms';
    }

    try {
      before = await AndroidProcessSample.read();
      samples.add(before);
      sampler = Timer.periodic(const Duration(milliseconds: 750), (_) async {
        if (sampling || benchmarkCancelled) return;
        sampling = true;
        try {
          samples.add(await AndroidProcessSample.read());
        } catch (_) {
          // A sample can be skipped if Android is collecting process state.
        } finally {
          sampling = false;
        }
      });
      Future<LocalToolResult?> bridge(LocalToolCall call) async {
        if (call.tool != LocalToolName.orders) return null;
        return const LocalToolResult(
          context: 'Verified order count: 17.',
          fallbackAnswer: 'There were 17 orders.',
        );
      }

      for (final (query, arabic, label) in [
        ('اعرض الطلبات', true, t('Arabic request', 'طلب عربي')),
        ('Show orders', false, t('English request', 'طلب إنجليزي')),
      ]) {
        if (benchmarkCancelled) break;
        final request = activeRequest = ai.run(query, arabic, bridge);
        final response = await request;
        activeRequest = null;
        timings.add('$label — ${format(ai.lastMetrics)}');
        if (response == null ||
            response.contains('Cancelled') ||
            benchmarkCancelled) {
          break;
        }
      }

      var cancellationMs = -1;
      if (!benchmarkCancelled && timings.length == 2) {
        final running = ai.stream.firstWhere((phase) => phase == Phase.running);
        final pending = activeRequest = ai.run('Show orders', false, bridge);
        await running.timeout(const Duration(seconds: 45));
        await Future<void>.delayed(const Duration(milliseconds: 150));
        final watch = Stopwatch()..start();
        ai.cancel();
        await pending;
        activeRequest = null;
        cancellationMs = watch.elapsedMilliseconds;
        timings.add(
          '${t('cancelled lifecycle', 'دورة الإلغاء')} — ${format(ai.lastMetrics)}; '
          '${t('cancel return', 'زمن الإلغاء')} ${cancellationMs}ms',
        );
      }
      final after = await AndroidProcessSample.read();
      samples.add(after);
      final initial = before;
      final peak = samples
          .map((sample) => sample.pssKb)
          .reduce((a, b) => a > b ? a : b);
      final nativePeak = samples
          .map((sample) => sample.nativeHeapBytes)
          .reduce((a, b) => a > b ? a : b);
      final javaPeak = samples
          .map((sample) => sample.javaHeapUsedBytes)
          .reduce((a, b) => a > b ? a : b);
      final cpuDelta = after.cpuMs - initial.cpuMs;
      final thermal = samples
          .map((sample) => sample.thermalStatus)
          .where((value) => value >= 0)
          .fold<int>(-1, (a, b) => a > b ? a : b);
      final thermalName = switch (thermal) {
        0 => t('none', 'طبيعي'),
        1 => t('light', 'خفيف'),
        2 => t('moderate', 'متوسط'),
        3 => t('severe', 'شديد'),
        4 => t('critical', 'حرج'),
        5 => t('emergency', 'طارئ'),
        6 => t('shutdown', 'إيقاف'),
        _ => t('unavailable', 'غير متاح'),
      };
      timings.insert(
        0,
        '${t('PSS idle / peak / after', 'الذاكرة PSS خامل / أقصى / بعد')} '
        '${initial.pssKb} / $peak / ${after.pssKb} KB; '
        '${t('native heap idle / peak / after', 'ذاكرة native خامل / أقصى / بعد')} '
        '${initial.nativeHeapBytes} / $nativePeak / ${after.nativeHeapBytes} B; '
        '${t('Java heap idle / peak / after', 'ذاكرة Java خامل / أقصى / بعد')} '
        '${initial.javaHeapUsedBytes} / $javaPeak / ${after.javaHeapUsedBytes} B; '
        '${t('process CPU', 'معالج العملية')} ${cpuDelta}ms; '
        '${t('thermal max', 'أقصى حرارة')} $thermalName; '
        '${t('battery', 'البطارية')} ${after.batteryPercent}%; '
        '${t('Android cycles', 'دورات أندرويد')} ${timings.length}',
      );
      if (benchmarkCancelled) {
        timings.add(
          t('Benchmark cancelled by user.', 'ألغى المستخدم الاختبار.'),
        );
      }
      if (mounted) setState(() => benchmarkReport = timings.join('\n'));
    } catch (_) {
      if (ai.busy) ai.cancel();
      final pending = activeRequest;
      if (pending != null) {
        try {
          await pending;
        } catch (_) {
          // Keep the diagnostic cleanup even when a request failed.
        }
      }
      if (mounted) {
        setState(
          () => benchmarkReport = t(
            'Benchmark stopped. Check model installation and memory.',
            'توقف الاختبار. تحقّق من تثبيت النموذج والذاكرة.',
          ),
        );
      }
    } finally {
      sampler?.cancel();
      if (mounted) setState(() => benchmarking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = Directionality.of(context) == TextDirection.rtl;
    String t(String en, String arabic) => ar ? arabic : en;
    return AlertDialog(
      scrollable: true,
      title: Text(t('On-device AI · Beta', 'الذكاء المحلي · تجريبي')),
      content: SizedBox(
        width: AppDimensions.dialogFormWidth,
        child: BlocBuilder<LocalAi, Phase>(
          bloc: ai,
          builder: (context, state) {
            if (failed || !ai.supported) {
              return Text(
                t('Local inference unavailable', 'التشغيل المحلي غير متاح'),
              );
            }
            if (!loaded) return const LinearProgressIndicator();
            final status = ar
                ? [
                    'غير مثبّت',
                    'جارٍ التنزيل',
                    'جاهز',
                    'جارٍ التحميل',
                    'قيد التشغيل',
                    'بانتظار البيانات',
                    'إعداد الرد',
                    'إلغاء',
                    'تحرير الذاكرة',
                    'خامل',
                    'تعذّرت العملية',
                  ][state.index]
                : state.name;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t(
                    'Live data and history use Supabase. Local Only keeps prompts away from cloud AI.',
                    'تحتاج البيانات المباشرة والمحادثات إلى Supabase. يمنع الوضع المحلي إرسال الطلبات إلى الذكاء السحابي.',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                DropdownButton<Mode>(
                  isExpanded: true,
                  value: ai.mode,
                  items: [
                    for (final m in Mode.values)
                      DropdownMenuItem(
                        value: m,
                        child: Text(
                          [
                            t('Cloud only', 'سحابي فقط'),
                            t('Local only', 'محلي فقط'),
                            t('Allow cloud fallback', 'السماح بالرجوع للسحابة'),
                          ][m.index],
                        ),
                      ),
                  ],
                  onChanged: ai.busy ? null : (v) => save(mode: v),
                ),
                if (ai.mode == Mode.preferred)
                  Text(
                    t(
                      'If local inference fails, prompts and context may go to the configured cloud provider.',
                      'عند تعذّر التشغيل المحلي قد يُرسل الطلب والسياق إلى المزوّد السحابي.',
                    ),
                  ),
                DropdownButton<Model>(
                  isExpanded: true,
                  value: ai.model,
                  items: [
                    for (final m in Model.values)
                      DropdownMenuItem(
                        value: m,
                        child: Text(
                          '${m.label} · ${(m.bytes / 1048576).ceil()} MiB',
                        ),
                      ),
                  ],
                  onChanged: ai.busy ? null : (v) => save(model: v),
                ),
                const Text('Q4_K_M · Unsloth · Hugging Face'),
                Text(
                  t(
                    'Windows intent test · ${ai.model == Model.small ? 19 : 18}/22 · Experimental',
                    'اختبار تحديد الطلب على Windows · ${ai.model == Model.small ? 19 : 18}/22 · تجريبي',
                  ),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                Text(
                  t(
                    'Allow 64 MiB extra. Context 1024. Unload after every turn.',
                    'وفّر 64 MiB إضافية. السياق 1024. تحرير الذاكرة بعد كل طلب.',
                  ),
                ),
                Text(
                  t(
                    'CPU only · batch 128 · no GPU reservation',
                    'المعالج فقط · دفعة 128 · لا حجز لذاكرة الرسوميات',
                  ),
                ),
                DropdownButton<int>(
                  isExpanded: true,
                  value: ai.cores,
                  items: [
                    for (var n = 1; n <= ai.maxThreads; n++)
                      DropdownMenuItem(
                        value: n,
                        child: Text(t('CPU threads · $n', 'خيوط المعالج · $n')),
                      ),
                  ],
                  onChanged: ai.busy ? null : (v) => save(n: v),
                ),
                Text(status, style: Theme.of(context).textTheme.titleSmall),
                if (state == Phase.downloading)
                  LinearProgressIndicator(value: ai.percent / 100),
                if (ai.busy)
                  TextButton(
                    onPressed: () {
                      if (benchmarking) benchmarkCancelled = true;
                      ai.cancel();
                    },
                    child: Text(
                      state == Phase.downloading
                          ? t('Pause', 'إيقاف مؤقت')
                          : t('Cancel', 'إلغاء'),
                    ),
                  )
                else ...[
                  if (Platform.isAndroid && ai.ready)
                    FilledButton.tonal(
                      onPressed: benchmarking ? null : runBenchmark,
                      child: Text(
                        t('Run device benchmark', 'تشغيل قياس الجهاز'),
                      ),
                    ),
                  FilledButton(
                    onPressed: () async {
                      final choice = ai.model;
                      final modelLabel = choice.label;
                      final mb = (choice.bytes / 1048576).ceil();
                      final accepted = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: Text(
                            t('Download local model?', 'تنزيل النموذج المحلي؟'),
                          ),
                          content: Text(
                            t(
                              'Download $modelLabel ($mb MiB) into private app storage. Model output is released after each request.',
                              'سيُنزل $modelLabel بحجم $mb MiB إلى مساحة التطبيق الخاصة. تُحرر موارد النموذج بعد كل طلب.',
                            ),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: Text(t('Cancel', 'إلغاء')),
                            ),
                            FilledButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: Text(t('Download', 'تنزيل')),
                            ),
                          ],
                        ),
                      );
                      if (accepted == true) {
                        await ai.manage(
                          update: () {
                            if (mounted) setState(() {});
                          },
                        );
                      }
                    },
                    child: Text(
                      ai.ready
                          ? t('Verify / repair', 'تحقق أو إصلاح')
                          : t('Download / resume', 'تنزيل أو استئناف'),
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      final yes = await showDialog<bool>(
                        context: context,
                        builder: (c) => AlertDialog(
                          title: Text(
                            t('Delete model files?', 'حذف ملفات النموذج؟'),
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.pop(c, false),
                              child: Text(t('Cancel', 'إلغاء')),
                            ),
                            TextButton(
                              onPressed: () => Navigator.pop(c, true),
                              child: Text(t('Delete', 'حذف')),
                            ),
                          ],
                        ),
                      );
                      if (yes == true) await ai.manage(remove: true);
                    },
                    child: Text(t('Delete files', 'حذف الملفات')),
                  ),
                ],
                if (benchmarkReport != null)
                  SelectableText(
                    benchmarkReport!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
              ],
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(t('Close', 'إغلاق')),
        ),
      ],
    );
  }
}
