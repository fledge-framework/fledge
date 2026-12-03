import 'dart:math' as math;

/// What a dialogue has said before: how often each line of a [LineGroup]
/// has been seen, which `<<once>>` blocks have played, and how often each
/// node has been visited (`visited()`, `visited_count()`).
///
/// The runner reads and writes it as it goes. [MemoryLineHistory] keeps it
/// for as long as the object lives; a game that wants it to outlast the
/// session (per save, per player) implements this and provides it as a
/// resource (`DialogueStartSystem` hands it to each runner).
abstract class LineHistory {
  /// How often the line [key] has been said.
  int seen(String key);

  /// The line [key] was said once more.
  void markSeen(String key);

  /// Whether the once block [key] has played.
  bool onceDone(String key);

  /// The once block [key] has played.
  void markOnce(String key);

  /// How often node [node] has been visited: started and left again.
  int visits(String node);

  /// Node [node] was left once more.
  void markVisit(String node);
}

/// The random numbers dialogue uses (line groups' ties, `dice()`), as a
/// resource: a game that seeds its gameplay provides one, and
/// `DialogueStartSystem` hands it to each runner. Without it each runner
/// draws unseeded.
class DialogueRandom {
  DialogueRandom(this.random);

  final math.Random random;
}

/// A [LineHistory] in memory: the default, forgotten with the object.
class MemoryLineHistory implements LineHistory {
  final Map<String, int> _seen = {};
  final Set<String> _once = {};
  final Map<String, int> _visits = {};

  @override
  int seen(String key) => _seen[key] ?? 0;

  @override
  void markSeen(String key) => _seen[key] = seen(key) + 1;

  @override
  bool onceDone(String key) => _once.contains(key);

  @override
  void markOnce(String key) => _once.add(key);

  @override
  int visits(String node) => _visits[node] ?? 0;

  @override
  void markVisit(String node) => _visits[node] = visits(node) + 1;
}
