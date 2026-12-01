import 'package:material_ui/material_ui.dart';

import '../yarn_line.dart' show DialogueLine;
import 'dialogue_state.dart';

/// Wraps the box's content in its frame (background, border, nine-slice…).
typedef DialogueFrameBuilder = Widget Function(
  BuildContext context,
  Widget child,
);

/// Builds the portrait for [line]'s speaker, or null for none.
typedef DialoguePortraitBuilder = Widget? Function(
  BuildContext context,
  DialogueLine line,
);

/// Draws the continue [hint] in [style] (e.g. with a button's icon inline).
typedef DialogueHintBuilder = Widget Function(
  BuildContext context,
  String hint,
  TextStyle style,
);

/// Look of [DialogueBoxWidget] / [DialogueChoiceList].
class DialogueBoxTheme {
  /// Padding inside the frame. Ignored by a custom [frameBuilder] (which
  /// does its own).
  final EdgeInsets contentPadding;
  final Color backgroundColor;
  final Color borderColor;

  /// Custom frame (e.g. a nine-slice sprite) instead of the default
  /// rectangle.
  final DialogueFrameBuilder? frameBuilder;

  final TextStyle speakerStyle;
  final TextStyle textStyle;

  /// Minimum height of the text area. The box lays out the whole line from
  /// the start, so it never grows while the line types; this keeps short
  /// lines from making a squat box.
  final double textMinHeight;

  /// Minimum height of everything inside the frame (the portrait and the
  /// text column beside it). Set it to the portrait's height to draw lines
  /// without a portrait (narration, the game's own voice) in a box as tall
  /// as those with one. 0: no minimum beyond the content's own.
  final double contentMinHeight;

  final TextStyle choiceStyle;
  final TextStyle selectedChoiceStyle;
  final Color choiceBorderColor;
  final Color selectedChoiceBorderColor;
  final Color selectedChoiceFill;
  final Color choiceCursorColor;

  /// Shown under a fully typed line (null: nothing).
  final String? continueHint;
  final TextStyle continueHintStyle;

  /// Draws [continueHint] instead of a plain `Text` (null: a `Text`), for
  /// hints that carry more than text, such as a controller button's icon.
  final DialogueHintBuilder? continueHintBuilder;

  /// Default text style of [DialogueBoxWidget.footer] (null: the
  /// [continueHintStyle]).
  final TextStyle? footerStyle;

  /// Space above [DialogueBoxWidget.footer].
  final double footerSpacing;

  const DialogueBoxTheme({
    this.contentPadding = const EdgeInsets.all(12),
    this.backgroundColor = const Color(0xE6202028),
    this.borderColor = const Color(0xFFFFFFFF),
    this.frameBuilder,
    this.speakerStyle = const TextStyle(
      fontSize: 14,
      color: Colors.white,
      fontWeight: FontWeight.bold,
    ),
    this.textStyle = const TextStyle(
      fontSize: 13,
      color: Colors.white,
      height: 1.5,
    ),
    this.textMinHeight = 60,
    this.contentMinHeight = 0,
    this.choiceStyle = const TextStyle(fontSize: 12, color: Color(0xFFBDBDBD)),
    this.selectedChoiceStyle = const TextStyle(
      fontSize: 12,
      color: Colors.white,
    ),
    this.choiceBorderColor = const Color(0xFF616161),
    this.selectedChoiceBorderColor = Colors.white,
    this.selectedChoiceFill = const Color(0x33FFFFFF),
    this.choiceCursorColor = Colors.white,
    this.continueHint = 'Continue',
    this.continueHintStyle = const TextStyle(fontSize: 10, color: Colors.grey),
    this.continueHintBuilder,
    this.footerStyle,
    this.footerSpacing = 8,
  });

  Widget frame(BuildContext context, Widget child) {
    final custom = frameBuilder;
    if (custom != null) return custom(context, child);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: borderColor, width: 2),
      ),
      child: Padding(padding: contentPadding, child: child),
    );
  }
}

