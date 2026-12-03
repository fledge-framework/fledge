import 'dart:developer' as developer;
import 'dart:math' as math;

import 'command_handler.dart';
import 'line_history.dart';
import 'variable_storage.dart';
import 'yarn_line.dart';
import 'yarn_node.dart';
import 'yarn_project.dart';

/// The current state of the dialogue runner.
enum DialogueRunnerState {
  /// No dialogue is running.
  inactive,

  /// Displaying a line of dialogue.
  line,

  /// Waiting for the player to select a choice.
  choices,

  /// A pausing command handler has run and the runner is holding
  /// until [DialogueRunner.resume] is called. Statements after the
  /// pausing command have NOT been processed yet, so the pause is
  /// exact — matches the "pause here" semantics [CommandHandler]
  /// exposes via [CommandHandler.registerPausing].
  paused,

  /// Dialogue has ended (reached end of node or stop command).
  ended,
}

/// Runs through Yarn dialogue, tracking state and handling choices.
///
/// The runner processes dialogue line by line, pausing for player interaction
/// when choices are presented.
///
/// Example:
/// ```dart
/// final runner = DialogueRunner(
///   project: project,
///   variableStorage: storage,
///   commandHandler: commands,
/// );
///
/// runner.startNode('greeting');
///
/// while (runner.state != DialogueRunnerState.ended) {
///   switch (runner.state) {
///     case DialogueRunnerState.line:
///       final line = runner.currentDialogueLine!;
///       print('${line.character}: ${line.text}');
///       runner.advance();
///       break;
///     case DialogueRunnerState.choices:
///       for (var i = 0; i < runner.currentChoices.length; i++) {
///         print('$i: ${runner.currentChoices[i].text}');
///       }
///       runner.selectChoice(0); // Player selects first choice
///       break;
///   }
/// }
/// ```
class DialogueRunner {
  /// The Yarn project containing dialogue nodes.
  final YarnProject project;

  /// Storage for dialogue variables.
  final VariableStorage variableStorage;

  /// Handler for custom commands.
  final CommandHandler? commandHandler;

  /// Called when a line is ready to be displayed.
  final void Function(DialogueLine line)? onLine;

  /// Called when choices are available.
  final void Function(List<Choice> choices)? onChoices;

  /// Called when a command is executed.
  final void Function(String command, List<String> args)? onCommand;

  /// Called when the dialogue ends.
  final void Function()? onDialogueEnd;

  /// Called when jumping to a new node.
  final void Function(String nodeTitle)? onNodeStart;

  DialogueRunnerState _state = DialogueRunnerState.inactive;
  YarnNode? _currentNode;
  List<YarnLine> _lineQueue = [];
  int _lineIndex = 0;
  DialogueLine? _currentLine;
  List<Choice>? _currentChoices;
  final List<String> _nodeHistory = [];
  String? _pausedCommand;

  /// Current state of the dialogue runner.
  DialogueRunnerState get state => _state;

  /// Whether dialogue can continue (not ended or inactive).
  bool get canContinue =>
      _state == DialogueRunnerState.line ||
      _state == DialogueRunnerState.choices;

  /// Whether the runner is waiting for a choice selection.
  bool get isWaitingForChoice => _state == DialogueRunnerState.choices;

  /// The current dialogue line being displayed.
  DialogueLine? get currentDialogueLine => _currentLine;

  /// The current choices available (if state is [DialogueRunnerState.choices]).
  List<Choice> get currentChoices => _currentChoices ?? [];

  /// Whether the current line leads straight into a choice: the runner is
  /// on a line ([DialogueRunnerState.line]) and the next statement is a
  /// set of options with at least one available, so [advance] would stop
  /// at that choice. A command, a `<<set>>` or an `<<if>>` in between
  /// makes it false. Changes nothing (conditions are only evaluated).
  bool get choicesFollow {
    if (_state != DialogueRunnerState.line) return false;
    final next = _lineIndex + 1;
    if (next >= _lineQueue.length) return false;
    final statement = _lineQueue[next];
    if (statement is! ChoiceSet) return false;
    return statement.choices.any(
      (choice) =>
          choice.condition == null ||
          variableStorage.evaluateCondition(choice.condition!),
    );
  }

