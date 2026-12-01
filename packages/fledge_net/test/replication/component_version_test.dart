// A component registered with a `version` is encoded only when its version
// changes or it's replaced by another value; otherwise the host reuses its
// last bytes.
import 'package:fledge_ecs/fledge_ecs.dart';
import 'package:fledge_net/fledge_net.dart';
import 'package:test/test.dart';

import '../support/replication_harness.dart';

/// A large component that changes rarely, with its own change counter.
class Notebook {
  Notebook(this.text, {this.rev = 0});

  String text;
  int rev;
}

/// How many times the host encoded a notebook.
int _encodes = 0;

final _notebookCodec = NetCodec<Notebook>.of(
  encode: (n, out) {
    _encodes++;
    out.writeString(n.text);
  },
  decode: (r) => Notebook(r.readString()),
);

ReplicationRegistry Function() _registry({required bool versioned}) =>
    () => buildRegistry(predict: false)
      ..component<Notebook>(
        'notebook',
        _notebookCodec,
        version: versioned ? (n) => n.rev : null,
      );

void main() {
  setUp(() {
    ComponentId.resetRegistry();
    _encodes = 0;
  });

  Future<(NetTestbed, App, App, Entity)> start({
    required bool versioned,
  }) async {
    final bed = NetTestbed(registry: _registry(versioned: versioned));
    final host = await bed.startHost();
    final client = await bed.addClient();
    final spawned = host.world.spawn()
      ..insert(Replicated())
      ..insert(const Pos(1, 1))
      ..insert(Notebook('first'));
    await bed.frame();
    final id = netIdOf(host, spawned.entity);
    await bed.runUntil(() {
      final e = entityFor(client, id);
      return e != null && client.world.get<Notebook>(e)?.text == 'first';
    }, what: 'the client gets the notebook');
    return (bed, host, client, spawned.entity);
  }

  String? textOn(App client, App host, Entity entity) {
    final e = entityFor(client, netIdOf(host, entity));
    return e == null ? null : client.world.get<Notebook>(e)?.text;
  }

  test('an unchanged versioned component is not encoded again', () async {
    final (bed, host, client, entity) = await start(versioned: true);
    final before = _encodes;
    await bed.frames(20);
    expect(_encodes, before, reason: 'same value, same version');

    // Changed, with its version: encoded once, and the client sees it.
    host.world.get<Notebook>(entity)!
      ..text = 'second'
      ..rev = 1;
    await bed.runUntil(
      () => textOn(client, host, entity) == 'second',
      what: 'the change arrives',
    );
    expect(_encodes, before + 1);
    await bed.frames(20);
    expect(_encodes, before + 1);

    // Replaced by another value at the same version: encoded again.
    host.world.insert(entity, Notebook('third', rev: 1));
    await bed.runUntil(
      () => textOn(client, host, entity) == 'third',
      what: 'the replacement arrives',
    );
    expect(_encodes, before + 2);

    // Removed and given back: encoded again.
    host.world.remove<Notebook>(entity);
    await bed.frames(5);
    host.world.insert(entity, Notebook('fourth', rev: 1));
    await bed.runUntil(
      () => textOn(client, host, entity) == 'fourth',
      what: 'the returned notebook arrives',
    );
  });

  test('without a version it is encoded every send pass', () async {
    final (bed, _, _, _) = await start(versioned: false);
    final before = _encodes;
    await bed.frames(20);
    expect(_encodes, greaterThan(before));
  });
}
