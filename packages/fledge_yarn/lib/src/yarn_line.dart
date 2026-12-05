/// A single line of dialogue in a Yarn node.
///
/// Lines can be:
/// - **Dialogue lines**: Text spoken by a character
/// - **Choice options**: Player choices that branch the dialogue
/// - **Commands**: Instructions to the game (e.g., `<<give_item sword>>`)
sealed class YarnLine {
  const YarnLine();
}

/// A line of dialogue spoken by a character.
///
/// Example: `Sara: Hello there!`
class DialogueLine extends YarnLine {
  /// The character speaking this line, or null for narrator.
  final String? character;

  /// The text content of the line.
  final String text;

  /// Optional tags attached to this line (e.g., `#excited #whisper`).
  ///
  /// ## Tag grammar
  ///
  /// Tags are parsed with the pattern `#(\w+)`. A tag ends at the
  /// first character that is not a letter, digit, or underscore, so:
  ///
  /// - `#energy_2` → parses as `energy_2` (one tag).
  /// - `#energy:2` → parses as `energy` (the `:2` is discarded).
  /// - `#quest.step1` → parses as `quest` for the same reason.
  ///
  /// Games that need composite tag values should encode them with
  /// underscores (`#quest_step_1`) or split into multiple tags
  /// (`#quest #step_1`).
  final List<String> tags;

  /// Optional line ID for localization.
  final String? lineId;

  const DialogueLine({
    this.character,
    required this.text,
    this.tags = const [],
    this.lineId,
  });

  @override
  String toString() => character != null ? '$character: $text' : text;
}

/// A set of choices presented to the player.
///
/// Example:
/// ```yarn
/// -> Choice 1
///     Response 1
/// -> Choice 2
///     Response 2
/// ```
class ChoiceSet extends YarnLine {
  /// The available choices.
  final List<Choice> choices;

  const ChoiceSet({required this.choices});
}

/// A single choice option within a [ChoiceSet].
class Choice {
  /// The text displayed for this choice.
  final String text;

  /// Optional condition that must be true to show this choice.
  final String? condition;

  /// Lines to execute when this choice is selected.
  final List<YarnLine> body;

  /// Optional tags attached to this choice.
  ///
  /// Uses the same grammar as [DialogueLine.tags] — see that doc
  /// comment for the tag grammar and worked examples.
  final List<String> tags;

  /// Optional line ID for localization (`#line:<id>`), as on
  /// [DialogueLine.lineId].
  final String? lineId;

  /// Whether this choice is currently available (condition passed).
  bool isAvailable;

  Choice({
    required this.text,
    this.condition,
    this.body = const [],
    this.tags = const [],
    this.lineId,
    this.isAvailable = true,
  });

  @override
  String toString() => '-> $text';
}

/// A command to be executed by the game.
///
/// Example: `<<set $hasKey = true>>` or `<<give_item sword>>`
class CommandLine extends YarnLine {
  /// The command name (e.g., "set", "give_item", "jump").
  final String command;

  /// Arguments to the command.
  final List<String> arguments;

  const CommandLine({required this.command, this.arguments = const []});

  @override
  String toString() => '<<$command ${arguments.join(' ')}>>';
}

/// A conditional block that shows content based on a condition.
///
/// Example:
/// ```yarn
/// <<if $hasKey>>
///     You have the key!
/// <<else>>
///     You need to find the key.
/// <<endif>>
/// ```
class ConditionalBlock extends YarnLine {
  /// The condition to evaluate.
  final String condition;

  /// Lines to execute if condition is true.
  final List<YarnLine> thenBranch;

  /// Lines to execute if condition is false.
  final List<YarnLine> elseBranch;

  const ConditionalBlock({
    required this.condition,
    required this.thenBranch,
    this.elseBranch = const [],
  });
}

/// A jump to another node.
///
/// Example: `<<jump other_node>>`
class JumpLine extends YarnLine {
  /// The target node to jump to.
  final String targetNode;

  const JumpLine({required this.targetNode});

  @override
  String toString() => '<<jump $targetNode>>';
}

/// A line group: one of several alternative lines is said each time the
/// group is reached, chosen among those whose condition holds, the least
/// often seen first (ties broken at random), so a character doesn't repeat
/// themselves.
///
/// Example:
/// ```yarn
/// => Merle: Morning, friend.
/// => Merle: Fine dust today. <<if $storm>>
/// => Merle: Spring's in the air. <<if $season == "thaw">>
///     Merle: Smell that? That's the scrubbers, but I like to think it's spring.
/// ```
///
/// Each item may have an indented body, said after its line. How often a
/// line has been seen is kept by the [LineHistory] the runner is given
/// (keyed by the node and the line's text), so the game decides whether it
/// lasts beyond the session.
class LineGroup extends YarnLine {
  /// The alternatives, in the order written.
  final List<LineGroupItem> items;

  const LineGroup({required this.items});

  @override
  String toString() => '=> (${items.length} lines)';
}

/// One alternative of a [LineGroup].
class LineGroupItem {
  /// The line said when this item is chosen.
  final DialogueLine line;

  /// The condition it needs to be chosen, if any.
  final String? condition;

  /// Lines said after it, when it's chosen.
  final List<YarnLine> body;

  const LineGroupItem({
    required this.line,
    this.condition,
    this.body = const [],
  });
}

/// A block said only the first time it's reached (ever, as far as the
/// runner's [LineHistory] remembers), optionally only when a condition
/// holds; after that its `<<else>>` branch, if any.
///
/// Example:
/// ```yarn
/// <<once if $storm>>
///     Merle: Your first storm out here. Stay close to the hab.
/// <<else>>
///     Merle: Another blow.
/// <<endonce>>
/// ```
class OnceBlock extends YarnLine {
  /// Its key within the node in the [LineHistory]: a hash of its source
  /// (condition and lines), so adding or removing other once blocks never
  /// moves it. Editing its own text makes it a new block that plays again.
  final String key;

  /// The condition it needs, if any.
  final String? condition;

  /// Said the first time.
  final List<YarnLine> body;

  /// Said every time after (or when the condition doesn't hold).
  final List<YarnLine> elseBody;

  const OnceBlock({
    required this.key,
    this.condition,
    required this.body,
    this.elseBody = const [],
  });
}
