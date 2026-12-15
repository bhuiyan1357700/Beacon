import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/shelter_repository.dart';
import '../models/disaster_type.dart';
import '../models/shelter.dart';
import '../mono/mono_theme.dart';
import '../mono/mono_widgets.dart';
import '../services/trial_tour.dart';
import '../widgets/trial_coach.dart';
import 'home_screen.dart';
import 'send_safe_screen.dart';
import 'trial.dart';

/// 到着（Beacon Mono）：大きな「着きました」と避難所の名前。
class ArrivalScreen extends StatelessWidget {
  const ArrivalScreen({super.key, required this.shelter, this.disasterType});

  final Shelter shelter;
  final DisasterType? disasterType;

  @override
  Widget build(BuildContext context) {
    final supported = [
      for (final type in DisasterType.displayOrder)
        if (shelter.supports(type) &&
            ShelterRepository.typeNoteFor(type, shelter) == null)
          type.shortLabel,
    ].join('・');
    final type = disasterType;
    final caution = type != null && shelter.needsCautionFor(type)
        ? (shelter.note.isEmpty
              ? '${type.shortLabel}のときは注意して利用してください'
              : shelter.note)
        : null;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: Mono.emergencyTheme,
        child: Scaffold(
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Mono.side, 24, Mono.side, 24),
              children: [
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: _c.ink,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.check, color: _c.onInk, size: 28),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                const TrialCoach(step: TrialStep.arrive),
                const SizedBox(height: 8),
                Text(
                  '避難所に\n着きました',
                  style: Mono.text(60, weight: 500, height: 1.05),
                ),
                const SizedBox(height: 16),
                Text(
                  '係の人の指示に従ってください。落ち着いたら、家族に無事を知らせましょう。',
                  style: Mono.text(16, color: _c.sub, height: 1.6),
                ),
                const SizedBox(height: 28),
                MonoCard(
                  dark: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('到着した避難所', style: Mono.text(12, color: _c.onInkSub)),
                      const SizedBox(height: 4),
                      Text(
                        shelter.name,
                        style: Mono.text(26, weight: 500, color: _c.onInk),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${shelter.address}\n$supportedに対応',
                        style: Mono.text(13, color: _c.onInkSub, height: 1.5),
                      ),
                    ],
                  ),
                ),
                if (caution != null) ...[
                  const SizedBox(height: 12),
                  MonoNote(caution, icon: Icons.warning_amber_rounded),
                ],
                const SizedBox(height: 12),
                MonoCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SendSafeScreen(
                        shelter: shelter,
                        practice: TrialTour.instance.active,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.favorite_rounded, color: _c.ink),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          '家族に「無事です」を送る',
                          style: Mono.text(16, weight: 600, color: _c.ink),
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: _c.ink),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                Material(
                  color: _c.ink,
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    // 体験中は、体験を終える（終わりの画面へ）
                    onTap: () => TrialTour.instance.active
                        ? finishTrialTour(context)
                        : Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute<void>(
                              builder: (_) => const HomeScreen(),
                            ),
                            (_) => false,
                          ),
                    child: SizedBox(
                      height: 60,
                      child: Center(
                        child: Text(
                          TrialTour.instance.active ? '体験を終える' : 'ホームに戻る',
                          style: Mono.text(18, weight: 600, color: _c.onInk),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 緊急モードの色（この画面はいつも緊急モードの暗いテーマ）
const _c = MonoColors.dark;
