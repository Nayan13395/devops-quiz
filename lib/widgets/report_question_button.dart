import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_localizations.dart';
import '../models/question.dart';
import '../services/report_question_service.dart';

class ReportQuestionButton extends StatefulWidget {
  const ReportQuestionButton({
    super.key,
    required this.question,
    required this.category,
  });

  final Question question;
  final String category;

  @override
  State<ReportQuestionButton> createState() => _ReportQuestionButtonState();
}

class _ReportQuestionButtonState extends State<ReportQuestionButton> {
  bool _busy = false;

  Future<void> _submit(String reportCategory) async {
    if (_busy) return;
    setState(() => _busy = true);

    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context);
    final questionCategory = widget.question.category.trim().isNotEmpty
        ? widget.question.category
        : widget.category;

    try {
      final payload = ReportQuestionService().buildPayload(
        questionId: widget.question.id,
        questionText: widget.question.question,
        category: questionCategory,
        locale: locale,
        reportCategory: reportCategory,
      );
      try {
        await ReportQuestionService().submit(payload);
      } catch (_) {
        if (!mounted) return;
        setState(() => _busy = false);
        await _offerEmail(payload);
        return;
      }
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.reportQuestionSubmitted)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n.reportQuestionError)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _offerEmail(ReportQuestionPayload payload) {
    var mailUnavailable = false;
    return showDialog<void>(context: context, builder: (dialogContext) => StatefulBuilder(
      builder: (context, update) => AlertDialog(
        scrollable: true,
        title: const Text('Send report by email'),
        content: SelectableText('${mailUnavailable ? 'No email app opened. Copy the report and send it manually.' : 'Automatic submission was not confirmed. You can send this report from your email app.'}\n\nTo: ${ReportQuestionPayload.recipient}\n\n${payload.body}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          TextButton(onPressed: () async {
            await Clipboard.setData(ClipboardData(text: 'To: ${ReportQuestionPayload.recipient}\n${payload.subject}\n\n${payload.body}'));
            if (dialogContext.mounted) Navigator.pop(dialogContext);
          }, child: const Text('Copy report')),
          if (!mailUnavailable) FilledButton(onPressed: () async {
            var opened = false;
            try { opened = await launchUrl(payload.emailDraft, mode: LaunchMode.externalApplication); } catch (_) {}
            if (!dialogContext.mounted) return;
            if (opened) {
              Navigator.pop(dialogContext);
            } else {
              update(() => mailUnavailable = true);
            }
          }, child: const Text('Open email draft')),
        ],
      ),
    ));
  }

  Future<void> _openReportDialog() async {
    final l10n = AppLocalizations.of(context)!;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                l10n.reportQuestion,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(l10n.reportInaccurateAnswer),
              onTap: () => Navigator.of(sheetContext).pop('inaccurate_answer'),
            ),
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: Text(l10n.reportUnclearQuestion),
              onTap: () => Navigator.of(sheetContext).pop('unclear_question'),
            ),
            ListTile(
              leading: const Icon(Icons.list_alt),
              title: Text(l10n.reportIncorrectOptions),
              onTap: () => Navigator.of(sheetContext).pop('incorrect_options'),
            ),
            ListTile(
              leading: const Icon(Icons.report_outlined),
              title: Text(l10n.reportOther),
              onTap: () => Navigator.of(sheetContext).pop('other'),
            ),
          ],
        ),
      ),
    );
    if (choice != null) await _submit(choice);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return TextButton.icon(
      onPressed: _busy ? null : _openReportDialog,
      icon: _busy
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.report_problem_outlined),
      label: Text(l10n.reportQuestion),
    );
  }
}
