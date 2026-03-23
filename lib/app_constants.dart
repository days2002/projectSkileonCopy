class SkillOption {
  final int id;
  final String name;

  const SkillOption(this.id, this.name);
}

class AppConstants {
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;

  static const double spacingSmall = 12.0;
  static const double spacingMedium = 16.0;
  static const double spacingLarge = 24.0;

  static const double radiusSmall = 8.0;
  static const double radiusButton = 12.0;

  static const double elevationCard = 2.0;

  static const List<SkillOption> skills = [
    SkillOption(1, 'Mathematics'),
    SkillOption(2, 'Computer Science'),
    SkillOption(3, 'Physics'),
    SkillOption(4, 'Chemistry'),
    SkillOption(5, 'Biology'),
    SkillOption(6, 'English/Language Arts'),
    SkillOption(7, 'History'),
    SkillOption(8, 'Economics'),
    SkillOption(9, 'Psychology'),
    SkillOption(10, 'Engineering'),
  ];
}
