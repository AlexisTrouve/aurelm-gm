import 'dart:convert';

import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../../models/subject_with_details.dart';
import '../../widgets/grimoire/grimoire.dart';

/// French wording, icons and seals for the stored vocabularies of a subject
/// ("intrigue" in the UI).
///
/// WHY one place: the sheet, its summary and its edit form all name the same
/// statuses and categories; written separately they drift apart (the old screen
/// said "Remplacé" when reading and "Supplanté" when editing).
abstract final class SubjectWording {
  static const statuses = {
    'open': 'Ouverte',
    'resolved': 'Résolue',
    'abandoned': 'Abandonnée',
    'superseded': 'Remplacée',
  };

  static const directions = {
    'mj_to_pj': 'MJ → PJ',
    'pj_to_mj': 'PJ → MJ',
  };

  static const categories = {
    'choice': 'Choix',
    'question': 'Question',
    'initiative': 'Initiative',
    'request': 'Demande',
  };

  /// Tags offered when editing: the ones the pipeline assigns and the browser
  /// filters on, plus two only the GM sets. Stored without accents, like the
  /// pipeline does, otherwise the filter would miss a tag added by hand.
  static const tagVocabulary = [
    'militaire',
    'politique',
    'religieux',
    'economique',
    'culturel',
    'social',
    'diplomatique',
    'technologique',
    'mythologique',
    'géographique',
    'exploration',
  ];

  static SealTone tone(String status) => switch (status) {
        'open' => SealTone.active,
        'resolved' => SealTone.success,
        'abandoned' => SealTone.danger,
        _ => SealTone.neutral,
      };

  static IconData categoryIcon(String category) => switch (category) {
        'choice' => Icons.alt_route,
        'question' => Icons.question_mark,
        'initiative' => Icons.flag_outlined,
        _ => Icons.front_hand_outlined,
      };

  /// The sentence that answers "who is waiting for whom?".
  static String situation(SubjectRow s) {
    final fromGm = s.direction == 'mj_to_pj';
    return switch (s.status) {
      'open' =>
        fromGm ? 'Le MJ attend la réponse du joueur' : 'Le joueur attend la réponse du MJ',
      'resolved' => fromGm ? 'Le joueur a répondu au MJ' : 'Le MJ a répondu au joueur',
      'abandoned' =>
        fromGm ? 'Posée par le MJ, puis abandonnée' : 'Portée par le joueur, puis abandonnée',
      _ => fromGm ? 'Posée par le MJ, remplacée depuis' : 'Portée par le joueur, remplacée depuis',
    };
  }
}

extension SubjectRowReading on SubjectRow {
  /// Tags are stored as a JSON array.
  List<String> get tagList =>
      tags.isEmpty ? [] : (jsonDecode(tags) as List).cast<String>();

  /// What to highlight when opening the turn that raised the subject.
  String get turnHighlight => _firstFilled(sourceQuote, title);
}

extension ResolutionReading on SubjectResolutionRow {
  /// What to highlight when opening the turn that answered.
  String get turnHighlight => _firstFilled(sourceQuote, resolutionText);
}

extension SubjectOutcome on SubjectWithDetails {
  bool get isResolved => subject.status == 'resolved';

  /// The option a resolution attempt picked, if any. A free-form answer carries no
  /// option id: it stands for the "libre" option when the GM offered one.
  SubjectOptionRow? optionOf(SubjectResolutionRow resolution) {
    for (final o in options) {
      if (resolution.chosenOptionId == null
          ? resolution.isLibre && o.isLibre
          : resolution.chosenOptionId == o.id) {
        return o;
      }
    }
    return null;
  }
}

String _firstFilled(String? quote, String fallback) =>
    quote != null && quote.isNotEmpty ? quote : fallback;
