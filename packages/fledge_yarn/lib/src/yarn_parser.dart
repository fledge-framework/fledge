import 'yarn_line.dart';
import 'yarn_log.dart';
import 'yarn_node.dart';

/// Parses Yarn Spinner format text into [YarnNode] objects.
///
/// Supports the core Yarn syntax:
/// - Nodes with headers (`title:`, `tags:`, custom headers)
/// - Dialogue lines (`Character: text` or just `text`)
/// - Choices (`-> choice text`)
/// - Commands (`<<command args>>`)
/// - Conditionals (`<<if>>`, `<<elseif>>`, `<<else>>`, `<<endif>>`)
/// - Jumps (`<<jump node>>`)
/// - Line tags (`#tag`)
/// - Comments (`//`)
class YarnParser {
  static final _nodeHeaderPattern = RegExp(r'^(\w+):\s*(.*)$');
  static final _dialoguePattern = RegExp(r'^(\w+):\s+(.+)$');
  static final _choicePattern = RegExp(r'^(\s*)->\s+(.+)$');
  static final _groupPattern = RegExp(r'^(\s*)=>\s+(.+)$');

  /// The once blocks met so far in the node being parsed: each one's
  /// [OnceBlock.ordinal].
  static final _commandPattern = RegExp(r'<<\s*(\w+)(?:\s+(.+?))?\s*>>');
  static final _tagPattern = RegExp(r'#(\w+)');
  static final _lineIdPattern = RegExp(r'#line:(\w+)');

  /// Parse Yarn content into a list of nodes.
  List<YarnNode> parse(String content) {
    final nodes = <YarnNode>[];
    // Normalize line endings (handle Windows \r\n and old Mac \r)
    content = content.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final lines = content.split('\n');

    var i = 0;
    while (i < lines.length) {
      // Skip empty lines and comments outside nodes
      final line = lines[i].trim();
      if (line.isEmpty || line.startsWith('//')) {
        i++;
        continue;
      }

      // Look for node start (title header)
      if (line.startsWith('title:')) {
        final result = _parseNode(lines, i);
        nodes.add(result.node);
        i = result.nextIndex;
      } else {
        i++;
      }
    }

    return nodes;
  }

  _ParseResult _parseNode(List<String> lines, int startIndex) {
    final headers = <String, String>{};
    var tags = <String>[];
    var i = startIndex;

    // Parse headers until we hit ---
    while (i < lines.length) {
      final line = lines[i].trim();

      if (line == '---') {
        i++;
        break;
      }

      if (line.isEmpty || line.startsWith('//')) {
        i++;
        continue;
      }

      final match = _nodeHeaderPattern.firstMatch(line);
      if (match != null) {
        final key = match.group(1)!;
        final value = match.group(2)!;

        if (key == 'tags') {
          tags = value
              .split(RegExp(r'\s+'))
              .where((t) => t.isNotEmpty)
              .toList();
        } else {
          headers[key] = value;
        }
      }
      i++;
    }

    // Parse body until we hit ===
    final bodyLines = <YarnLine>[];
    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed == '===') {
        i++;
        break;
      }

      if (trimmed.isEmpty || trimmed.startsWith('//')) {
        i++;
        continue;
      }

