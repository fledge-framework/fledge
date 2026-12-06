import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_net/fledge_net.dart';
import 'package:fledge_net_steam/fledge_net_steam.dart';
import 'package:test/test.dart';

import 'fake_steam.dart';

const hostId = 76561198000000001;
const friendId = 76561198000000002;
const invitedId = 76561198000000003;
const strangerId = 76561198000000004;

/// Who may start a session with a host: its friends, and whoever came in
/// through its lobby (an invite or "Join Game"); nobody else.
void main() {
  late FakeSteamNetwork net;
  final apps = <App>[];

  setUp(() {
    net = FakeSteamNetwork();
    net.user(hostId).friends.add(friendId);
  });

  tearDown(() async {
    for (final app in apps) {
      await app.world.getResource<NetworkSession>()!.close();
    }
    apps.clear();
  });

  NetworkSession session(int steamId) {
    final config = NetworkConfig(
      identityProvider: SteamIdentityProvider(net.user(steamId)),
      identityVerifier: const SteamIdentityVerifier(),
      // A refused session never answers, so a refused join gives up soon.
      connectionTimeout: const Duration(seconds: 1),
    );
    final app = App()
      ..insertResource(config.fixedTimestep())
      ..addPlugin(
        NetworkPlugin(config: config, replication: ReplicationRegistry()),
      );
    apps.add(app);
    return app.world.getResource<NetworkSession>()!;
  }

  SteamCoop coop(int steamId, {bool withFriends = true}) => SteamCoop(
    net.user(steamId),
    net.user(steamId),
    friends: withFriends ? net.user(steamId) : null,
  );

  group('SteamCoop.mayJoin', () {
    test('a friend of the host is allowed, in the lobby or not', () async {
      final host = coop(hostId);
      expect(host.mayJoin(friendId), isTrue, reason: 'before hosting');
      final lobby = await host.host(session(hostId));
      expect(net.lobbies[lobby]!.members, [hostId]);
      expect(host.mayJoin(friendId), isTrue, reason: 'friend, not in lobby');
    });

    test('someone in the lobby who is not a friend is allowed '
        '(an invite or Join Game)', () async {
      final host = coop(hostId);
      final lobby = await host.host(session(hostId));
      expect(host.mayJoin(invitedId), isFalse, reason: 'not in yet');
      await net.user(invitedId).joinLobby(lobby);
      expect(host.mayJoin(invitedId), isTrue);
    });

    test('a non-friend who is not in the lobby is refused, host SteamID '
        'or not', () async {
      final host = coop(hostId);
      expect(host.mayJoin(strangerId), isFalse, reason: 'before hosting');
      await host.host(session(hostId));
      expect(host.mayJoin(strangerId), isFalse);
    });

    test('this user is allowed', () async {
      final host = coop(hostId);
      await host.host(session(hostId));
      expect(host.mayJoin(hostId), isTrue);
    });

    test('someone who left the lobby is refused again', () async {
      final host = coop(hostId);
      final lobby = await host.host(session(hostId));
      await net.user(invitedId).joinLobby(lobby);
      net.user(invitedId).leaveLobby(lobby);
      expect(host.mayJoin(invitedId), isFalse);
    });

    test('an unfriended player is refused a new session', () async {
      final host = coop(hostId);
      await host.host(session(hostId));
      net.user(hostId).friends.remove(friendId);
      expect(host.mayJoin(friendId), isFalse);
    });

    test('after the host leaves its lobby, only friends are allowed', () async {
      final host = coop(hostId);
      final lobby = await host.host(session(hostId));
      await net.user(invitedId).joinLobby(lobby);
      host.leave();
      expect(host.mayJoin(invitedId), isFalse);
      expect(host.mayJoin(friendId), isTrue);
    });

    test('without a friends list nothing is filtered by mayJoin', () {
      expect(coop(hostId, withFriends: false).mayJoin(friendId), isFalse);
    });
  });

  group('a hosted colony with a friends list', () {
    test('a friend joins through the lobby', () async {
      final hostSession = session(hostId);
      final lobby = await coop(hostId).host(hostSession);
      final joined = await coop(
        friendId,
      ).join(session(friendId), lobby).timeout(const Duration(seconds: 5));
      expect(joined, isTrue);
      expect(hostSession.peerFor('steam:$friendId'), isNotNull);
    });

    test('a non-friend who joins the lobby (an invite) connects', () async {
      final hostSession = session(hostId);
      final lobby = await coop(hostId).host(hostSession);
      final joined = await coop(
        invitedId,
      ).join(session(invitedId), lobby).timeout(const Duration(seconds: 5));
      expect(joined, isTrue);
      expect(hostSession.peerFor('steam:$invitedId'), isNotNull);
    });

    test('a non-friend who has the host SteamID and dials it directly is '
        'refused, and the host sees nothing of them', () async {
      final hostSession = session(hostId);
      await coop(hostId).host(hostSession);
      final stranger = session(strangerId);
      final joined = await stranger
          .join(
            'steam:$hostId',
            0,
            transport: SteamTransport(net.user(strangerId)),
          )
          .timeout(const Duration(seconds: 15));
      expect(joined, isFalse);
      expect(hostSession.peerFor('steam:$strangerId'), isNull);
      expect(net.user(hostId).closed, contains(strangerId));
    });

    test(
      'a friend who dials the host directly, with no lobby, connects',
      () async {
        final hostSession = session(hostId);
        await coop(hostId).host(hostSession);
        final joined = await session(friendId)
            .join(
              'steam:$hostId',
              0,
              transport: SteamTransport(net.user(friendId)),
            )
            .timeout(const Duration(seconds: 5));
        expect(joined, isTrue);
        expect(hostSession.peerFor('steam:$friendId'), isNotNull);
      },
    );

    test('without a friends list the host still takes sessions from anyone '
        '(the handshake decides)', () async {
      final hostSession = session(hostId);
      await coop(hostId, withFriends: false).host(hostSession);
      final joined = await session(strangerId)
          .join(
            'steam:$hostId',
            0,
            transport: SteamTransport(net.user(strangerId)),
          )
          .timeout(const Duration(seconds: 5));
      expect(joined, isTrue);
    });
  });
}
