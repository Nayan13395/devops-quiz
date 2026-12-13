import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../l10n/app_localizations.dart';

import '../services/certificate_service.dart';
import '../services/question_service.dart';
import '../services/referral_service.dart';
import '../services/user_profile_service.dart';
import '../services/whats_new_service.dart';
import '../widgets/certificate_view.dart';

Future<String?> resolveCertificateHolderName(BuildContext context) async {
  final String? saved = await CertificateService.savedName();

  if (saved != null) return saved;

  try {
    if (UserProfileService.isGoogleUser) {
      final String name = UserProfileService.displayName;

      if (name.isNotEmpty && name != 'Guest') return name;
    }
  } catch (_) {
    // Firebase is unavailable (for example in tests): ask the user instead.
  }

  if (!context.mounted) return null;

  return askHolderName(context);
}

Future<String?> askHolderName(
  BuildContext context, {
  String initial = '',
}) async {
  final controller = TextEditingController(text: initial);

  final String? name = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(
        AppLocalizations.of(context)?.certificateNameOnCertificate ??
            'Name on certificate',
      ),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        decoration: InputDecoration(
          hintText:
              AppLocalizations.of(context)?.certificateEnterFullName ??
              'Enter your full name',
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(
            AppLocalizations.of(context)?.accountWelcomeCancel ?? 'Cancel',
          ),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
          child: Text(AppLocalizations.of(context)?.quizTimerSave ?? 'Save'),
        ),
      ],
    ),
  );

  controller.dispose();

  if (name == null || name.isEmpty) return null;

  await CertificateService.saveName(name);

  return name;
}

// ============================================================
// LIST OF CATEGORIES AND PROGRESS
// ============================================================

class CertificatesScreen extends StatefulWidget {
  const CertificatesScreen({super.key});

  @override
  State<CertificatesScreen> createState() => _CertificatesScreenState();
}

class _CertificatesScreenState extends State<CertificatesScreen> {
  bool _loading = true;

  final Map<String, Map<int, int>> _progress = {};
  Map<String, CertificateInfo> _certificates = {};

  @override
  void initState() {
    super.initState();

    WhatsNewService.markFeatureSeen(WhatsNewService.certificates);
    _load();
  }

  Future<void> _load() async {
    final certificates = await CertificateService.earnedCertificates();

    for (final category in QuestionService.categories) {
      _progress[category] = await CertificateService.progressFor(category);
    }

    if (!mounted) return;

    setState(() {
      _certificates = certificates;
      _loading = false;
    });
  }

