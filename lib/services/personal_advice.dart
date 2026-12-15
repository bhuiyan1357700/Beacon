import '../data/user_profile.dart';
import '../models/evacuation_route.dart';

/// 持ち物の1つ
class PackItem {
  const PackItem(this.name, {this.reason});

  final String name;

  /// なぜ入っているか（その人に合わせて足したものだけ。例：「妊娠中」）
  final String? reason;
}

/// 使う人（UserProfile）に合わせた、避難のアドバイス。
///
/// 内容は、内閣府・消防庁・環境省（ペットの同行避難）などの防災の手引きで
/// よく言われていることを、短くまとめたもの。性別は持ち物だけに使う。
class PersonalAdvice {
  const PersonalAdvice(this.profile);

  final UserProfile profile;

  /// ふつうより時間がかかるので、早めに避難したほうがよい人か
  /// （警戒レベル3「高齢者等避難」で避難を始める人）
  bool get leaveEarly =>
      profile.age == AgeGroup.senior ||
      profile.has(Need.mobility) ||
      profile.has(Need.pregnant) ||
      profile.has(Need.infant);

  /// 歩く速さ（メートル/秒）。「徒歩◯分」の計算に使う
  double get walkingSpeed {
    if (profile.has(Need.mobility)) return 0.6;
    if (profile.age == AgeGroup.senior ||
        profile.has(Need.pregnant) ||
        profile.has(Need.infant)) {
      return 0.8;
    }
    return evacuationWalkingSpeed;
  }

  /// 案内を、振動でも知らせるか（耳が聞こえにくい人）
  bool get vibrateGuidance => profile.has(Need.hearing);

  /// 警報の画面に出す「あなたへ」の注意
  List<String> get alertNotes => [
    if (leaveEarly) '移動に時間がかかるため、警戒レベル3「高齢者等避難」が出たら、すぐに避難を始めてください。',
    if (profile.age == AgeGroup.senior || profile.has(Need.mobility))
      '無理をせず、近くの人に「手伝ってください」と声をかけてください。',
    if (profile.has(Need.mobility)) '地震のあとは、エレベーターを使わないでください。',
    if (profile.has(Need.pregnant)) 'お腹を守り、急がずに移動してください。母子手帳を持って出てください。',
    if (profile.has(Need.infant)) '抱っこひもを使うと、両手が空いて安全です。',
    if (profile.has(Need.pet))
      'ペットはリードやケージに入れて、一緒に避難してください（同行避難）。避難所では決められた場所で過ごします。',
    if (profile.has(Need.hearing))
      '道案内は、振動と画面の文字でも知らせます。周りの人に、耳が聞こえにくいことを伝えてください。',
    if (profile.age == AgeGroup.child)
      '近くにいる大人と一緒に避難してください。ひとりのときは、避難所の係の人に名前を伝えてください。',
  ];

  /// だれにでも必要な持ち物
  static const basics = [
    PackItem('水（1人1日3リットルが目安）'),
    PackItem('食べ物（すぐ食べられるもの）'),
    PackItem('懐中電灯・ラジオ'),
    PackItem('スマートフォンの充電器・モバイルバッテリー'),
    PackItem('現金（小銭も）'),
    PackItem('身分証・保険証のコピー'),
    PackItem('マスク・ウェットティッシュ'),
    PackItem('タオル・着替え'),
  ];

  /// その人に合わせた持ち物（[basics] に足すもの）
  List<PackItem> get extraItems => [
    if (profile.gender == Gender.female) ...const [
      PackItem('生理用品', reason: '女性'),
      PackItem('防犯ブザー', reason: '女性'),
    ],
    if (profile.has(Need.pregnant)) ...const [
      PackItem('母子手帳', reason: '妊娠中'),
      PackItem('産院の連絡先', reason: '妊娠中'),
    ],
    if (profile.has(Need.infant)) ...const [
      PackItem('ミルク・哺乳びん', reason: '乳幼児と一緒'),
      PackItem('おむつ・おしりふき', reason: '乳幼児と一緒'),
      PackItem('抱っこひも', reason: '乳幼児と一緒'),
    ],
    if (profile.has(Need.pet)) ...const [
      PackItem('ペットの食べ物と水（5日分以上）', reason: 'ペットと一緒'),
      PackItem('リード・ケージ', reason: 'ペットと一緒'),
      PackItem('ワクチンの記録', reason: 'ペットと一緒'),
    ],
    if (profile.age == AgeGroup.senior) ...const [
      PackItem('めがね・入れ歯', reason: '65歳以上'),
    ],
    if (profile.has(Need.medicine) || profile.age == AgeGroup.senior)
      PackItem(
        'いつもの薬（数日分）とお薬手帳',
        reason: profile.has(Need.medicine) ? '毎日飲む薬がある' : '65歳以上',
      ),
    if (profile.has(Need.mobility)) ...const [
      PackItem('車いすの予備の電池・修理道具', reason: '車いす・つえ'),
      PackItem('手伝ってくれる人の連絡先', reason: '車いす・つえ'),
    ],
    if (profile.has(Need.hearing)) ...const [
      PackItem('筆談用のメモとペン', reason: '耳が聞こえにくい'),
      PackItem('補聴器の予備の電池', reason: '耳が聞こえにくい'),
    ],
    if (profile.age == AgeGroup.child) ...const [
      PackItem('家族の連絡先を書いたカード', reason: '15歳以下'),
    ],
  ];
}
