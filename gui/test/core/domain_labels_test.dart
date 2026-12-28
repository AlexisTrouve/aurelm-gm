import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/core/constants/app_constants.dart';
import 'package:aurelm_gui/core/labels/domain_labels.dart';

void main() {
  test('every type and relation the app offers has a French label', () {
    // An untranslated key falls through as itself (spaces for underscores).
    for (final t in AppConstants.entityTypes) {
      final label = DomainLabels.entityType(t);
      expect(label[0], label[0].toUpperCase(), reason: t);
    }
    for (final r in AppConstants.relationTypes) {
      for (final outgoing in [true, false]) {
        expect(DomainLabels.relationRole(r, outgoing: outgoing),
            isNot(r.replaceAll('_', ' ')), reason: r);
      }
    }
  });

  test('a relation reads from the side of the open sheet', () {
    expect(DomainLabels.relationRole('member_of', outgoing: true), "Groupe d'appartenance");
    expect(DomainLabels.relationRole('member_of', outgoing: false), 'En est membre');
  });

  test('unknown values are shown as stored, separators as spaces', () {
    expect(DomainLabels.entityType('sky_ship'), 'sky ship');
    expect(DomainLabels.relationRole('voisin-de', outgoing: true), 'voisin de');
    expect(DomainLabels.tag('economique'), 'économique');
  });
}