/// The base dialogue box: the current line (typed so far) with its speaker
/// and optional portrait, the pending choice's options with the highlight,
/// a continue hint, and an optional [footer] the game supplies.
///
/// The box keeps one size while a line types: the whole line is laid out
/// from its first letter (the untyped rest drawn transparent), and the box
/// fills the width it's given, portrait or not, as long as that width is
/// bounded. [DialogueBoxTheme.contentMinHeight] evens out the height of
/// lines with and without a portrait.
///
/// Presentation only: it reads [state] and reports taps through
/// [onAdvance] (tap on the box, not while a choice is pending),
/// [onChoiceSelected] (tap on an option) and [onChoiceHovered] (the pointer
/// moving onto an option). The owner turns those into
/// `DialogueAdvanceRequested` / `DialogueChoiceSelected` /
/// `DialogueCursorSet` events.
class DialogueBoxWidget extends StatelessWidget {
  final DialogueState state;
  final DialogueBoxTheme theme;

  /// Display name for a line's `character` (e.g. an id → a localized name).
  /// Null, or returning null: the character as written.
  final String? Function(String character)? speakerLabel;

  /// The speaker's portrait, left of the text. Null: no portrait slot.
  final DialoguePortraitBuilder? portraitBuilder;

  /// Extra widget at the right of the header (e.g. an affinity meter).
  final Widget? headerTrailing;

  /// A line at the bottom of the box, under the text, the choices and the
  /// continue hint, shown whenever the box is (while the line types and
  /// while a choice is pending too), for status the player should always
  /// see, such as how many players have pressed on in a shared scene.
  /// Drawn in [DialogueBoxTheme.footerStyle] unless it sets its own style.
  /// Null: no footer.
  final Widget? footer;

  final VoidCallback? onAdvance;
  final ValueChanged<int>? onChoiceSelected;
  final ValueChanged<int>? onChoiceHovered;

  const DialogueBoxWidget({
    super.key,
    required this.state,
    this.theme = const DialogueBoxTheme(),
    this.speakerLabel,
    this.portraitBuilder,
    this.headerTrailing,
    this.footer,
    this.onAdvance,
    this.onChoiceSelected,
    this.onChoiceHovered,
  });

  /// Key of the box's tap target.
  static const Key boxKey = ValueKey('dialogue-box');

  /// Key of the speaker label.
  static const Key speakerKey = ValueKey('dialogue-speaker');

  /// Key of the [footer]'s slot.
  static const Key footerKey = ValueKey('dialogue-footer');

  /// Key of the line's text (a `Text.rich`: the typed part, then the rest
  /// of the line in a transparent style).
  static const Key textKey = ValueKey('dialogue-text');