  /// The title of the current node.
  String? get currentNodeTitle => _currentNode?.title;

  /// The command (as written in the script) whose pausing handler paused
  /// the runner, while [state] is [DialogueRunnerState.paused]; else null.
  String? get pausedCommand => _pausedCommand;

  /// History of visited node titles.
  List<String> get nodeHistory => List.unmodifiable(_nodeHistory);

  /// Create a dialogue runner.
  DialogueRunner({
    required this.project,
    required this.variableStorage,
    this.commandHandler,
    this.onLine,
    this.onChoices,
    this.onCommand,
    this.onDialogueEnd,
    this.onNodeStart,
    LineHistory? history,
    math.Random? random,
  }) : history = history ?? MemoryLineHistory(),
       random = random ?? math.Random() {
    // The runner's own functions, unless the game registered its own. A
    // node counts as visited once it has been left (as Yarn Spinner has
    // it): `visited("Merle")` is false while Merle's node runs the first
    // time.
    variableStorage
      ..registerBuiltInFunction(
        'visited',
        (args) => args.isNotEmpty && this.history.visits('${args[0]}') > 0,
      )
      ..registerBuiltInFunction(
        'visited_count',
        (args) => args.isEmpty ? 0 : this.history.visits('${args[0]}'),
      )
      ..registerBuiltInFunction('dice', (args) {
        final sides = args.isEmpty
            ? 6
            : (num.tryParse('${args[0]}')?.toInt() ?? 6);
        return sides < 1 ? 1 : this.random.nextInt(sides) + 1;
      });
  }

  /// The node started and not yet left, to count as visited when it is.
  String? _unvisited;

  /// The node being left counts as visited.
  void _leaveNode() {
    if (_unvisited case final node?) history.markVisit(node);
    _unvisited = null;
  }

  /// What this runner has said before (line groups' seen counts, once
  /// blocks, node visits): in memory unless the game gives one that lasts.
  final LineHistory history;

  /// Breaks ties between equally fresh line-group lines, and rolls `dice()`.
  final math.Random random;

  /// Start dialogue at a specific node.
  ///
  /// Returns `false` if the node doesn't exist.
  bool startNode(String nodeTitle) {
    final node = project.getNode(nodeTitle);
    if (node == null) return false;

    _state = DialogueRunnerState.inactive;
    _pausedCommand = null;
    _currentNode = node;
    _lineQueue = List.from(node.lines);
    _lineIndex = 0;
    _currentLine = null;
    _currentChoices = null;
    _nodeHistory.add(nodeTitle);
    _leaveNode();
    _unvisited = nodeTitle;

    onNodeStart?.call(nodeTitle);

    // Process until we hit a line or choices
    _processNext();

    return true;
  }

  /// Advance to the next line of dialogue.
  ///
  /// Call this after displaying a line to the player.
  void advance() {
    if (_state != DialogueRunnerState.line) return;

    _lineIndex++;
    _processNext();
  }

  /// Select a choice by index.
  ///
  /// Call this when the player makes a choice.
  void selectChoice(int index) {
    if (_state != DialogueRunnerState.choices) return;
    if (_currentChoices == null ||
        index < 0 ||
        index >= _currentChoices!.length) {
      return;
    }

    final choice = _currentChoices![index];

    // Execute choice body, then continue past the ChoiceSet
    // _lineIndex + 1 skips the ChoiceSet so we don't loop back to choices
    final remaining = _lineQueue.sublist(_lineIndex + 1);
    if (choice.body.isNotEmpty) {
      _lineQueue = [...choice.body, ...remaining];
      _lineIndex = 0;
    } else {
      _lineQueue = remaining;
      _lineIndex = 0;
    }

    _currentChoices = null;
    _processNext();
  }

