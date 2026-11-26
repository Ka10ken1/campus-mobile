import 'package:flutter/material.dart';

import '../../../core/theme.dart';
import '../data/models.dart';

extension ReactionLook on ReactionType {
  String get label => switch (this) {
        ReactionType.like => 'Like',
        ReactionType.love => 'Love',
        ReactionType.laugh => 'Haha',
        ReactionType.wow => 'Wow',
        ReactionType.sad => 'Sad',
        ReactionType.thanks => 'Thanks',
      };

  IconData get icon => switch (this) {
        ReactionType.like => Icons.thumb_up_rounded,
        ReactionType.love => Icons.favorite_rounded,
        ReactionType.laugh => Icons.sentiment_very_satisfied_rounded,
        ReactionType.wow => Icons.auto_awesome_rounded,
        ReactionType.sad => Icons.sentiment_dissatisfied_rounded,
        ReactionType.thanks => Icons.volunteer_activism_rounded,
      };

  Color get color => switch (this) {
        ReactionType.like => AppColors.iris,
        ReactionType.love => AppColors.coral,
        ReactionType.laugh => const Color(0xFFD99A00),
        ReactionType.wow => AppColors.mint,
        ReactionType.sad => const Color(0xFF5B6B8C),
        ReactionType.thanks => AppColors.irisDeep,
      };
}

class ReactionIcon extends StatelessWidget {
  const ReactionIcon(this.reaction, {super.key, this.size = 18});

  final ReactionType reaction;
  final double size;

  @override
  Widget build(BuildContext context) => Icon(reaction.icon, size: size, color: reaction.color);
}
