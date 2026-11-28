// A reliable message the client can't apply is dropped on its own: the rest
// of its packet still applies, and nothing throws into the client's tick.
import 'dart:typed_data';

import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_net/fledge_net.dart';
import 'package:test/test.dart';

import '../support/replication_harness.dart';

/// Health whose decoder throws a non-format error for [poison]: a codec bug
/// on the client, or a value it can't take.
const poison = 13;

final _touchyHealth = NetCodec<Health>.of(
  encode: (h, out) => out.writeVarUint(h.hp),
  decode: (r) {
    final hp = r.readVarUint();
    if (hp == poison) throw StateError('cannot take $poison');
    return Health(hp);
  },
);

/// Two chunks of bytes; a chunk starting with [poison] throws on decode.
class Cells {
  final Uint8List bytes = Uint8List(2);
  final ChunkVersions versions = ChunkVersions();

  void set(int chunk, int value) {
    bytes[chunk] = value;
    versions.bump(chunk);
  }
}

class _TouchyCellsCodec extends ResourceCodec<Cells> {
  const _TouchyCellsCodec();

  @override
  int chunkCount(Cells cells) => 2;

  @override
  int chunkVersion(Cells cells, int chunk) => cells.versions.of(chunk);

  @override
  void encodeChunk(Cells cells, int chunk, PacketBuilder out) =>
      out.writeByte(cells.bytes[chunk]);

  @override
  void decodeChunk(Cells cells, int chunk, PacketReader input) {
    final value = input.readByte();
    if (value == poison) throw StateError('cannot take $poison');
    cells.bytes[chunk] = value;
  }
}

ReplicationRegistry _registry() => ReplicationRegistry()
  ..component<Pos>('pos', posCodec)
  ..component<Health>('health', _touchyHealth)
  ..input<Move>(moveCodec)
  ..rpc<Emote>('emote', emoteCodec)
  ..resource<Cells>('cells', const _TouchyCellsCodec(), create: Cells.new);

void main() {
  setUp(ComponentId.resetRegistry);

  test('a spawn that will not decode is dropped alone; the next one in the '
      'same packet still arrives, and no half-made entity is left', () async {
    final bed = NetTestbed(registry: _registry);
    final host = await bed.startHost(vehicle: false);
    final client = await bed.addClient();
    await bed.frames(5);
    final before = client.world.query1<NetworkIdentity>().iter().length;

    // Both spawned in one host tick: their spawn messages travel together.
    host.world.spawn()
      ..insert(Replicated(alwaysRelevant: true))
      ..insert(const Pos(1, 0))
      ..insert(const Health(poison));
    host.world.spawn()
      ..insert(Replicated(alwaysRelevant: true))
      ..insert(const Pos(2, 0))
      ..insert(const Health(7));
    await bed.frames(10);

    final healths = [
      for (final (_, h) in client.world.query1<Health>().iter()) h.hp,
    ];
    expect(healths, [7]);
    expect(
      client.world.query1<NetworkIdentity>().iter().length,
      before + 1,
      reason: 'nothing spawned for the message that failed',
    );
    expect(NetTestbed.session(client).stats.malformedMessages, 1);
    expect(NetTestbed.session(client).isActive, isTrue);
    await bed.dispose();
  });

  test('a resource chunk that will not decode is dropped alone; the other '
      'chunk still applies', () async {
    final bed = NetTestbed(registry: _registry);
    final host = await bed.startHost(vehicle: false);
    host.world.insertResource(Cells());
    final client = await bed.addClient();
    await bed.frames(5);

    host.world.getResource<Cells>()!
      ..set(0, poison)
      ..set(1, 5);
    await bed.frames(10);

    final cells = client.world.getResource<Cells>()!;
    expect(cells.bytes[1], 5);
    expect(cells.bytes[0], 0);
    expect(
      NetTestbed.session(client).stats.malformedMessages,
      greaterThanOrEqualTo(1),
    );
    expect(NetTestbed.session(client).isActive, isTrue);
    await bed.dispose();
  });
}
