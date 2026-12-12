import 'app_contact.dart';

import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

class ReportQuestionPayload {
  const ReportQuestionPayload({
    required this.questionId,
    required this.questionText,
    required this.category,
    required this.language,
    required this.reportCategory,
  });

  final String questionId;
  final String questionText;
  final String category;
  final String language;
  final String reportCategory;

  static const recipient = supportEmail;
  String get subject => 'DevOps Quiz: question report [$questionId]';
  String get body => 'Question: $questionText\nID: $questionId\nCategory: $category\nLanguage: $language\nReason: ${reportCategory.replaceAll('_', ' ')}';
  Uri get emailDraft => Uri(scheme: 'mailto', path: recipient, query: 'subject=${Uri.encodeComponent(subject)}&body=${Uri.encodeComponent(body)}');

  Map<String, dynamic> toMap() => {
    'questionId': questionId,
    'questionText': questionText,
    'category': category,
    'language': language,
    'reportCategory': reportCategory,
  };
}

class ReportQuestionService {
  const ReportQuestionService({this.endpoint = const String.fromEnvironment('QUESTION_REPORT_URL'), this.client});

  final String endpoint;
  final http.Client? client;

  ReportQuestionPayload buildPayload({
    required String? questionId,
    required String questionText,
    required String category,
    required Locale locale,
    required String reportCategory,
  }) {
    final id = questionId?.trim();
    final text = questionText.trim();
    final selectedCategory = category.trim();
    final language = locale.languageCode.trim().toLowerCase();

    if (id == null || id.isEmpty || id.length > 200) {
      throw ArgumentError('A valid question identity is required.');
    }
    if (text.isEmpty || text.length > 3000) {
      throw ArgumentError('Question text is required.');
    }
    if (selectedCategory.isEmpty || selectedCategory.length > 100) {
      throw ArgumentError('A question category is required.');
    }
    if (!RegExp(r'^([a-z]{2,8})(-[a-z0-9]{2,8})?$').hasMatch(language)) {
      throw ArgumentError('A valid language is required.');
    }
    const validCategories = {
      'inaccurate_answer',
      'unclear_question',
      'incorrect_options',
      'other',
    };
    if (!validCategories.contains(reportCategory)) {
      throw ArgumentError('A valid report category is required.');
    }

    return ReportQuestionPayload(
      questionId: id,
      questionText: text,
      category: selectedCategory,
      language: language,
      reportCategory: reportCategory,
    );
  }

  Future<bool> submit(ReportQuestionPayload payload) async {
    final uri = Uri.tryParse(endpoint);
    if (uri == null || uri.scheme != 'https' || uri.host != 'script.google.com' || !RegExp(r'^/macros/s/[\w-]+/exec$').hasMatch(uri.path)) {
      throw StateError('Question report deployment is not configured');
    }
    final transport = client ?? http.Client();
    try {
      var response = await transport.post(uri, headers: {'Content-Type': 'text/plain;charset=UTF-8'}, body: utf8.encode(jsonEncode(payload.toMap()))).timeout(const Duration(seconds: 25));
      if (response.statusCode == 302 || response.statusCode == 303) {
        final target = Uri.tryParse(response.headers['location'] ?? '');
        if (target == null || target.scheme != 'https' || target.host != 'script.googleusercontent.com') {
          throw StateError('Unexpected report redirect');
        }
        response = await transport.get(target).timeout(const Duration(seconds: 15));
      }
      if (response.statusCode != 200 || jsonDecode(response.body)['accepted'] != true) {
        throw StateError('Question report not accepted');
      }
      return true;
    } finally {
      if (client == null) transport.close();
    }
  }
}