  /// Resume the runner after a pausing command has held it.
  ///
  /// See [CommandHandler.registerPausing]. Call this once the game-
  /// side work triggered by a `<<pausingCommand>>` is done and the
  /// dialogue can move on. No-op unless the runner is currently in
  /// [DialogueRunnerState.paused].
  void resume() {
    if (_state != DialogueRunnerState.paused) return;
    _state = DialogueRunnerState.inactive;
    _pausedCommand = null;
    _processNext();
  }

  /// Stop the current dialogue. Calls [onDialogueEnd] once (also for a
  /// `<<stop>>` in the script).
  void stop() {
    _leaveNode();
    _state = DialogueRunnerState.ended;
    _pausedCommand = null;
    _currentNode = null;
    _lineQueue = [];
    _lineIndex = 0;
    _currentLine = null;
    _currentChoices = null;
    onDialogueEnd?.call();
  }

  /// Reset the runner to inactive state.
  void reset() {
    _state = DialogueRunnerState.inactive;
    _pausedCommand = null;
    _currentNode = null;
    _lineQueue = [];
    _lineIndex = 0;
    _currentLine = null;
    _currentChoices = null;
    _nodeHistory.clear();
  }

  void _processNext() {
    while (_lineIndex < _lineQueue.length) {
      final line = _lineQueue[_lineIndex];

      switch (line) {
        case DialogueLine():
          // Inline expressions (`{$name}`) take their values as shown.
          _currentLine = DialogueLine(
            character: line.character,
            text: variableStorage.interpolate(line.text),
            tags: line.tags,
            lineId: line.lineId,
          );
          _state = DialogueRunnerState.line;
          onLine?.call(_currentLine!);
          return;

        case ChoiceSet():
          _processChoices(line);
          if (_state == DialogueRunnerState.choices) return;
          break;

        case CommandLine():
          _executeCommand(line);
          _lineIndex++;
          // A pausing command handler flipped _state = paused: stop
          // processing here; DialogueRunner.resume() picks up at the
          // next statement. `<<stop>>` (or a handler calling stop())
          // ended the dialogue and already called onDialogueEnd.
          if (_state == DialogueRunnerState.paused ||
              _state == DialogueRunnerState.ended) {
            return;
          }
          break;

        case ConditionalBlock():
          _processConditional(line);
          break;

        case LineGroup():
          _processLineGroup(line);
          break;

        case OnceBlock():
          _processOnce(line);
          break;

        case JumpLine():
          if (!startNode(line.targetNode)) {
            // Jump target not found. The pre-Batch-8 behaviour was
            // to `_lineIndex++` and `return`, which left `_state` at
            // whatever it was (typically `line`) and kept the
            // previous line visible on the box. That produced a
            // stale line that never advanced. Log the miss and end
            // the dialogue — matches the "end the dialogue" choice
            // documented in the Batch 8 handoff.
            developer.log(
              'Jump target "${line.targetNode}" not found; '
              'ending dialogue.',
              name: 'fledge_yarn.dialogue_runner',
            );
            _lineIndex = _lineQueue.length; // stop the outer loop
            _currentLine = null;
            _leaveNode();
            _state = DialogueRunnerState.ended;
            onDialogueEnd?.call();
          }
          return;
      }
    }

    // Reached end of node
    _leaveNode();
    _state = DialogueRunnerState.ended;
    onDialogueEnd?.call();
  }

  void _processChoices(ChoiceSet choiceSet) {
    // Filter choices based on conditions
    final availableChoices = <Choice>[];

    for (final choice in choiceSet.choices) {
      if (choice.condition != null) {
        choice.isAvailable = variableStorage.evaluateCondition(
          choice.condition!,
        );
      } else {
        choice.isAvailable = true;
      }

      if (choice.isAvailable) {
        availableChoices.add(choice);
      }
    }

    if (availableChoices.isEmpty) {
      // No valid choices, skip
      _lineIndex++;
      return;
    }

    _currentChoices = availableChoices;
    _state = DialogueRunnerState.choices;
    onChoices?.call(availableChoices);
  }

