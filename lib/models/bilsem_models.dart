import 'package:flutter/material.dart';

enum QuestionCategory {
  pattern,
  matrix,
  oddOneOut,
  numberSeries,
  cubeCounting,
  memory,
}

extension CategoryMeta on QuestionCategory {
  String get title {
    switch (this) {
      case QuestionCategory.pattern:
        return 'Şekil Örüntüsü';
      case QuestionCategory.matrix:
        return 'Matris';
      case QuestionCategory.oddOneOut:
        return 'Farklı Olan';
      case QuestionCategory.numberSeries:
        return 'Sayı Dizileri';
      case QuestionCategory.cubeCounting:
        return 'Küp Sayma';
      case QuestionCategory.memory:
        return 'Görsel Hafıza';
    }
  }

  Color get bgColor {
    switch (this) {
      case QuestionCategory.pattern:
        return const Color(0xFFEEE8FF);
      case QuestionCategory.matrix:
        return const Color(0xFFE3F2FD);
      case QuestionCategory.oddOneOut:
        return const Color(0xFFFCE4EC);
      case QuestionCategory.numberSeries:
        return const Color(0xFFE8F5E9);
      case QuestionCategory.cubeCounting:
        return const Color(0xFFFFF3E0);
      case QuestionCategory.memory:
        return const Color(0xFFE0F7FA);
    }
  }

  Color get accentColor {
    switch (this) {
      case QuestionCategory.pattern:
        return const Color(0xFF7B61FF);
      case QuestionCategory.matrix:
        return const Color(0xFF2D8CFF);
      case QuestionCategory.oddOneOut:
        return const Color(0xFFFF4D8D);
      case QuestionCategory.numberSeries:
        return const Color(0xFF2ECC71);
      case QuestionCategory.cubeCounting:
        return const Color(0xFFFF9F1C);
      case QuestionCategory.memory:
        return const Color(0xFF00B4D8);
    }
  }
}

enum ShapeType { circle, square, triangle, star, arrow, diamond, hexagon }

class VisualItem {
  final ShapeType? shape;
  final Color color;
  final int rotationSteps;
  final bool filled;
  final int count;
  final String? text;
  final bool isMissing;
  final List<List<int>>? cubeGrid; // Küp Sayma için yükseklik matrisi

  const VisualItem({
    this.shape,
    this.color = const Color(0xFF2EC4B6),
    this.rotationSteps = 0,
    this.filled = true,
    this.count = 1,
    this.text,
    this.isMissing = false,
    this.cubeGrid,
  });
  int get _visualRotation {
    switch (shape) {
      case ShapeType.circle:
        return 0;
      case ShapeType.square:
      case ShapeType.hexagon:
        return rotationSteps % 2;
      case ShapeType.diamond:
        return rotationSteps % 4;
      default:
        return rotationSteps % 8;
    }
  }

  String get signature =>
      '${shape?.index}-${color.value}-$_visualRotation-$filled-$count-$text-${cubeGrid?.toString()}';
}

class BilsemQuestion {
  final int id; // 0..999 arası benzersiz ID
  final int grade; // 1, 2, 3
  final QuestionCategory category;
  final String prompt;
  final List<VisualItem> gridItems;
  final int gridColumns;
  final List<VisualItem> options;
  final int correctIndex;
  final String hint;
  final String explanation;
  final bool isMemoryType;

  const BilsemQuestion({
    required this.id,
    required this.grade,
    required this.category,
    required this.prompt,
    required this.gridItems,
    required this.gridColumns,
    required this.options,
    required this.correctIndex,
    required this.hint,
    required this.explanation,
    this.isMemoryType = false,
  });
}
