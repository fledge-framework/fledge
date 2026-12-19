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

/// Where [DialogueBoxWidget] draws a pending choice's options.
enum DialogueChoicePlacement {
  /// In the line's box, under the line: the box grows while they're up.
  inside,

  /// In a box of their own, framed like the line's
  /// ([DialogueBoxTheme.frame]), directly above it, so the line's box keeps
  /// one size whether or not a choice is pending.
  above,
}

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

  /// Where a pending choice's options are drawn.
  final DialogueChoicePlacement choicePlacement;

  /// Space between the options' own box and the line's, with
  /// [DialogueChoicePlacement.above].
  final double choiceBoxSpacing;

  /// Multiplies every length the box draws itself: the text styles' font
  /// sizes (and letter spacing), [contentPadding], [textMinHeight],
  /// [footerSpacing], [choiceBoxSpacing], the default frame's border and the
  /// box's own gaps, icons and option padding. For an interface-size
  /// setting: pick a scale that keeps the lengths in use on whole physical
  /// pixels if the game is pixel art. Widgets the game supplies (a custom
  /// [frameBuilder], portraits, the header's trailing widget, the footer)
  /// are its own to size, and so is [contentMinHeight] (it matches the
  /// portrait); [continueHintBuilder] and the footer's default style get the
  /// scaled style.
  final double scale;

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
    this.choicePlacement = DialogueChoicePlacement.inside,
    this.choiceBoxSpacing = 8,
    this.scale = 1,
  });

  /// [length] at [scale].
  double scaled(double length) => length * scale;

  /// [style] at [scale]: its font size (14, Flutter's default, if unset)
  /// and letter spacing multiplied.
  TextStyle scaledStyle(TextStyle style) {
    if (scale == 1) return style;
    return style.copyWith(
      fontSize: (style.fontSize ?? 14) * scale,
      letterSpacing: style.letterSpacing == null
          ? null
          : style.letterSpacing! * scale,
    );
  }

  Widget frame(BuildContext context, Widget child) {
    final custom = frameBuilder;
    if (custom != null) return custom(context, child);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor,
        border: Border.all(color: borderColor, width: scaled(2)),
      ),
      child: Padding(padding: contentPadding * scale, child: child),
    );
  }
}

/// The base dialogue box: the current line (typed so far) with its speaker
/// and optional portrait, the pending choice's options with the highlight
/// (in the box, or in a box of their own above it:
/// [DialogueBoxTheme.choicePlacement]), a continue hint, and an optional
/// [footer] the game supplies.
///
/// The box keeps one size while a line types: the whole line is laid out
/// from its first letter (the untyped rest drawn transparent), the continue
/// hint's row is kept (drawn only once the line is typed), and the box
/// fills the width it's given, portrait or not, as long as that width is
/// bounded. [DialogueBoxTheme.contentMinHeight] evens out the height of
/// lines with and without a portrait. Options above the box need a bounded
/// width (they fill it, as the box does).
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

  /// Key of the options' own box ([DialogueChoicePlacement.above]).
  static const Key choiceBoxKey = ValueKey('dialogue-choice-box');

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
    final options = waiting && state.choices.isNotEmpty
        ? DialogueChoiceList(
            options: [for (final choice in state.choices) choice.text],
            cursorIndex: state.cursorIndex,
            theme: theme,
            onSelected: onChoiceSelected,
            onHovered: onChoiceHovered,
          )
        : null;
    final above = theme.choicePlacement == DialogueChoicePlacement.above;
    final textStyle = theme.scaledStyle(theme.textStyle);
    final hintStyle = theme.scaledStyle(theme.continueHintStyle);
    final hint = theme.continueHint;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (speaker != null || headerTrailing != null) ...[
          Row(
            children: [
              if (speaker != null)
                Text(
                  speaker,
                  key: speakerKey,
                  style: theme.scaledStyle(theme.speakerStyle),
                ),
              const Spacer(),
              ?headerTrailing,
            ],
          ),
          SizedBox(height: theme.scaled(8)),
        ],
        ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: theme.scaled(theme.textMinHeight),
          ),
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
                    style: _untyped(textStyle),
                  ),
              ],
            ),
            key: textKey,
            style: textStyle,
          ),
        ),
        if (options != null && !above)
          Padding(
            padding: EdgeInsets.only(top: theme.scaled(12)),
            child: options,
          ),
        // The hint's row is kept while the line types (and, with the
        // options in their own box, while they're up), so the box doesn't
        // grow when it shows.
        if (hint != null && (!waiting || above))
          Padding(
            padding: EdgeInsets.only(top: theme.scaled(8)),
            child: Visibility(
              visible: !waiting && state.isLineComplete,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  theme.continueHintBuilder?.call(context, hint, hintStyle) ??
                      Text(hint, style: hintStyle),
                  SizedBox(width: theme.scaled(4)),
                  Icon(
                    Icons.arrow_forward,
                    color: hintStyle.color,
                    size: theme.scaled(12),
                  ),
                ],
              ),
            ),
          ),
        if (footer case final footer?)
          Padding(
            key: footerKey,
            padding: EdgeInsets.only(top: theme.scaled(theme.footerSpacing)),
            child: DefaultTextStyle.merge(
              style: theme.scaledStyle(
                theme.footerStyle ?? theme.continueHintStyle,
              ),
              child: footer,
            ),
          ),
      ],
    );

    final box = GestureDetector(
      key: boxKey,
      behavior: HitTestBehavior.opaque,
      onTap: waiting ? null : onAdvance,
      child: theme.frame(
        context,
        ConstrainedBox(
          constraints: BoxConstraints(
            // Not scaled: it matches the portrait, which the game sizes.
            minHeight: theme.contentMinHeight,
          ),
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
                    SizedBox(width: theme.scaled(12)),
                    Expanded(child: content),
                  ],
                ),
        ),
      ),
    );
    if (options == null || !above) return box;
    // The options in their own box above the line's, which keeps its size.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyedSubtree(key: choiceBoxKey, child: theme.frame(context, options)),
        SizedBox(height: theme.scaled(theme.choiceBoxSpacing)),
        box,
      ],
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
      mainAxisSize: MainAxisSize.min,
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
                padding: EdgeInsets.symmetric(
                  vertical: theme.scaled(8),
                  horizontal: theme.scaled(12),
                ),
                // Space between options, none under the last (its box's
                // own padding is there).
                margin: EdgeInsets.only(
                  bottom: i == options.length - 1 ? 0 : theme.scaled(4),
                ),
                decoration: BoxDecoration(
                  color: i == cursorIndex
                      ? theme.selectedChoiceFill
                      : Colors.transparent,
                  border: Border.all(
                    color: i == cursorIndex
                        ? theme.selectedChoiceBorderColor
                        : theme.choiceBorderColor,
                    width: theme.scaled(2),
                  ),
                ),
                child: Row(
                  children: [
                    if (i == cursorIndex)
                      Padding(
                        padding: EdgeInsets.only(right: theme.scaled(8)),
                        child: Icon(
                          Icons.arrow_right,
                          color: theme.choiceCursorColor,
                          size: theme.scaled(16),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        options[i],
                        style: theme.scaledStyle(
                          i == cursorIndex
                              ? theme.selectedChoiceStyle
                              : theme.choiceStyle,
                        ),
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
