import 'package:flutter/material.dart';

import '../models/disaster_type.dart';
import 'services.dart';

/// ガイドつきの体験（練習）の、いまの段階
enum TrialStep {
  /// ① 警報の画面
  alert(
    '警報が出たら、この画面になります。いちばん近い避難所と、そこまでの道が出ます。'
    '下の「ここまで案内する」を押してみましょう',
  ),

  /// ② 道案内
  navigate(
    '曲がる所を、大きな数字と矢印と声で知らせます。'
    '体験では、自動で歩きます。着くまで見ていてください',
  ),

  /// ③ 到着
  arrive(
    '着いたら、家族に無事を知らせましょう。'
    '「家族に「無事です」を送る」を押してみてください（体験では送りません）',
  ),

  /// ④ 「無事です」を送る
  safe(
    'いる場所と様子を入れた文が、自動で作られます。'
    '体験では、送るボタンを押しても実際には送りません。'
    '終わったら、上の「体験を終える」を押してください',
  );

  const TrialStep(this.tip);

  /// その画面で出す説明
  final String tip;

  /// 「体験 1/4」の数
  int get number => index + 1;
}

/// ガイドつきの体験（先生方のご意見：本番の前に、気軽に試せるように）。
///
/// 位置情報の許可が無くても、三宮駅付近のデモで、警報 → 道案内 → 到着 → 「無事です」
/// の流れを、各画面の説明（[TrialStep.tip]）を読みながら通しで練習できる。
///
/// 体験のあいだだけ：
/// - 現在地はデモ（三宮駅付近）。道案内は自動で歩く
/// - 「無事です」の SMS・電話・共有は、実際には開かない
/// 終わる（やめる）と、元に戻す。
class TrialTour extends ChangeNotifier {
  TrialTour._();

  static final instance = TrialTour._();

  /// 体験の道案内で、自動で歩く速さ（何倍速か）
  static double walkSpeedup = 8;

  bool _active = false;
  TrialStep _step = TrialStep.alert;
  Route<Object?>? _origin;
  LocationService? _savedLocation;
  MessageService? _savedMessages;
  double? _savedSpeedup;

  /// 体験中か
  bool get active => _active;

  /// いまの段階
  TrialStep get step => _step;

  /// 体験を始める：[context] の画面から、地震の警報の画面を開く。
  /// [alertScreen] は警報の画面（画面どうしが互いを読み込まないよう、外から渡す）。
  void start(
    BuildContext context, {
    required Widget Function(DisasterType type) alertScreen,
  }) => startFrom(
    Navigator.of(context),
    ModalRoute.of(context),
    alertScreen: alertScreen,
  );

  /// [origin] の画面から始めたことにして、体験を始める（「もう一度体験する」用）
  void startFrom(
    NavigatorState navigator,
    Route<Object?>? origin, {
    required Widget Function(DisasterType type) alertScreen,
  }) {
    if (_active) return;
    _origin = origin;
    _savedLocation = Services.location;
    _savedMessages = Services.messages;
    _savedSpeedup = Services.simulatedWalkSpeedup;
    Services.location = FakeLocationService();
    Services.messages = RecordingMessageService();
    Services.simulatedWalkSpeedup = walkSpeedup;
    _active = true;
    _step = TrialStep.alert;
    notifyListeners();
    navigator
        .push(
          MaterialPageRoute<void>(
            builder: (_) => alertScreen(DisasterType.earthquake),
          ),
        )
        // 警報の画面が閉じられたら（戻る・やめる・終える）、元に戻す
        .then((_) => _restore());
  }

  /// その画面に来た（段階を進める。戻ることはない）
  void reached(TrialStep step) {
    if (!_active || step.index <= _step.index) return;
    _step = step;
    notifyListeners();
  }

  /// 体験をやめる・終える：始めた画面まで戻る。
  /// [then] があれば、戻ったあとに開く（終わりの画面など。始めた画面を渡す）。
  void leave(
    BuildContext context, {
    Widget Function(NavigatorState navigator, Route<Object?>? origin)? then,
  }) {
    final origin = _origin;
    final navigator = Navigator.of(context);
    _restore();
    if (origin != null && origin.isActive) {
      navigator.popUntil((route) => route == origin);
    } else {
      navigator.popUntil((route) => route.isFirst);
    }
    if (then != null) {
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => then(navigator, origin)),
      );
    }
  }

  void _restore() {
    if (!_active) return;
    Services.location = _savedLocation ?? Services.location;
    Services.messages = _savedMessages ?? Services.messages;
    Services.simulatedWalkSpeedup = _savedSpeedup;
    _active = false;
    _origin = null;
    notifyListeners();
  }

  /// テスト用：体験していない状態に戻す
  @visibleForTesting
  void reset() => _restore();
}
