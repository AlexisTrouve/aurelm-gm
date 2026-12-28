/// Text format of a GM message carrying a quote and/or attached files.
///
/// WHY plain text: the bot only receives (and stores) one string, so the quote and
/// the files travel inside it. [composeChatMessage] writes that string and
/// [parseChatMessage] reads it back to draw cards instead of raw text; they live
/// together because changing one without the other loses the cards.
library;

import '../../providers/chat_provider.dart';

/// A file attached to the next message.
typedef ChatAttachment = ({String name, String content});

/// How a role is named inside a quote. Part of the stored format: do not reword.
String chatRoleName(ChatRole role) => role == ChatRole.user ? 'Vous' : 'Aurelm';

sealed class ChatSegment {
  const ChatSegment();
}

class TextSegment extends ChatSegment {
  const TextSegment(this.text);
  final String text;
}

class FileSegment extends ChatSegment {
  const FileSegment(this.name, this.content);
  final String name;
  final String content;
}

class QuoteSegment extends ChatSegment {
  const QuoteSegment(this.role, this.content);

  /// See [chatRoleName].
  final String role;

  /// Quoted text, without its "> " prefixes.
  final String content;
}

/// Quote first (the agent reads the context before the question), then the typed
/// text, then the files. Empty when there is nothing to send.
String composeChatMessage(
  String text, {
  ChatMessage? quoted,
  List<ChatAttachment> attachments = const [],
}) {
  final typed = text.trim();
  return [
    if (quoted != null)
      '[${chatRoleName(quoted.role)} a écrit :]\n'
          '${quoted.content.split('\n').map((l) => '> $l').join('\n')}',
    if (typed.isNotEmpty) typed,
    for (final file in attachments) '[Fichier: ${file.name}]\n${file.content}',
  ].join('\n\n');
}

final _quote = RegExp(r'^\[([^\]]+) a écrit :\]\n((?:> [^\n]*(?:\n|$))*)');
final _file = RegExp(r'\[Fichier: ([^\]]+)\]\n');

/// Splits a message into an optional leading quote, then text and files in order.
List<ChatSegment> parseChatMessage(String message) {
  final segments = <ChatSegment>[];
  void addText(String text) {
    if (text.trim().isNotEmpty) segments.add(TextSegment(text.trim()));
  }

  var rest = message;
  final quote = _quote.firstMatch(rest);
  if (quote != null) {
    final lines = quote.group(2)!.split('\n').where((l) => l.startsWith('> '));
    segments.add(
        QuoteSegment(quote.group(1)!, lines.map((l) => l.substring(2)).join('\n').trim()));
    rest = rest.substring(quote.end).trimLeft();
  }

  final files = _file.allMatches(rest).toList();
  addText(files.isEmpty ? rest : rest.substring(0, files.first.start));
  for (var i = 0; i < files.length; i++) {
    // A file runs to the next marker: nothing in the format closes it earlier.
    final end = i + 1 < files.length ? files[i + 1].start : rest.length;
    segments.add(
        FileSegment(files[i].group(1)!, rest.substring(files[i].end, end).trimRight()));
  }
  return segments;
}
