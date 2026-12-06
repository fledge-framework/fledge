import 'package:fledge_net/fledge_net.dart';

import 'steam.dart';
import 'transport.dart';

/// Hosting and joining a fledge_net session through a Steam lobby, the way
/// players expect: the host opens a lobby, invites friends from the Steam
/// overlay, and friends join by accepting the invite or picking "Join Game"
/// in their friends list, even when the game isn't running yet.
///
/// ```dart
/// final coop = SteamCoop(steam, steam);
/// // Host:
/// await coop.host(session);
/// coop.invite();
/// // Friend, from an invite (running), or from launch arguments:
/// steam.lobbyJoinRequests.listen((lobby) => coop.join(session, lobby));
/// final pending = Steam.lobbyFromArgs(args);
/// if (pending != null) await coop.join(session, pending);
/// ```
///
/// The lobby only carries who the host is ([hostKey]) and, given a
/// [version], which build hosts it ([versionKey]); the game itself runs
/// over [SteamTransport], and who may join is still the host's handshake's
/// decision (password, identity verifier).
class SteamCoop {
  SteamCoop(this.lobbies, this.networking, {this.version, this.friends});

  /// Lobbies, invites and rich presence (the [Steam] object).
  final SteamMatchmaking lobbies;

  /// Datagrams between Steam users (the same [Steam] object).
  final SteamNetworking networking;

  /// Lobby data key naming the host: `steam:<SteamID64>`.
  static const hostKey = 'fledge_host';

  /// Lobby data key naming the build that hosts the lobby ([version]).
  static const versionKey = 'fledge_version';

  /// [lastError] when a lobby's [versionKey] isn't this build's [version].
  static const versionMismatch = 'Version mismatch';

  /// The host's friends list (the same [Steam] object). Set, a hosted
  /// session only takes joiners [mayJoin] allows: the host's friends and
  /// the players who came in through the lobby (an invite or "Join Game").
  /// Null: [SteamTransport]'s default, which takes sessions from anyone
  /// and leaves the decision to the host's handshake.
  final SteamFriends? friends;

  /// This build, as the game names it (its version string). Set, a hosted
  /// lobby carries it under [versionKey], and [join] turns away a lobby
  /// hosted by any other build (one without the key too) before connecting,
  /// with [lastError] set to [versionMismatch]. Null: no check.
  final String? version;

  /// Why the last [join] failed before the session was asked (a version
  /// mismatch), else null; the session's own failures are in
  /// `session.lastError`.
  String? get lastError => _lastError;
  String? _lastError;

  /// The build hosting [lobby], as its [versionKey] says; empty if it
  /// doesn't say.
  String versionOf(int lobby) => lobbies.lobbyData(lobby, versionKey);

  /// The lobby this player is in, if any.
  int? get lobby => _lobby;
  int? _lobby;

  /// The rich presence `connect` string that lets friends join [lobby]
  /// from their friends list (Steam launches the game with it as
  /// arguments when it isn't running).
  static String connectString(int lobby) => '+connect_lobby $lobby';

  /// Whether [steamId] may start a session with this host: it is this user,
  /// is on the host's friends list ([friends]), or is a member of the
  /// lobby being hosted, which is how someone who accepted an invite or
  /// picked "Join Game" arrives (they enter the lobby before they connect).
  /// Anyone else is refused, however they learned the host's SteamID: their
  /// datagrams are never delivered.
  ///
  /// Always false without [friends], so a [SteamCoop] that was not given
  /// the friends list does not filter (see [host]).
  ///
  /// Decided when asked, so a player who left the lobby, or was unfriended,
  /// can't start a new session; one already connected stays until they
  /// leave.
  bool mayJoin(int steamId) {
    final friends = this.friends;
    if (friends == null) return false;
    if (steamId == lobbies.localSteamId) return true;
    if (friends.isFriend(steamId)) return true;
    final lobby = _lobby;
    return lobby != null && lobbies.lobbyMembers(lobby).contains(steamId);
  }

  /// Opens a lobby of [type] for up to [maxPlayers], starts hosting
  /// [session] over Steam (or [transport]), and advertises it so friends
  /// can "Join Game". Returns the lobby id.
  ///
  /// Given [friends], the default transport refuses sessions from anyone
  /// [mayJoin] doesn't allow. A [transport] passed in is used as is, with
  /// its own `acceptSession`.
  Future<int> host(
    NetworkSession session, {
    LobbyType type = LobbyType.friendsOnly,
    int maxPlayers = 4,
    Transport? transport,
  }) async {
    final id = await lobbies.createLobby(type, maxPlayers);
    _lobby = id;
    lobbies.setLobbyData(id, hostKey, '$steamScheme:${lobbies.localSteamId}');
    if (version case final version?) {
      lobbies.setLobbyData(id, versionKey, version);
    }
    try {
      await session.host(
        transport:
            transport ??
            SteamTransport(
              networking,
              acceptSession: friends == null ? null : mayJoin,
            ),
      );
    } catch (_) {
      leave();
      rethrow;
    }
    lobbies.setRichPresence('connect', connectString(id));
    return id;
  }

  /// Opens the Steam overlay to invite friends to the hosted lobby.
  void invite() {
    final id = _lobby;
    if (id == null) throw StateError('Not in a lobby: host first');
    lobbies.openInviteDialog(id);
  }

  /// Enters [lobby], finds its host and joins their [session] over Steam
  /// (or [transport]). Resolves to whether the session accepted; on failure
  /// the lobby is left again and [lastError] (a lobby hosted by another
  /// build, given a [version]) or else `session.lastError` says why.
  Future<bool> join(
    NetworkSession session,
    int lobby, {
    Transport? transport,
  }) async {
    _lastError = null;
    await lobbies.joinLobby(lobby);
    _lobby = lobby;
    if (version != null && versionOf(lobby) != version) {
      _lastError = versionMismatch;
      leave();
      return false;
    }
    final host = hostOf(lobby);
    final bool joined;
    try {
      joined = await session.join(
        host,
        0,
        transport: transport ?? SteamTransport(networking),
      );
    } catch (_) {
      // For example a session that is already running: don't stay in the
      // lobby we just joined.
      leave();
      rethrow;
    }
    if (!joined) {
      leave();
      return false;
    }
    lobbies.setRichPresence('connect', connectString(lobby));
    return true;
  }

  /// The host of [lobby] as a join address (`steam:<SteamID64>`): what the
  /// host advertised in [hostKey], or else the lobby's owner.
  String hostOf(int lobby) {
    final advertised = lobbies.lobbyData(lobby, hostKey);
    if (steamIdOf(advertised) != null) return advertised;
    return '$steamScheme:${lobbies.lobbyOwner(lobby)}';
  }

  /// Leaves the lobby and stops advertising it. The session is the
  /// caller's to close.
  void leave() {
    final id = _lobby;
    if (id == null) return;
    _lobby = null;
    lobbies
      ..leaveLobby(id)
      ..setRichPresence('connect', null);
  }
}