  @override
  Widget build(BuildContext context) {
    // Nothing to show while the dialogue is held on a command (a
    // cutscene's lander coming down, a wait): no line, no choice, no box.
    if (!state.isActive ||
        (state.currentLine == null && !state.isWaitingForChoice)) {
      return const SizedBox.shrink();
    }

    final line = state.currentLine;
    final character = line?.character;
    final speaker = character == null
        ? null
        : (speakerLabel?.call(character) ?? character);
    final portrait = line == null ? null : portraitBuilder?.call(context, line);
    final waiting = state.isWaitingForChoice;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (speaker != null || headerTrailing != null) ...[
          Row(
            children: [
              if (speaker != null)
                Text(speaker, key: speakerKey, style: theme.speakerStyle),
              const Spacer(),
              ?headerTrailing,
            ],
          ),
          const SizedBox(height: 8),
        ],
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: theme.textMinHeight),
          // The whole line, laid out from the start so its size and line
          // breaks never change as it types: the typed part shown, the rest
          // transparent.
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: state.visibleText),
                if (line != null &&
                    state.visibleCharacterCount < line.text.length)
                  TextSpan(
                    text: line.text.substring(state.visibleCharacterCount),
                    style: _untyped(theme.textStyle),
                  ),
              ],
            ),
            key: textKey,
            style: theme.textStyle,
          ),
        ),
        if (waiting && state.choices.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: DialogueChoiceList(
              options: [for (final choice in state.choices) choice.text],
              cursorIndex: state.cursorIndex,
              theme: theme,
              onSelected: onChoiceSelected,
              onHovered: onChoiceHovered,
            ),
          ),
        if (!waiting && state.isLineComplete && theme.continueHint != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                theme.continueHintBuilder?.call(
                      context,
                      theme.continueHint!,
                      theme.continueHintStyle,
                    ) ??
                    Text(theme.continueHint!, style: theme.continueHintStyle),
                const SizedBox(width: 4),
                Icon(
                  Icons.arrow_forward,
                  color: theme.continueHintStyle.color,
                  size: 12,
                ),
              ],
            ),
          ),
        if (footer case final footer?)
          Padding(
            key: footerKey,
            padding: EdgeInsets.only(top: theme.footerSpacing),
            child: DefaultTextStyle.merge(
              style: theme.footerStyle ?? theme.continueHintStyle,
              child: footer,
            ),
          ),
      ],
    );

    return GestureDetector(
      key: boxKey,
      behavior: HitTestBehavior.opaque,
      onTap: waiting ? null : onAdvance,
      child: theme.frame(
        context,
        ConstrainedBox(
          constraints: BoxConstraints(minHeight: theme.contentMinHeight),
          child: portrait == null
              // Full width where the width is bounded (Align shrinks to the
              // content only where it isn't), as tall as the content.
              ? Align(
                  alignment: AlignmentDirectional.topStart,
                  heightFactor: 1,
                  child: content,
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    portrait,
                    const SizedBox(width: 12),
                    Expanded(child: content),
                  ],
                ),
        ),
      ),
    );
  }

  /// [style] for the untyped rest of a line: laid out alike, drawn
  /// transparent (shadows, decorations and backgrounds included).
  static TextStyle _untyped(TextStyle style) {
    const clear = Color(0x00000000);
    return TextStyle(
      color: style.foreground == null ? clear : null,
      foreground: style.foreground == null ? null : (Paint()..color = clear),
      backgroundColor: style.backgroundColor == null ? null : clear,
      background: style.background == null ? null : (Paint()..color = clear),
      shadows: const [],
      decorationColor: clear,
    );
  }
}

/// A vertical list of options with one highlighted ([cursorIndex]); tapping
/// an option reports its index through [onSelected], and a pointer moving
/// onto one through [onHovered] (send `DialogueCursorSet` to highlight it).
/// Used by [DialogueBoxWidget] and reusable for any dialogue-styled prompt.
class DialogueChoiceList extends StatelessWidget {
  final List<String> options;
  final int cursorIndex;
  final DialogueBoxTheme theme;
  final ValueChanged<int>? onSelected;
  final ValueChanged<int>? onHovered;

  const DialogueChoiceList({
    super.key,
    required this.options,
    required this.cursorIndex,
    this.theme = const DialogueBoxTheme(),
    this.onSelected,
    this.onHovered,
  });

  /// Key of option [index]'s tap target.
  static Key optionKey(int index) => ValueKey('dialogue-choice-$index');

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < options.length; i++)
          MouseRegion(
            // The pointer keeps whatever cursor the app shows.
            cursor: MouseCursor.defer,
            onEnter: onHovered == null ? null : (_) => onHovered!(i),
            child: GestureDetector(
              key: optionKey(i),
              behavior: HitTestBehavior.opaque,
              onTap: onSelected == null ? null : () => onSelected!(i),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 12,
                ),
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: i == cursorIndex
                      ? theme.selectedChoiceFill
                      : Colors.transparent,
                  border: Border.all(
                    color: i == cursorIndex
                        ? theme.selectedChoiceBorderColor
                        : theme.choiceBorderColor,
                    width: 2,
                  ),
                ),
                child: Row(
                  children: [
                    if (i == cursorIndex)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Icon(
                          Icons.arrow_right,
                          color: theme.choiceCursorColor,
                          size: 16,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        options[i],
                        style: i == cursorIndex
                            ? theme.selectedChoiceStyle
                            : theme.choiceStyle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
