import 'package:flutter/material.dart';

enum QuestionCategory {
  pattern,
  matrix,
  oddOneOut,
  numberSeries,
  cubeCounting,
  topView,
  balanceScale,
  analogy,
  rotation,
  shadow,
  domino,
  memory,
  cipher,
  symmetry,
  wholePart,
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
      case QuestionCategory.topView:
        return 'Üstten Bakış';
      case QuestionCategory.balanceScale:
        return 'Terazi & Denge';
      case QuestionCategory.analogy:
        return 'Analoji';
      case QuestionCategory.rotation:
        return 'Döndürme';
      case QuestionCategory.shadow:
        return 'Gölge Bulma';
      case QuestionCategory.domino:
        return 'Domino Mantığı';
      case QuestionCategory.memory:
        return 'Görsel Hafıza';
      case QuestionCategory.cipher:
        return 'Şifreleme';
      case QuestionCategory.symmetry:
        return 'Ayna & Simetri';
      case QuestionCategory.wholePart:
        return 'Bütün–Parça';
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
      case QuestionCategory.topView:
        return const Color(0xFFE0F2FE);
      case QuestionCategory.balanceScale:
        return const Color(0xFFFEF3C7);
      case QuestionCategory.analogy:
        return const Color(0xFFF3E8FF);
      case QuestionCategory.rotation:
        return const Color(0xFFCCFBF1);
      case QuestionCategory.shadow:
        return const Color(0xFFF1F5F9);
      case QuestionCategory.domino:
        return const Color(0xFFFFE4E6);
      case QuestionCategory.memory:
        return const Color(0xFFE0F7FA);
      case QuestionCategory.cipher:
        return const Color(0xFFF3E5F5);
      case QuestionCategory.symmetry:
        return const Color(0xFFE8EAF6);
      case QuestionCategory.wholePart:
        return const Color(0xFFFFF8E1);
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
      case QuestionCategory.topView:
        return const Color(0xFF0284C7);
      case QuestionCategory.balanceScale:
        return const Color(0xFFD97706);
      case QuestionCategory.analogy:
        return const Color(0xFF9333EA);
      case QuestionCategory.rotation:
        return const Color(0xFF0D9488);
      case QuestionCategory.shadow:
        return const Color(0xFF334155);
      case QuestionCategory.domino:
        return const Color(0xFFE11D48);
      case QuestionCategory.memory:
        return const Color(0xFF00B4D8);
      case QuestionCategory.cipher:
        return const Color(0xFF9C27B0);
      case QuestionCategory.symmetry:
        return const Color(0xFF3F51B5);
      case QuestionCategory.wholePart:
        return const Color(0xFFE65100);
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
  final bool isMirrorLine;
  final bool flipX;
  final bool isSilhouette;
  final List<List<int>>? cubeGrid;
  final List<List<bool>>? topViewGrid;
  final List<Color>? quadColors;
  final List<int>? dominoDots;
  final List<String>? scaleSides;

  const VisualItem({
    this.shape,
    this.color = const Color(0xFF2EC4B6),
    this.rotationSteps = 0,
    this.filled = true,
    this.count = 1,
    this.text,
    this.isMissing = false,
    this.isMirrorLine = false,
    this.flipX = false,
    this.isSilhouette = false,
    this.cubeGrid,
    this.topViewGrid,
    this.quadColors,
    this.dominoDots,
    this.scaleSides,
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
      '${shape?.index}-${color.value}-$_visualRotation-$filled-$count-$flipX-$isSilhouette-$text-${cubeGrid?.toString()}-${topViewGrid?.toString()}-${quadColors?.map((c) => c.value).join(',')}-${dominoDots?.join(',')}-${scaleSides?.join('|')}';
}

class BilsemQuestion {
  final int id;
  final int grade;
  final QuestionCategory category;
  final int level;
  final String prompt;
  final List<VisualItem> gridItems;
  final int gridColumns;
  final bool isMatrixGrid;
  final List<VisualItem> options;
  final int correctIndex;
  final String hint;
  final String explanation;
  final List<String> solutionSteps;
  final bool isMemoryType;

  const BilsemQuestion({
    required this.id,
    required this.grade,
    required this.category,
    required this.level,
    required this.prompt,
    required this.gridItems,
    required this.gridColumns,
    this.isMatrixGrid = false,
    required this.options,
    required this.correctIndex,
    required this.hint,
    required this.explanation,
    required this.solutionSteps,
    this.isMemoryType = false,
  });
}

class MistakeRecord {
  final int grade;
  final int categoryIndex;
  final int questionId;
  final int chosenIndex;

  const MistakeRecord({
    required this.grade,
    required this.categoryIndex,
    required this.questionId,
    required this.chosenIndex,
  });

  Map<String, dynamic> toJson() => {
        'g': grade,
        'c': categoryIndex,
        'q': questionId,
        'ch': chosenIndex,
      };

  factory MistakeRecord.fromJson(Map<String, dynamic> m) => MistakeRecord(
        grade: m['g'] as int,
        categoryIndex: m['c'] as int,
        questionId: m['q'] as int,
        chosenIndex: m['ch'] as int,
      );
}
