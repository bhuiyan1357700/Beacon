import 'package:flutter/material.dart';

import '../models/disaster_type.dart';
import '../services/trial_tour.dart';
import 'emergency_screen.dart';
import 'trial_finish_screen.dart';

/// ガイドつきの体験を始める（スタート画面・「体験」から）
void startTrialTour(BuildContext context) =>
    TrialTour.instance.start(context, alertScreen: _alert);

/// 体験を終えて、終わりの画面を出す（最後の段階の「体験を終える」）
void finishTrialTour(BuildContext context) => TrialTour.instance.leave(
  context,
  then: (navigator, origin) => TrialFinishScreen(
    onAgain: () =>
        TrialTour.instance.startFrom(navigator, origin, alertScreen: _alert),
  ),
);

Widget _alert(DisasterType type) =>
    EmergencyScreen(disasterType: type, practice: true);