      final result = _parseLine(lines, i);
      if (result.line != null) {
        bodyLines.add(result.line!);
      }
      i = result.nextIndex;
    }

    final title = headers.remove('title') ?? 'untitled';

    return _ParseResult(
      node: YarnNode(
        title: title,
        tags: tags,
        headers: headers,
        lines: bodyLines,
      ),
      nextIndex: i,
    );
  }

  _LineParseResult _parseLine(List<String> lines, int index) {
    final line = lines[index];
    final trimmed = line.trim();

    // Check for choice
    final choiceMatch = _choicePattern.firstMatch(line);
    if (choiceMatch != null) {
      return _parseChoiceSet(lines, index);
    }

    // A line group's first alternative
    if (_groupPattern.hasMatch(line)) {
      return _parseLineGroup(lines, index);
    }

    // Check for command
    if (trimmed.startsWith('<<')) {
      return _parseCommand(lines, index);
    }

    // Regular dialogue line
    return _LineParseResult(
      line: _parseDialogueLine(trimmed),
      nextIndex: index + 1,
    );
  }

  DialogueLine _parseDialogueLine(String line) {
    // Extract tags
    final tags = <String>[];
    String? lineId;

    final lineIdMatch = _lineIdPattern.firstMatch(line);
    if (lineIdMatch != null) {
      lineId = lineIdMatch.group(1);
      line = line.replaceFirst(lineIdMatch.group(0)!, '').trim();
    }

    for (final match in _tagPattern.allMatches(line)) {
      tags.add(match.group(1)!);
    }
    line = line.replaceAll(_tagPattern, '').trim();

    // Check for character prefix
    final dialogueMatch = _dialoguePattern.firstMatch(line);
    if (dialogueMatch != null) {
      return DialogueLine(
        character: dialogueMatch.group(1),
        text: dialogueMatch.group(2)!.trim(),
        tags: tags,
        lineId: lineId,
      );
    }

    // No character, just text
    return DialogueLine(text: line, tags: tags, lineId: lineId);
  }

  /// A blank line or a `//` comment: neither ends a choice set or a choice's
  /// body, and neither is a line.
  static bool _skippable(String trimmed) =>
      trimmed.isEmpty || trimmed.startsWith('//');

  _LineParseResult _parseChoiceSet(List<String> lines, int startIndex) {
    final choices = <Choice>[];
    var i = startIndex;

    // Get the indentation level of the first choice
    final firstLine = lines[i];
    final baseIndent = _getIndent(firstLine);

    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();

      if (trimmed == '===' || _skippable(trimmed) && i > startIndex) {
        // Check if next non-empty line is still a choice at same level
        var nextNonEmpty = i + 1;
        while (nextNonEmpty < lines.length &&
            _skippable(lines[nextNonEmpty].trim())) {
          nextNonEmpty++;
        }
        if (nextNonEmpty >= lines.length ||
            !lines[nextNonEmpty].trim().startsWith('->') ||
            _getIndent(lines[nextNonEmpty]) != baseIndent) {
          break;
        }
        i++;
        continue;
      }

      final choiceMatch = _choicePattern.firstMatch(line);
      if (choiceMatch != null && _getIndent(line) == baseIndent) {
        final choiceText = choiceMatch.group(2)!;

        // Extract condition if present
        String? condition;
        var text = choiceText;
        final condMatch = RegExp(r'<<if\s+(.+?)>>').firstMatch(choiceText);
        if (condMatch != null) {
          condition = condMatch.group(1);
          text = text.replaceFirst(condMatch.group(0)!, '').trim();
        }

        // The line ID first, so `#line:abc` isn't read as a `line` tag
        // with ":abc" left in the text.
        String? lineId;
        final lineIdMatch = _lineIdPattern.firstMatch(text);
        if (lineIdMatch != null) {
          lineId = lineIdMatch.group(1);
          text = text.replaceFirst(lineIdMatch.group(0)!, '').trim();
        }

        // Extract tags
        final tags = <String>[];
        for (final match in _tagPattern.allMatches(text)) {
          tags.add(match.group(1)!);
        }
        text = text.replaceAll(_tagPattern, '').trim();

        // Parse choice body (indented lines after the choice)
        i++;
        final body = <YarnLine>[];
        final choiceIndent = baseIndent + 4; // Expect 4-space indent for body

        while (i < lines.length) {
          final bodyLine = lines[i];
          final bodyTrimmed = bodyLine.trim();

          if (bodyTrimmed == '===') break;
          // A comment is never a line, at any indent: inside a choice's
          // body it was spoken in development builds (release builds strip
          // comments before parsing).
          if (_skippable(bodyTrimmed)) {
            i++;
            continue;
          }

          final bodyIndent = _getIndent(bodyLine);
          if (bodyIndent < choiceIndent) break;

          // Parse the body line
          final result = _parseLine(lines, i);
          if (result.line != null) {
            body.add(result.line!);
          }
          i = result.nextIndex;
        }

        choices.add(
          Choice(
            text: text,
            condition: condition,
            body: body,
            tags: tags,
            lineId: lineId,
          ),
        );
      } else {
        break;
      }
    }

    return _LineParseResult(
      line: ChoiceSet(choices: choices),
      nextIndex: i,
    );
  }

  _LineParseResult _parseCommand(List<String> lines, int index) {
    final line = lines[index].trim();
    final match = _commandPattern.firstMatch(line);

    if (match == null) {
      return _LineParseResult(line: null, nextIndex: index + 1);
    }

    // Yarn Spinner's keywords (`jump`, `if`, `set`, `declare`, `stop`, ...)
    // are lowercase and case-sensitive: `<<Stop>>` is an ordinary command
    // named "Stop", not the built-in. The name is kept as written.
    final command = match.group(1)!;
    final argsStr = match.group(2) ?? '';

    switch (command) {
      case 'jump':
        final args = _parseArguments(argsStr);
        return _LineParseResult(
          line: JumpLine(targetNode: args.isNotEmpty ? args[0] : ''),
          nextIndex: index + 1,
        );

      case 'if':
        return _parseConditional(lines, index);

      case 'once':
        return _parseOnce(lines, index, argsStr);

      case 'set':
      case 'declare':
        // Expression commands: the arguments are an expression, so string
        // literals keep their quotes (and spaces) for the evaluator.
        return _LineParseResult(
          line: CommandLine(
            command: command,
            arguments: _splitExpression(argsStr),
          ),
          nextIndex: index + 1,
        );

      default:
        return _LineParseResult(
          line: CommandLine(
            command: command,
            arguments: _parseArguments(argsStr),
          ),
          nextIndex: index + 1,
        );
    }
  }

  /// Consecutive `=>` lines at one indent, each with an optional
  /// `<<if ...>>` and an indented body, as a [LineGroup].
  _LineParseResult _parseLineGroup(List<String> lines, int startIndex) {
    final items = <LineGroupItem>[];
    final baseIndent = _getIndent(lines[startIndex]);
    var i = startIndex;
    while (i < lines.length) {
      final line = lines[i];
      final trimmed = line.trim();
      if (trimmed == '===') break;
      if (_skippable(trimmed)) {
        // A blank line or a comment between alternatives keeps the group.
        var next = i + 1;
        while (next < lines.length && _skippable(lines[next].trim())) {
          next++;
        }
        if (next < lines.length &&
            _groupPattern.hasMatch(lines[next]) &&
            _getIndent(lines[next]) == baseIndent) {
          i = next;
          continue;
        }
        break;
      }
      final match = _groupPattern.firstMatch(line);
      if (match != null && _getIndent(line) != baseIndent) {
        yarnLog(
          'A "=>" line at another indent starts a new line group: '
          '"${line.trim()}"',
          name: 'fledge_yarn.parser',
          level: 900,
        );
      }
      if (match == null || _getIndent(line) != baseIndent) break;
      var text = match.group(2)!;
      String? condition;
      final condMatch = RegExp(r'<<if\s+(.+?)>>').firstMatch(text);
      if (condMatch != null) {
        condition = condMatch.group(1);
        text = text.replaceFirst(condMatch.group(0)!, '').trim();
      }
      i++;
      final body = <YarnLine>[];
      // Any deeper indent is the item's body.
      while (i < lines.length) {
        final bodyLine = lines[i];
        final bodyTrimmed = bodyLine.trim();
        if (bodyTrimmed == '===') break;
        if (_skippable(bodyTrimmed)) {
          i++;
          continue;
        }
        if (_getIndent(bodyLine) <= baseIndent) break;
        final result = _parseLine(lines, i);
        if (result.line != null) body.add(result.line!);
        i = result.nextIndex;
      }
      items.add(
        LineGroupItem(
          line: _parseDialogueLine(text),
          condition: condition,
          body: body,
        ),
      );
    }
    return _LineParseResult(
      line: LineGroup(items: items),
      nextIndex: i,
    );
  }

  /// `<<once>>` (or `<<once if ...>>`) to `<<endonce>>`, with an optional
  /// `<<else>>`, as a [OnceBlock].
  _LineParseResult _parseOnce(
    List<String> lines,
    int startIndex,
    String argsStr,
  ) {
    final ifMatch = RegExp(r'^if\s+(.+)$').firstMatch(argsStr.trim());
    final condition = ifMatch?.group(1);
    final body = <YarnLine>[];
    final elseBody = <YarnLine>[];
    var target = body;
    var i = startIndex + 1;
    while (i < lines.length) {
      final trimmed = lines[i].trim();
      if (trimmed == '===') break;
      if (trimmed.startsWith('<<endonce>>')) {
        i++;
        break;
      }
      if (trimmed.startsWith('<<else>>') && identical(target, body)) {
        target = elseBody;
        i++;
        continue;
      }
      if (_skippable(trimmed)) {
        i++;
        continue;
      }
      final result = _parseLine(lines, i);
      if (result.line != null) target.add(result.line!);
      i = result.nextIndex;
    }
    // Keyed by its own source, so other once blocks coming or going in the
    // node never move it (a saved history stays right).
    final source = [for (var k = startIndex; k < i; k++) lines[k].trim()]
        .where((l) => l.isNotEmpty && !l.startsWith('//'))
        .join('\n');
    return _LineParseResult(
      line: OnceBlock(
        key: _stableHash(source),
        condition: condition,
        body: body,
        elseBody: elseBody,
      ),
      nextIndex: i,
    );
  }

  _LineParseResult _parseConditional(List<String> lines, int startIndex) {
    final line = lines[startIndex].trim();
    final condMatch = RegExp(r'<<if\s+(.+?)>>').firstMatch(line);
    if (condMatch == null) {
      return _LineParseResult(line: null, nextIndex: startIndex + 1);
    }

    final condition = condMatch.group(1)!;
    final thenBranch = <YarnLine>[];
    var i = startIndex + 1;

    // Parse the "then" branch until we hit elseif, else, or endif
    while (i < lines.length) {
      final currentLine = lines[i].trim();

      if (currentLine == '===') break;
      if (currentLine.startsWith('<<endif>>')) {
        i++;
        return _LineParseResult(
          line: ConditionalBlock(
            condition: condition,
            thenBranch: thenBranch,
            elseBranch: const [],
          ),
          nextIndex: i,
        );
      }
      if (currentLine.startsWith('<<elseif') ||
          currentLine.startsWith('<<else>>')) {
        break;
      }

      if (currentLine.isEmpty || currentLine.startsWith('//')) {
        i++;
        continue;
      }

      final result = _parseLine(lines, i);
      if (result.line != null) {
        thenBranch.add(result.line!);
      }
      i = result.nextIndex;
    }

    // Now handle elseif/else
    final elseBranch = <YarnLine>[];
    if (i < lines.length) {
      final currentLine = lines[i].trim();

      if (currentLine.startsWith('<<elseif')) {
        // Parse elseif as a nested conditional
        final elseifMatch = RegExp(r'<<elseif\s+(.+?)>>')
            .firstMatch(currentLine);
        if (elseifMatch != null) {
          // Create a synthetic <<if>> line and parse recursively
          final elseifCondition = elseifMatch.group(1)!;
          final syntheticIfLine = '<<if $elseifCondition>>';
          final syntheticLines = [syntheticIfLine, ...lines.sublist(i + 1)];
          final nestedResult = _parseConditional(syntheticLines, 0);
          if (nestedResult.line != null) {
            elseBranch.add(nestedResult.line!);
          }
          // Adjust index: we consumed (nestedResult.nextIndex - 1) lines from original
          i = i + nestedResult.nextIndex;
        }
      } else if (currentLine.startsWith('<<else>>')) {
        i++;
        // Parse else branch until endif
        while (i < lines.length) {
          final elseLine = lines[i].trim();

          if (elseLine == '===') break;
          if (elseLine.startsWith('<<endif>>')) {
            i++;
            break;
          }

          if (elseLine.isEmpty || elseLine.startsWith('//')) {
            i++;
            continue;
          }

          final result = _parseLine(lines, i);
          if (result.line != null) {
            elseBranch.add(result.line!);
          }
          i = result.nextIndex;
        }
      }
    }

    return _LineParseResult(
      line: ConditionalBlock(
        condition: condition,
        thenBranch: thenBranch,
        elseBranch: elseBranch,
      ),
      nextIndex: i,
    );
  }

  int _getIndent(String line) {
    var indent = 0;
    for (final char in line.codeUnits) {
      if (char == 32) {
        // space
        indent++;
      } else if (char == 9) {
        // tab
        indent += 4;
      } else {
        break;
      }
    }
    return indent;
  }

  /// Splits a generic command's arguments on spaces, like Yarn Spinner:
  /// a double- or single-quoted run stays one argument with its quotes
  /// removed (`""` is an empty argument), and inside quotes `\"`, `\'`
  /// and `\\` write a literal quote or backslash.
  List<String> _parseArguments(String argsStr) {
    final args = <String>[];
    final buffer = StringBuffer();
    var inQuotes = false;
    var quoteChar = '';
    var quoted = false; // the current argument had quotes (may be empty)

    void flush() {
      if (buffer.isNotEmpty || quoted) {
        args.add(buffer.toString());
        buffer.clear();
      }
      quoted = false;
    }

    for (var i = 0; i < argsStr.length; i++) {
      final char = argsStr[i];

      if (inQuotes &&
          char == r'\' &&
          i + 1 < argsStr.length &&
          const ['"', "'", r'\'].contains(argsStr[i + 1])) {
        buffer.write(argsStr[++i]);
      } else if (!inQuotes && (char == '"' || char == "'")) {
        inQuotes = true;
        quoted = true;
        quoteChar = char;
      } else if (inQuotes && char == quoteChar) {
        inQuotes = false;
        quoteChar = '';
      } else if (!inQuotes && (char == ' ' || char == '\t')) {
        flush();
      } else {
        buffer.write(char);
      }
    }
    flush();

    return args;
  }

  /// Splits an expression command's arguments (`set`, `declare`) on
  /// whitespace outside string literals, keeping each literal verbatim —
  /// quotes and escapes included — so `args.join(' ')` is the expression.
  List<String> _splitExpression(String argsStr) {
    final args = <String>[];
    final buffer = StringBuffer();
    var quoteChar = '';

    for (var i = 0; i < argsStr.length; i++) {
      final char = argsStr[i];
      if (quoteChar.isNotEmpty) {
        buffer.write(char);
        if (char == r'\' && i + 1 < argsStr.length) {
          buffer.write(argsStr[++i]);
        } else if (char == quoteChar) {
          quoteChar = '';
        }
      } else if (char == '"' || char == "'") {
        quoteChar = char;
        buffer.write(char);
      } else if (char == ' ' || char == '\t') {
        if (buffer.isNotEmpty) {
          args.add(buffer.toString());
          buffer.clear();
        }
      } else {
        buffer.write(char);
      }
    }
    if (buffer.isNotEmpty) args.add(buffer.toString());
    return args;
  }
}

class _ParseResult {
  final YarnNode node;
  final int nextIndex;

  _ParseResult({required this.node, required this.nextIndex});
}

class _LineParseResult {
  final YarnLine? line;
  final int nextIndex;

  _LineParseResult({required this.line, required this.nextIndex});
}

/// A short, stable hash of [text] (FNV-1a, 32 bits, as hex): the same on
/// every run and platform.
String _stableHash(String text) {
  var h = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    h ^= unit;
    h = (h * 0x01000193) & 0xffffffff;
  }
  return h.toRadixString(16).padLeft(8, '0');
}