  void _executeCommand(CommandLine line) {
    final command = line.command;
    final args = line.arguments;

    onCommand?.call(command, args);

    // Built-in commands. Like Yarn Spinner's keywords, these names are
    // case-sensitive (the parser keeps names as written): `<<Stop>>` is a
    // custom command, looked up on the [CommandHandler].
    switch (command) {
      case 'set':
        if (args.isNotEmpty) {
          variableStorage.executeSet(args.join(' '));
        }
        break;

      case 'stop':
        stop();
        break;

      case 'wait' when !(commandHandler?.hasHandler('wait') ?? false):
        // A built-in name the game handles: with no handler registered
        // there's nothing to wait on.
        break;

      default:
        // Pausing handler takes priority — it runs synchronously and
        // decides via its return value whether to pause. When it
        // pauses, the runner stops until DialogueRunner.resume() is
        // called. Statements between the pausing command and the
        // next line / choice haven't been processed yet, so the
        // pause is exact.
        if (commandHandler != null &&
            commandHandler!.hasPausingHandler(command)) {
          final shouldPause = commandHandler!.executePausing(command, args);
          if (shouldPause) {
            _state = DialogueRunnerState.paused;
            _pausedCommand = command;
            return;
          }
          break;
        }
        // Fall back to the regular handler.
        commandHandler?.execute(command, args);
    }
  }

  /// Puts [lines] in place of the statement at the current index.
  void _splice(List<YarnLine> lines) {
    final remaining = _lineQueue.sublist(_lineIndex + 1);
    _lineQueue = [..._lineQueue.sublist(0, _lineIndex), ...lines, ...remaining];
  }

  /// One of [group]'s lines whose condition holds: the least seen, ties at
  /// random. None holds: nothing is said.
  void _processLineGroup(LineGroup group) {
    final node = _currentNode?.title ?? '';
    final open = [
      for (final item in group.items)
        if (item.condition == null ||
            variableStorage.evaluateCondition(item.condition!))
          item,
    ];
    if (open.isEmpty) {
      _lineIndex++;
      return;
    }
    // Its `#line:` id if it has one, else who says it and what.
    String keyOf(LineGroupItem item) =>
        '$node#${item.line.lineId ?? '${item.line.character ?? ''}: ${item.line.text}'}';
    final fewest = open
        .map((item) => history.seen(keyOf(item)))
        .reduce(math.min);
    final freshest = [
      for (final item in open)
        if (history.seen(keyOf(item)) == fewest) item,
    ];
    final chosen = freshest[random.nextInt(freshest.length)];
    history.markSeen(keyOf(chosen));
    _splice([chosen.line, ...chosen.body]);
  }

  /// [block]'s body the first time (its condition holding), else its else
  /// branch.
  void _processOnce(OnceBlock block) {
    final key = '${_currentNode?.title ?? ''}#once#${block.key}';
    final first =
        !history.onceDone(key) &&
        (block.condition == null ||
            variableStorage.evaluateCondition(block.condition!));
    if (first) history.markOnce(key);
    final branch = first ? block.body : block.elseBody;
    if (branch.isEmpty) {
      _lineIndex++;
    } else {
      _splice(branch);
    }
  }

  void _processConditional(ConditionalBlock block) {
    final result = variableStorage.evaluateCondition(block.condition);

    // Insert the appropriate branch into the queue
    final branch = result ? block.thenBranch : block.elseBranch;
    if (branch.isNotEmpty) {
      final remaining = _lineQueue.sublist(_lineIndex + 1);
      _lineQueue = [
        ..._lineQueue.sublist(0, _lineIndex),
        ...branch,
        ...remaining,
      ];
    } else {
      _lineIndex++;
    }
  }
}
