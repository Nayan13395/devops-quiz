import 'dart:convert';

import 'package:devops_quiz/services/account_preferences.dart';
import 'package:devops_quiz/services/point_service.dart';
import 'package:devops_quiz/services/saved_data_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('legacy recovery preserves both balances and can only be claimed once', () async {
    SharedPreferences.setMockInitialValues({'total_points': 90, 'saved_quiz_questions': ['old'], 'maze_completed_v1': 18,
      'completed_sets_v1': '{"Git":{"1":90,"2":80}}'});
    var uid = 'original';
    AccountPreferences.currentUid = () => uid;
    addTearDown(() => AccountPreferences.currentUid = null);
    final prefs = await AccountPreferences.getInstance();
    await prefs.setInt('total_points', 10);
    await prefs.setStringList('saved_quiz_questions', ['new']);
    await prefs.setInt('maze_completed_v1', 2);
    await prefs.setString('completed_sets_v1', '{"Git":{"1":85,"3":95}}');
    expect(await prefs.recoverLegacy(uid), isTrue);
    expect(prefs.getInt('total_points'), 100);
    expect(prefs.getInt('maze_completed_v1'), 18);
    expect(jsonDecode(prefs.getString('completed_sets_v1')!), {'Git': {'1': 90, '2': 80, '3': 95}});
    expect(prefs.getStringList('saved_quiz_questions'), containsAll(['new', 'old']));
    expect(await prefs.recoverLegacy(uid), isFalse);
    uid = 'other';
    final other = await AccountPreferences.getInstance();
    expect(await other.recoverLegacy(uid), isFalse);
    expect(other.getInt('total_points'), isNull);
    expect((await SharedPreferences.getInstance()).getInt('total_points'), 90);
  });
  test('profiles isolate guest, legacy and unrelated UIDs; linked providers and reset respect identity', () async {
    SharedPreferences.setMockInitialValues({'total_points': 999});
    String? uid = 'google-user';
    AccountPreferences.currentUid = () => uid;
    addTearDown(() => AccountPreferences.currentUid = null);
    final google = await AccountPreferences.getInstance();
    expect(google.getInt('total_points'), isNull);
    await google.setInt('total_points', 100);
    uid = 'apple-user';
    final apple = await AccountPreferences.getInstance();
    expect(apple.getInt('total_points'), isNull);
    await apple.setInt('total_points', 20);
    uid = null;
    expect((await AccountPreferences.getInstance()).getInt('total_points'), isNull);
    uid = 'google-user';
    expect((await AccountPreferences.getInstance()).getInt('total_points'), 100);
    await apple.clear();
    expect(apple.getInt('total_points'), isNull);
    expect(google.getInt('total_points'), 100);
  });

  test('points and saved questions follow the signed-in UID across switches', () async {
    SharedPreferences.setMockInitialValues({});
    String? uid = 'first';
    AccountPreferences.currentUid = () => uid;
    addTearDown(() => AccountPreferences.currentUid = null);
    await PointService.addLocalPoints(30);
    await SavedDataService.saveQuestion('Docker:1:3', true);
    uid = 'second';
    expect(await PointService.getTotalPoints(), 0);
    expect(await SavedDataService.questionIds(), isEmpty);
    await PointService.addLocalPoints(12);
    uid = null;
    expect(await PointService.getTotalPoints(), 0);
    uid = 'first';
    expect(await PointService.getTotalPoints(), 30);
    expect(await SavedDataService.questionIds(), {'Docker:1:3'});
    final queued = [PointService.addLocalPoints(2), PointService.addLocalPoints(3)];
    uid = 'second';
    await Future.wait(queued);
    expect(await PointService.getTotalPoints(), 12);
    uid = 'first';
    expect(await PointService.getTotalPoints(), 35);
  });
}