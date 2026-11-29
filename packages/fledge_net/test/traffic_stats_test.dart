import 'dart:typed_data';

import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_net/fledge_net.dart';
import 'package:test/test.dart';

import 'support/replication_harness.dart';

void main() {
  group('NetworkHost and NetworkClient count their traffic', () {
    test('both ends agree on every byte once the link is idle', () async {
      final clock = ManualNetClock(0);
      final net = LoopbackNetwork(
        latency: const Duration(milliseconds: 20),
        clock: clock,
      );
      final host = NetworkHost(
        transport: net.createTransport(),
        clock: clock,
        pingInterval: const Duration(milliseconds: 100),
      );
      final client = NetworkClient(
        transport: net.createTransport(),
        clock: clock,
        pingInterval: const Duration(milliseconds: 100),
      );
      await host.start(7777);
      final connecting = client.connect('127.0.0.1', 7777);
      await net.advance(const Duration(milliseconds: 40));
      expect(await connecting, isTrue);

      for (var i = 0; i < 50; i++) {
        host.update();
        client.update();
        await net.advance(const Duration(milliseconds: 10));
      }
      await host.broadcast(PacketType.custom, Uint8List(300));
      await client.send(PacketType.custom, Uint8List(120));
      // Let everything in flight land, sending nothing new.
      await net.advance(const Duration(milliseconds: 100));

      final peer = host.peers.single;
      expect(client.bytesSent, greaterThan(120));
      expect(client.packetsSent, greaterThan(1));
      // The host received everything the client sent (its first connect
      // attempt included, which came before the peer existed).
      expect(host.bytesReceived, client.bytesSent);
      expect(host.packetsReceived, client.packetsSent);
      expect(peer.bytesReceived, lessThan(client.bytesSent));
      expect(peer.bytesReceived, greaterThan(120));
      // Everything the host sent went to its one peer.
      expect(client.bytesReceived, peer.bytesSent);
      expect(client.packetsReceived, peer.packetsSent);
      expect(host.bytesSent, peer.bytesSent);
      expect(peer.bytesSent, greaterThan(300));

      await client.disconnect();
      await host.stop();
    });
  });

  group('NetworkSession traffic and reliable backlog', () {
    setUp(ComponentId.resetRegistry);

    test('offline, every reading is 0', () {
      final session = NetworkSession(
        config: NetworkConfig(),
        registry: ReplicationRegistry(),
      );
      expect(session.bytesSent(), 0);
      expect(session.bytesReceived(), 0);
      expect(session.bytesSent(3), 0);
      expect(session.reliableBacklog(), 0);
      expect(session.reliableBacklogBytes(), 0);
    });

    test('bytes per peer, totals, and a backlog that drains', () async {
      final bed = NetTestbed(latency: const Duration(milliseconds: 20));
      final hostApp = await bed.startHost();
      final clientApp = await bed.addClient();
      await bed.frames(30);
      final host = NetTestbed.session(hostApp);
      final client = NetTestbed.session(clientApp);
      final peerId = client.localPeerId!;

      expect(host.bytesSent(peerId), greaterThan(0));
      expect(host.bytesReceived(peerId), greaterThan(0));
      expect(host.bytesSent(), greaterThanOrEqualTo(host.bytesSent(peerId)));
      expect(
        host.bytesReceived(),
        greaterThanOrEqualTo(host.bytesReceived(peerId)),
      );
      expect(client.bytesSent(), greaterThan(0));
      expect(client.bytesReceived(), greaterThan(0));
      expect(host.bytesSent(peerId + 100), 0);
      expect(host.reliableBacklog(peerId), 0);
      expect(host.reliableBacklogBytes(peerId), 0);

      // The client stalls, so nothing the host sends reliably is
      // acknowledged: a new entity's spawn waits in the backlog.
      bed.paused.add(clientApp);
      hostApp.world.spawn()
        ..insert(Replicated(alwaysRelevant: true))
        ..insert(const Pos(4, 4))
        ..insert(const Health(10));
      await bed.frames(5);
      expect(host.reliableBacklog(peerId), greaterThan(0));
      expect(host.reliableBacklogBytes(peerId), greaterThan(0));
      expect(host.reliableBacklog(), host.reliableBacklog(peerId));

      bed.paused.remove(clientApp);
      await bed.frames(30);
      expect(host.reliableBacklog(peerId), 0);
      expect(host.reliableBacklogBytes(), 0);
      expect(client.reliableBacklog(), 0);
      await bed.dispose();
    });
  });
}
