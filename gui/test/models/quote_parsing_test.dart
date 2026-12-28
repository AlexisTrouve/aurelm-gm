/// Format des messages avec citation et fichiers joints : ce que [composeChatMessage]
/// écrit, [parseChatMessage] doit le relire à l'identique — sinon la bulle montre le
/// texte brut au lieu des cartes.
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:aurelm_gui/providers/chat_provider.dart';
import 'package:aurelm_gui/screens/chat/chat_message_format.dart';

ChatMessage _message(ChatRole role, String content) =>
    ChatMessage(role: role, content: content, timestamp: DateTime(2024));

/// One line per segment, easy to compare.
List<String> _read(String message) => [
      for (final s in parseChatMessage(message))
        switch (s) {
          TextSegment(:final text) => 'texte=$text',
          QuoteSegment(:final role, :final content) => 'citation $role=$content',
          FileSegment(:final name, :final content) => 'fichier $name=$content',
        },
    ];

void main() {
  test('format envoyé au bot', () {
    expect(
      composeChatMessage('  Ma question ',
          quoted: _message(ChatRole.assistant, 'Ligne 1\nLigne 2'),
          attachments: [(name: 'notes.md', content: 'contenu')]),
      '[Aurelm a écrit :]\n> Ligne 1\n> Ligne 2\n\nMa question\n\n'
      '[Fichier: notes.md]\ncontenu',
    );
    expect(composeChatMessage('   '), isEmpty);
  });

  test('aller-retour : citation à ligne vide, texte, deux fichiers', () {
    final message = composeChatMessage('Suite',
        quoted: _message(ChatRole.user, 'Un\n\nDeux'),
        attachments: [(name: 'a.txt', content: 'A\nB'), (name: 'b.json', content: '{}')]);
    expect(_read(message),
        ['citation Vous=Un\n\nDeux', 'texte=Suite', 'fichier a.txt=A\nB', 'fichier b.json={}']);
  });

  test('citation seule, texte seul, fichier seul', () {
    expect(_read(composeChatMessage('', quoted: _message(ChatRole.user, 'Original.'))),
        ['citation Vous=Original.']);
    expect(_read('Simple question.'), ['texte=Simple question.']);
    expect(_read('[Fichier: test.py]\nprint(1)'), ['fichier test.py=print(1)']);
  });
}