  Future<void> _open(CertificateInfo info) async {
    final String? name = await resolveCertificateHolderName(context);

    if (name == null || !mounted) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CertificateDetailScreen(info: info, holderName: name),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final int total = QuestionService.categories.length;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          '🎓 ${AppLocalizations.of(context)?.certificates ?? 'Certificates'}',
        ),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 700),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                    children: [
                      Card(
                        color: colors.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppLocalizations.of(
                                      context,
                                    )?.certificateEarnedSummary(
                                      _certificates.length,
                                      total,
                                    ) ??
                                    '${_certificates.length} of $total certificates earned',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                AppLocalizations.of(
                                      context,
                                    )?.certificateUnlockRule(
                                      CertificateService.minimumPassingPercent,
                                      CertificateService.setsRequired,
                                    ) ??
                                    'Score at least '
                                        '${CertificateService.minimumPassingPercent}% '
                                        'in each of all ${CertificateService.setsRequired} '
                                        'sets to earn a certificate.',
                                style: TextStyle(
                                  color: colors.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final category in QuestionService.categories)
                        _categoryTile(category),
                    ],
                  ),
                ),
              ),
            ),
    );
  }

  Widget _categoryTile(String category) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    final sets = _progress[category] ?? {};
    final CertificateInfo? info = _certificates[category];
    final int done = sets.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    category,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '$done / ${CertificateService.setsRequired}',
                  style: TextStyle(color: colors.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (int set = 1; set <= CertificateService.setsRequired; set++)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: Icon(
                      sets.containsKey(set)
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                      size: 18,
                      color: sets.containsKey(set)
                          ? Colors.green
                          : colors.onSurfaceVariant,
                    ),
                    label: Text(
                      '${AppLocalizations.of(context)?.set ?? 'Set'} $set',
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (info != null)
              FilledButton.icon(
                onPressed: () => _open(info),
                icon: const Icon(Icons.workspace_premium),
                label: Text(
                  AppLocalizations.of(context)?.certificateView ??
                      'View certificate',
                ),
              )
            else
              Text(
                (CertificateService.setsRequired - done) == 1
                    ? (AppLocalizations.of(
                            context,
                          )?.certificateOneMoreSetToUnlock ??
                          '1 more set to unlock')
                    : (AppLocalizations.of(
                            context,
                          )?.certificateMoreSetsToUnlock(
                            CertificateService.setsRequired - done,
                          ) ??
                          '${CertificateService.setsRequired - done} more sets to unlock'),
                style: TextStyle(color: colors.onSurfaceVariant),
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================
// CERTIFICATE PREVIEW + DOWNLOAD
// ============================================================

class CertificateDetailScreen extends StatefulWidget {
  final CertificateInfo info;
  final String holderName;

  const CertificateDetailScreen({
    super.key,
    required this.info,
    required this.holderName,
  });

  @override
  State<CertificateDetailScreen> createState() =>
      _CertificateDetailScreenState();
}

enum _CertificateAction { download, share }

class _CertificateDetailScreenState extends State<CertificateDetailScreen> {
  final GlobalKey _captureKey = GlobalKey();

  late final String _name = widget.holderName;
  _CertificateAction? _action;
  bool get _busy => _action != null;

  String get _filename =>
      '${widget.info.category.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_')}'
      '_Course_Completion_Certificate';

  String _shareMessage(BuildContext context) =>
      AppLocalizations.of(context)?.certificateShareText(
        CertificateService.setsRequired,
        widget.info.category,
        widget.info.averagePercent,
        ReferralService.playStoreUrl,
      ) ??
      'I completed all ${CertificateService.setsRequired} '
          '${widget.info.category} quiz sets on DevOps Quiz with a '
          '${widget.info.averagePercent}% average and earned my '
          'Course Completion Certificate!\n\n'
          'Building my skills, one challenge at a time. '
          'Keep learning and keep growing!\n\n'
          'Start your own learning journey: ${ReferralService.playStoreUrl}\n\n'
          '#DevOps #ContinuousLearning #LearningJourney';

  Future<Uint8List> _capturePng() async {
    await WidgetsBinding.instance.endOfFrame;
    final boundary = _captureKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) {
      throw StateError('Certificate preview is not available');
    }
    final ui.Image image = await boundary.toImage(pixelRatio: 3);
    try {
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      if (data == null) throw StateError('Unable to render certificate');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  Future<void> _download() async {
    if (_busy) return;
    setState(() => _action = _CertificateAction.download);
    try {
      final bytes = await _capturePng();
      final pdf = pw.Document();
      final picture = pw.MemoryImage(bytes);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4.landscape,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(picture, fit: pw.BoxFit.fill),
        ),
      );

      final pdfBytes = await pdf.save();
      if (!mounted) return;
      final savedPath = await FileSaver.instance.saveAs(
        name: _filename,
        bytes: pdfBytes,
        fileExtension: 'pdf',
        mimeType: MimeType.pdf,
      );
      if (savedPath == null || !mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(
                  context,
                )?.certificateSavedAs('$_filename.pdf') ??
                'Certificate saved as $_filename.pdf',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppLocalizations.of(context)?.certificateUnableCreatePDF('$e') ??
                'Unable to create PDF: $e',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _action = null);
    }
  }

  Future<void> _share(BuildContext buttonContext) async {
    if (_busy) return;
    setState(() => _action = _CertificateAction.share);
    try {
      final bytes = await _capturePng();
      if (!mounted || !buttonContext.mounted) return;
      final box = buttonContext.findRenderObject();
      if (box is! RenderBox || !box.hasSize) {
        throw StateError('Share button is not available');
      }
      final l10n = AppLocalizations.of(context);
      final result = await SharePlus.instance.share(
        ShareParams(
          title:
              l10n?.certificateShareTitle(widget.info.category) ??
              '${widget.info.category} - DevOps Quiz certificate',
          subject:
              l10n?.certificateShareSubject(widget.info.category) ??
              'My ${widget.info.category} learning milestone',
          text: _shareMessage(context),
          files: [XFile.fromData(bytes, mimeType: 'image/png')],
          fileNameOverrides: ['$_filename.png'],
          sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
          downloadFallbackEnabled: false,
        ),
      );
      if (!mounted) return;
      if (result.status == ShareResultStatus.unavailable) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.certificateShareUnavailable ??
                  'Sharing could not be confirmed. You can use Download PDF to save the certificate.',
            ),
          ),
        );
      }
    } catch (error, stack) {
      debugPrint('Certificate sharing failed: $error\n$stack');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)?.certificateShareFailed ??
                  'Unable to share the certificate. Please try again or use Download PDF.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _action = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${widget.info.category} - ${AppLocalizations.of(context)?.certificateCourseCompletionTitle ?? 'Course Completion Certificate'}',
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: Column(
                children: [
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: FittedBox(
                      child: RepaintBoundary(
                        key: _captureKey,
                        child: CertificateView(
                          info: widget.info,
                          holderName: _name,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    alignment: WrapAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : _download,
                        icon: _action == _CertificateAction.download
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.download_rounded),
                        label: Text(
                          AppLocalizations.of(
                                context,
                              )?.certificateDownloadPDF ??
                              'Download PDF',
                        ),
                      ),
                      Builder(
                        builder: (buttonContext) => FilledButton.tonalIcon(
                          key: const ValueKey('certificate-share'),
                          onPressed: _busy ? null : () => _share(buttonContext),
                          icon: _action == _CertificateAction.share
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.share_rounded),
                          label: Text(
                            AppLocalizations.of(context)?.certificateShare ??
                                'Share certificate',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
