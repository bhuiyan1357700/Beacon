// 「あなたについて」と、その人に合わせたアドバイスのテスト
// （先生方のご意見：年齢や性別に合わせて、やることと持ち物を伝える）。

import 'package:beacon/data/app_settings.dart';
import 'package:beacon/data/sample_shelters.dart';
import 'package:beacon/data/settings_store.dart';
import 'package:beacon/data/user_profile.dart';
import 'package:beacon/models/disaster_type.dart';
import 'package:beacon/screens/emergency_screen.dart';
import 'package:beacon/screens/prep_screen.dart';
import 'package:beacon/screens/profile_screen.dart';
import 'package:beacon/services/personal_advice.dart';
import 'package:beacon/services/services.dart';
import 'package:beacon/services/shelter_finder.dart';
import 'package:flutter_test/flutter_test.dart';

import 'screens/test_helpers.dart';

void main() {
  final profile = UserProfile.instance;
  setUp(profile.clear);
  tearDown(() {
    profile.clear();
    walkingSpeed = evacuationWalkingSpeed;
    Services.useFakes();
  });

  group('アドバイス', () {
    test('何も答えていなければ、ふつうの案内', () {
      final advice = PersonalAdvice(profile);
      expect(advice.leaveEarly, isFalse);
      expect(advice.walkingSpeed, evacuationWalkingSpeed);
      expect(advice.alertNotes, isEmpty);
      expect(advice.extraItems, isEmpty);
      expect(PersonalAdvice.basics, isNotEmpty);
    });

    test('65歳以上：早めの避難・ゆっくりの歩く速さ・めがねや薬', () {
      profile.age = AgeGroup.senior;
      final advice = PersonalAdvice(profile);
      expect(advice.leaveEarly, isTrue);
      expect(advice.walkingSpeed, lessThan(evacuationWalkingSpeed));
      expect(advice.alertNotes.first, contains('高齢者等避難'));
      expect(
        advice.extraItems.map((i) => i.name),
        containsAll(['めがね・入れ歯', 'いつもの薬（数日分）とお薬手帳']),
      );
    });

    test('性別は持ち物だけを変える（早めの避難や歩く速さは変えない）', () {
      profile.gender = Gender.female;
      final advice = PersonalAdvice(profile);
      expect(advice.extraItems.map((i) => i.name), contains('生理用品'));
      expect(advice.leaveEarly, isFalse);
      expect(advice.walkingSpeed, evacuationWalkingSpeed);
      expect(advice.alertNotes, isEmpty);

      profile.gender = Gender.male;
      expect(PersonalAdvice(profile).extraItems, isEmpty);
    });

    test('車いす・ペット・耳が聞こえにくい・乳幼児', () {
      profile
        ..toggle(Need.mobility)
        ..toggle(Need.pet)
        ..toggle(Need.hearing)
        ..toggle(Need.infant);
      final advice = PersonalAdvice(profile);
      expect(advice.walkingSpeed, 0.6);
      expect(advice.vibrateGuidance, isTrue);
      expect(advice.alertNotes.join(), contains('エレベーター'));
      expect(advice.alertNotes.join(), contains('同行避難'));
      expect(advice.alertNotes.join(), contains('振動'));
      final items = advice.extraItems.map((i) => i.name);
      expect(items, containsAll(['リード・ケージ', 'おむつ・おしりふき', '筆談用のメモとペン']));
      // 理由も付いている
      expect(
        advice.extraItems.firstWhere((i) => i.name == 'リード・ケージ').reason,
        'ペットと一緒',
      );
    });

    test('ゆっくり歩く人は「徒歩◯分」が長くなる', () {
      final normal = formatWalkTime(600);
      profile.toggle(Need.mobility);
      walkingSpeed = PersonalAdvice(profile).walkingSpeed;
      expect(normal, '徒歩10分');
      expect(formatWalkTime(600), '徒歩17分');
    });
  });

  test('答えは端末に覚えて、次の起動で戻る', () async {
    final storage = MemorySettingsStorage();
    final store = SettingsStore(storage);
    await store.attach(settings: AppSettings.instance, profile: profile);
    profile
      ..age = AgeGroup.senior
      ..gender = Gender.female
      ..toggle(Need.pet);
    await store.flushed;

    profile.clear();
    await SettingsStore(storage)
        .attach(settings: AppSettings.instance, profile: profile);
    expect(profile.age, AgeGroup.senior);
    expect(profile.gender, Gender.female);
    expect(profile.needs, {Need.pet});
  });

  group('画面', () {
    testWidgets('「あなたについて」で選ぶと、持ち物に足される', (tester) async {
      await pumpScreen(tester, const ProfileScreen());
      expect(find.textContaining('外には送りません'), findsOneWidget);
      await tester.tap(find.text('65歳以上'));
      await tester.tap(find.text('ペットと一緒'));
      await tester.pump();
      expect(profile.age, AgeGroup.senior);
      expect(profile.has(Need.pet), isTrue);

      // もう一度押すと、答えない
      await tester.tap(find.text('65歳以上'));
      await tester.pump();
      expect(profile.age, isNull);

      await tester.scrollUntilVisible(find.text('あなたの持ち物を見る'), 200);
      await tester.tap(find.text('あなたの持ち物を見る'));
      await tester.pumpAndSettle();
      expect(find.byType(PrepScreen), findsOneWidget);
      expect(find.text('リード・ケージ'), findsOneWidget);
      expect(find.text('ペットと一緒のため'), findsWidgets);
    });

    testWidgets('警報の画面に「あなたへ」の注意が出る', (tester) async {
      profile.age = AgeGroup.senior;
      await pumpScreen(
        tester,
        const EmergencyScreen(disasterType: DisasterType.earthquake),
      );
      expect(find.textContaining('高齢者等避難'), findsOneWidget);
    });

    testWidgets('答えていなければ、警報の画面に注意は出ない', (tester) async {
      await pumpScreen(
        tester,
        const EmergencyScreen(disasterType: DisasterType.earthquake),
      );
      expect(find.textContaining('高齢者等避難'), findsNothing);
      expect(sampleShelters, isNotEmpty);
    });
  });
}
