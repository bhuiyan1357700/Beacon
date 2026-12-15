import 'package:flutter/foundation.dart';

/// 年齢の範囲
enum AgeGroup {
  child('15歳以下'),
  adult('16〜64歳'),
  senior('65歳以上');

  const AgeGroup(this.label);

  final String label;
}

/// 性別（持ち物のリストだけに使う。避難所やルートは変えない）
enum Gender {
  female('女性'),
  male('男性'),
  other('答えない・その他');

  const Gender(this.label);

  final String label;
}

/// 避難のときに気をつけること（いくつでも選べる）
enum Need {
  mobility('車いす・つえを使う'),
  pregnant('妊娠中'),
  infant('乳幼児と一緒'),
  pet('ペットと一緒'),
  hearing('耳が聞こえにくい'),
  medicine('毎日飲む薬がある');

  const Need(this.label);

  final String label;
}

/// 使う人について（先生方のご意見：年齢や性別に合わせて、やることを伝える）。
///
/// すべて答えなくてよい（null・空なら、ふつうの案内）。
/// この端末の中だけに保存し（SettingsStore）、外には送らない。
/// 使いみち（PersonalAdvice）：早めの避難の呼びかけ・歩く時間・持ち物・案内の伝え方。
class UserProfile extends ChangeNotifier {
  UserProfile._();

  static final instance = UserProfile._();

  AgeGroup? _age;
  Gender? _gender;
  Set<Need> _needs = const {};

  AgeGroup? get age => _age;
  Gender? get gender => _gender;
  Set<Need> get needs => _needs;

  /// 何か答えているか
  bool get isSet => _age != null || _gender != null || _needs.isNotEmpty;

  set age(AgeGroup? value) => _set(() => _age = value);
  set gender(Gender? value) => _set(() => _gender = value);

  bool has(Need need) => _needs.contains(need);

  void toggle(Need need) => _set(
    () => _needs = has(need) ? ({..._needs}..remove(need)) : {..._needs, need},
  );

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// 覚えていた答えを戻す
  void restore({AgeGroup? age, Gender? gender, Set<Need>? needs}) => _set(() {
    _age = age ?? _age;
    _gender = gender ?? _gender;
    _needs = needs ?? _needs;
  });

  /// 答えを全部消す（設定の「消す」・テスト用）
  void clear() => _set(() {
    _age = null;
    _gender = null;
    _needs = const {};
  });
}
