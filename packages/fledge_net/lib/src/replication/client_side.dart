part of 'session.dart';

class _ClientEntity {
  final int netId;
  final Entity entity;
  int owner;
  int parent = 0;
  int lastStateTick;

  _ClientEntity(this.netId, this.entity, this.owner, this.lastStateTick);
}

/// Server-tick-keyed samples of one interpolated component.
class _InterpBuffer {
  final SplayTreeMap<int, Object?> samples = SplayTreeMap();

  // Segment of the last extrapolation (values at ticks _exLo/_exHi, kept
  // by value so eviction cannot lose them), extrapolated up to _exEnd.
  Object? _exA;
  Object? _exB;
  int _exLo = 0;
  int _exHi = 1;
  double _exEnd = 0;
  bool _extrapolating = false;

  // During a blend the extrapolated path is followed uncapped, shifted
  // back by the time it was held at the cap (so it resumes from where the
  // entity is shown, at the extrapolated velocity).
  double _exShift = 0;

  /// Render tick at which the blend from the extrapolated path back onto
  /// the interpolated one started (null: no blend in progress).
  double? _blendStart;

  void add(int tick, Object? value) {
    samples[tick] = value;
    while (samples.length > 64) {
      samples.remove(samples.firstKey());
    }
  }

  /// A late (reordered) sample: fill a gap if it can still be rendered.
  void addLate(int tick, Object? value) {
    if (samples.isEmpty || samples.containsKey(tick)) return;
    if (tick <= samples.firstKey()!) return; // already rendered past it
    add(tick, value);
  }

  /// Value at fractional server tick [at].
  ///
  /// Inside the buffered range: interpolated between the samples around
  /// [at]. Past the newest sample (starvation: late or lost snapshots):
  /// extrapolated along the newest segment for at most [maxExtrapTicks],
  /// then held. Once samples cover [at] again the result blends from the
  /// extrapolated path to the interpolated one over [blendTicks], so a
  /// wrong extrapolation is corrected without a jump.
  Object? sample(
    double at,
    ComponentReplicator<Object?> c, {
    double maxExtrapTicks = 0,
    double blendTicks = 1,
  }) {
    final first = samples.firstKey()!;
    final last = samples.lastKey()!;
    if (at <= first) return samples[first];
    if (at >= last) {
      final lo = samples.lastKeyBefore(last);
      if (lo == null || maxExtrapTicks <= 0) {
        _extrapolating = false;
        _blendStart = null;
        return samples[last];
      }
      _exA = samples[lo];
      _exB = samples[last];
      _exLo = lo;
      _exHi = last;
      _exEnd = last + maxExtrapTicks;
      _extrapolating = true;
      _blendStart = null;
      return _extrapolated(at < _exEnd ? at : _exEnd, c);
    }
    final floor = at.floor();
    final lo = samples.containsKey(floor)
        ? floor
        : samples.lastKeyBefore(floor)!;
    final hi = samples.firstKeyAfter(lo)!;
    // Drop samples that can no longer be needed.
    while (samples.firstKey()! < lo) {
      samples.remove(samples.firstKey());
    }
    final value = c.lerp(samples[lo], samples[hi], (at - lo) / (hi - lo));
    if (_extrapolating) {
      _extrapolating = false;
      _blendStart = at;
      // Blend source: the extrapolated path, continued past the cap but
      // shifted by however long it was held there, so it starts exactly
      // where the entity is shown and keeps moving (bounded: the blend
      // lasts blendTicks).
      _exShift = at > _exEnd ? at - _exEnd : 0;
    }
    final start = _blendStart;
    if (start == null) return value;
    final b = (at - start) / blendTicks;
    if (b >= 1 || b < 0) {
      _blendStart = null;
      return value;
    }
    return c.lerp(_extrapolated(at - _exShift, c), value, b);
  }

  /// Extrapolated segment evaluated at server tick [x].
  Object? _extrapolated(double x, ComponentReplicator<Object?> c) =>
      c.lerp(_exA, _exB, (x - _exLo) / (_exHi - _exLo));
}

/// Prediction bookkeeping for one locally owned entity.
class _TickChunks {
  _TickChunks(this.count);

  final int count;
  final Set<int> chunks = {};
  final Set<int> listed = {};
}

class _Predicted {
  /// tick -> component index -> encoded state after that tick.
  final SplayTreeMap<int, Map<int, Uint8List>> history = SplayTreeMap();

  /// component index -> (server tick, encoded server state).
  final Map<int, (int, Uint8List)> pendingServer = {};

  /// component index -> correction being smoothed for drawing: the old
  /// prediction carried forward with the same inputs, and how much of the
  /// gap to it is left (1 to 0).
  final Map<int, (Object?, double)> ghosts = {};
}

class _ClientSide {
  final NetworkSession session;
  final NetworkClient client;
  final ClientTickSync sync;
  final ReliableChannel channel = ReliableChannel();

  /// Resource chunks from the host (receive only).
  final ReliableChannel bulk = ReliableChannel();

  /// The keys of the replicated resources the host has sent at least one
  /// chunk of ([NetworkSession.hasReceived]).
  final Set<String> received = {};
  final List<StreamSubscription<Object?>> _subs = [];
  final List<HostDataEvent> _inbox = [];
  final List<ProtocolMismatchEvent> _mismatches = [];

  /// Why the connection failed (set from state changes).
  String? failureReason;
  bool _lost = false;
  bool connected = false;
  bool welcomed = false;
  bool _connectedEmitted = false;
  int? peerId;

  // Tick sync handshake.
  int _syncReplies = 0;
  double _bestRtt = double.infinity;
  int _bestServerTick = 0;
  int _bestArrivalMs = 0;
  int? _lastSyncRequestMs;
  int _syncStartMs = 0;
  int _lastResets = 0;

  /// Smooth render timeline for interpolated entities.
  final InterpolationClock renderClock = InterpolationClock();

  final SplayTreeMap<int, _ClientEntity> entities = SplayTreeMap();
  final Map<int, Set<int>> _orphans = {};
  final Map<int, Map<int, _InterpBuffer>> _interp = {};
  final Map<int, _Predicted> _predicted = {};
  final Map<int, SplayTreeMap<int, Uint8List>> _inputHistory = {};
  final Map<int, (Object?, int)> _lastInput = {};
  int ackedInputTick = 0;
  int lastSnapshotTick = 0;
  List<RawInputEntry> _tickInputs = const [];

  /// Queued RPCs: (index, bytes, target entity, explicit target netId).
  final List<(int, Uint8List, Entity?, int?)> _rpcs = [];

  /// Actions sent and not finished with, by sequence number.
  final SplayTreeMap<int, OutstandingAction> _outstanding = SplayTreeMap();

  /// Actions the host has not acknowledged (resent in every input
  /// packet), by sequence number; the target is resolved on first send.
  final SplayTreeMap<int, (OutstandingAction, Uint8List, int?)> _unacked =
      SplayTreeMap();
  int _actionSeq = 0;
  int _actionAck = 0;

  /// Raw actions queued by test hooks (sent once, untracked).
  final List<ActionEntry> _rawActions = [];

  _ClientSide(this.session, this.client)
    : sync = ClientTickSync(
        stepMs: session._stepMs,
        bufferTicks: session.config.inputLeadBufferTicks,
      ) {
    _subs
      ..add(client.onData.listen(_inbox.add))
      ..add(
        client.onStateChange.listen((e) {
          if (e.state == ClientState.failed ||
              e.state == ClientState.disconnected) {
            failureReason ??= e.reason;
            if (connected) _lost = true;
          }
        }),
      )
      ..add(client.onProtocolMismatch.listen(_mismatches.add));
  }

  NetworkConfig get _config => session.config;
  ReplicationRegistry get _registry => session.registry;

  bool get ready => connected && welcomed && sync.synced;

  bool get _ended => !identical(session._client, this);

  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
  }

  void onConnected() {
    connected = true;
    peerId = client.localPeerId;
    _syncStartMs = session.clock.nowMs;
    _sendSyncRequest();
  }

  void _send(PacketType type, Uint8List payload) {
    NetworkSession._sendSafely(payload, () => client.send(type, payload));
  }

  void queueRpc(int index, Uint8List bytes, Entity? target) {
    _checkRpcSize(bytes);
    _rpcs.add((index, bytes, target, null));
  }

  /// Queue an RPC naming [targetNetId] verbatim (testing hook).
  void queueRpcForNetId(int index, Uint8List bytes, int targetNetId) {
    _checkRpcSize(bytes);
    _rpcs.add((index, bytes, null, targetNetId));
  }

  NetActionTicket queueAction(int index, Object? value, Entity? target) {
    final seq = ++_actionSeq;
    final tick = ready ? sync.localTick : 0;
    final action = OutstandingAction(index, seq, tick, value, target);
    _outstanding[seq] = action;
    _unacked[seq] = (action, _registry.actions[index].encode(value), null);
    return NetActionTicket(seq, tick);
  }

  /// Actions of type [index] whose effect the host's state does not show
  /// yet: unresolved, or accepted at a tick no snapshot has reached.
  Iterable<OutstandingAction> outstanding(int index) {
    _pruneActions();
    return _outstanding.values.where((a) => a.index == index);
  }

  void _pruneActions() {
    _outstanding.removeWhere(
      (_, a) => a.acceptedAt != null && lastSnapshotTick >= a.acceptedAt!,
    );
  }

  // Pump ----------------------------------------------------------------------

  void pump(World world) {
    client.update();
    for (final m in _mismatches) {
      NetworkSession._emit(world, NetProtocolMismatch(m));
    }
    _mismatches.clear();
    if (_lost || (connected && client.state != ClientState.connected)) {
      session._failClient(
        failureReason ?? client.lastStateReason ?? 'Connection lost',
      );
      return;
    }
    if (!connected) return;
    if (client.rtt > 0) sync.rttMs = client.rtt;

    // Tick sync replies are latency sensitive: handle them right away.
    final keep = <HostDataEvent>[];
    for (final e in _inbox) {
      if (e.type == PacketType.tickSync) {
        try {
          _onTickSync(e.data);
        } on RangeError {
          // Malformed: drop.
        }
        if (_ended) return;
      } else {
        keep.add(e);
      }
    }
    _inbox
      ..clear()
      ..addAll(keep);

    if (!sync.synced) {
      final now = session.clock.nowMs;
      if (_syncReplies >= 3 ||
          (_syncReplies >= 1 && now - _syncStartMs >= 1000)) {
        sync.initialSync(
          serverTick: _bestServerTick,
          rttSampleMs: _bestRtt,
          elapsedMs: (now - _bestArrivalMs).toDouble(),
        );
        _syncNetworkTick(world);
      } else if (_lastSyncRequestMs == null ||
          now - _lastSyncRequestMs! >= 100) {
        _sendSyncRequest();
      }
    }
    if (ready && !_connectedEmitted) {
      _connectedEmitted = true;
      NetworkSession._emit(world, NetConnected(peerId!));
    }
    _flushChannel();
  }

  void _sendSyncRequest() {
    _lastSyncRequestMs = session.clock.nowMs;
    final out = PacketBuilder()
      ..writeByte(TickSyncKind.request)
      ..writeUint32(session.clock.nowMs32);
    _send(PacketType.tickSync, out.build());
  }

  void _onTickSync(Uint8List data) {
    final r = PacketReader(data);
    if (r.readByte() != TickSyncKind.response) return;
    final echoed = r.readUint32();
    final serverTick = r.readUint32();
    final tickRate = r.readUint16();
    if (tickRate != _config.tickRate) {
      session._failClient(
        'Tick rate mismatch: local ${_config.tickRate} Hz, '
        'host $tickRate Hz',
      );
      return;
    }
    final rtt = NetClock.elapsed32(session.clock.nowMs32, echoed);
    if (rtt < 0 || rtt > 60000) return;
    _syncReplies++;
    if (rtt < _bestRtt) {
      _bestRtt = rtt.toDouble();
      _bestServerTick = serverTick;
      _bestArrivalMs = session.clock.nowMs;
    }
  }

  void _syncNetworkTick(World world) {
    final tick = world.getResource<NetworkTick>();
    if (tick == null) return;
    tick
      ..localTick = sync.localTick
      ..serverTick = sync.serverTickEstimate
      ..synced = true;
  }

  void _flushChannel() {
    final packets = channel.takePackets(
      nowMs: session.clock.nowMs,
      resendAfterMs: session._resendAfterMs(client.rtt),
      ack: channel.receivedAck,
    );
    for (final p in packets) {
      _send(PacketType.replication, _onChannelId(ChannelId.control, p));
    }
  }

  // Receive -------------------------------------------------------------------

  void receive(World world) {
    final items = List<HostDataEvent>.of(_inbox);
    _inbox.clear();
    for (final e in items) {
      try {
        switch (e.type) {
          case PacketType.replication:
            _onChannel(world, e.data);
          case PacketType.stateUpdate:
            _onSnapshot(world, e.data);
          case PacketType.tickSync:
            _onTickSync(e.data);
          default:
            break;
        }
      } on Object {
        // Truncated or malformed packet (or a codec that threw on it):
        // dropped, like a lost datagram, never thrown into the tick.
        session.stats.malformedPackets++;
      }
      if (_ended) return;
    }
  }

  /// Applies one message drained from a reliable channel. A message that
  /// can't be applied (truncated, or a codec throwing on it) is dropped and
  /// counted on its own: the channel has already acknowledged and released
  /// the whole packet, so letting it throw would lose every message after
  /// it as well, and throw into the tick.
  void _applySafely(void Function() apply) {
    try {
      apply();
    } on Object {
      session.stats.malformedMessages++;
    }
  }

  void _onChannel(World world, Uint8List data) {
    if (data.isEmpty) return;
    final id = data[0];
    data = Uint8List.sublistView(data, 1);
    if (id == ChannelId.bulk) {
      bulk.receivePacket(data);
      for (final message in bulk.drain()) {
        _applySafely(() {
          switch (message.isEmpty ? -1 : message[0]) {
            case WireKind.resource:
              _applyResource(world, message);
            case WireKind.resolved:
              _applyResolved(world, message);
            default:
              break; // Unknown kind from a newer host: ignore.
          }
        });
      }
      return;
    }
    if (id != ChannelId.control) return;
    channel.onAck(channel.receivePacket(data));
    for (final message in channel.drain()) {
      _applySafely(() => _applyMessage(world, message));
      if (_ended) return;
    }
  }

  /// The host decided one of our actions.
  void _applyResolved(World world, Uint8List message) {
    final r = PacketReader(message)..readByte();
    final seq = r.readVarUint();
    final resolvedTick = r.readUint32();
    final flags = r.readByte();
    final reason = flags & 2 != 0 ? r.readString() : null;
    final action = _outstanding[seq];
    if (action == null || action.acceptedAt != null) return;
    final accepted = flags & 1 != 0;
    if (accepted) {
      action.acceptedAt = resolvedTick;
    } else {
      _outstanding.remove(seq);
    }
    final reps = _registry.actions;
    if (action.index >= reps.length) return;
    reps[action.index].emitResolved(
      world,
      seq,
      action.tick,
      action.value,
      accepted: accepted,
      resolvedTick: resolvedTick,
      reason: reason,
    );
  }

  /// Applies a resource chunk from the bulk channel.
  void _applyResource(World world, Uint8List message) {
    final r = PacketReader(message);
    if (r.readByte() != WireKind.resource) return;
    final index = r.readVarUint();
    final count = r.readVarUint();
    final chunk = r.readVarUint();
    final reps = _registry.resources;
    if (index >= reps.length) return;
    final rep = reps[index];
    final resource = rep.obtain(world);
    if (resource == null) return;
    rep.apply(resource, count, chunk, r);
    received.add(rep.key);
    session.stats.resourceChunksReceived++;
    NetworkSession._emit(world, NetResourceUpdated(rep.key, chunk));
  }

  void _applyMessage(World world, Uint8List message) {
    final r = PacketReader(message);
    switch (r.readByte()) {
      case WireKind.welcome:
        final id = r.readVarUint();
        final tickRate = r.readUint16();
        r.readUint16(); // syncRate (informational)
        final schema = r.readUint32();
        r.readUint32(); // host tick at welcome (tick sync is separate)
        if (tickRate != _config.tickRate) {
          session._failClient(
            'Tick rate mismatch: local ${_config.tickRate} Hz, '
            'host $tickRate Hz',
          );
          return;
        }
        if (schema != _registry.schemaHash) {
          session._failClient(
            'Replication schema mismatch: host and client registered '
            'different components, inputs or RPCs',
          );
          return;
        }
        peerId = id;
        welcomed = true;
      case WireKind.spawn:
        _spawn(world, r);
      case WireKind.state:
        // An entity delta too large for a snapshot. The host sends none of
        // that entity's snapshots until this one is acknowledged, so it is
        // never older than what the entity has.
        final netId = r.readVarUint();
        final tick = r.readUint32();
        _applyState(world, netId, tick, readEntityDelta(r));
      case WireKind.despawn:
        _despawn(world, r.readVarUint());
      case WireKind.parent:
        final info = entities[r.readVarUint()];
        final parent = r.readVarUint();
        if (info != null) _applyParent(world, info, parent);
      case WireKind.owner:
        final info = entities[r.readVarUint()];
        final owner = r.readVarUint();
        if (info != null) _applyOwner(world, info, owner);
      case WireKind.rpc:
        final index = r.readVarUint();
        final targetNetId = r.readVarUint();
        final bytes = r.readVarBytes();
        final rpcs = _registry.rpcs;
        if (index >= rpcs.length) return;
        try {
          rpcs[index].emit(
            world,
            0,
            bytes,
            targetNetId,
            entities[targetNetId]?.entity,
          );
        } on Object {
          // Undecodable payload: drop.
        }
      default:
        break; // Unknown kind from a newer host: ignore.
    }
  }

  void _spawn(World world, PacketReader r) {
    final netId = r.readVarUint();
    final owner = r.readVarUint();
    final parent = r.readVarUint();
    final tick = r.readUint32();
    final state = readEntityState(r);
    final components = _registry.components;
    // Everything decoded before anything is spawned, so a component that
    // won't decode leaves no half-made entity behind.
    final values = <(int, Object?)>[
      for (final MapEntry(key: index, value: bytes) in state.components.entries)
        if (index < components.length) (index, components[index].decode(bytes)),
    ];

    if (entities.containsKey(netId)) _despawn(world, netId);

    final entity = world.spawn().entity;
    world.insert(
      entity,
      NetworkIdentity(netId: netId, ownerId: owner, localPeerId: peerId ?? -1),
    );
    for (final (index, value) in values) {
      final c = components[index];
      c.insert(world, entity, value);
      if (_interpolates(index, owner)) {
        _interp
            .putIfAbsent(netId, () => {})
            .putIfAbsent(index, _InterpBuffer.new)
            .add(tick, value);
      }
    }
    world.getResource<NetworkEntityRegistry>()?.register(entity, netId);
    final info = _ClientEntity(netId, entity, owner, tick);
    entities[netId] = info;
    _applyParent(world, info, parent);

    // Children that arrived before this parent.
    final waiting = _orphans.remove(netId);
    if (waiting != null) {
      for (final childId in waiting) {
        final child = entities[childId];
        if (child != null && child.parent == netId) {
          world.setParent(child.entity, entity);
        }
      }
    }
    NetworkSession._emit(world, NetEntitySpawned(entity, netId));
  }

  void _applyParent(World world, _ClientEntity info, int parentNetId) {
    info.parent = parentNetId;
    for (final set in _orphans.values) {
      set.remove(info.netId);
    }
    if (parentNetId == 0) {
      world.removeParent(info.entity);
      return;
    }
    final parent = entities[parentNetId];
    if (parent == null) {
      // Parent not here yet: buffer the orphan until it spawns.
      world.removeParent(info.entity);
      _orphans.putIfAbsent(parentNetId, () => {}).add(info.netId);
      return;
    }
    if (world.getParent(info.entity) != parent.entity) {
      world.setParent(info.entity, parent.entity);
    }
  }

  void _applyOwner(World world, _ClientEntity info, int owner) {
    final wasOwned = info.owner == peerId;
    info.owner = owner;
    world.get<NetworkIdentity>(info.entity)?.ownerId = owner;
    if (wasOwned && owner != peerId) {
      _predicted.remove(info.netId);
      _inputHistory.remove(info.netId);
      _lastInput.remove(info.netId);
    }
    if (!wasOwned && owner == peerId) {
      // Predicted components now come from prediction, not snapshots.
      final buffers = _interp[info.netId];
      for (final p in _registry.predictions) {
        buffers?.remove(p.component.index);
      }
    }
  }

  void _despawn(World world, int netId) {
    final info = entities.remove(netId);
    if (info == null) return;
    final registry = world.getResource<NetworkEntityRegistry>();
    if (registry?.getEntity(netId) == info.entity) {
      registry!.unregister(info.entity);
    }
    if (world.isAlive(info.entity)) {
      for (final child in world.getChildren(info.entity).toList()) {
        if (registry?.isRegistered(child) ?? false) {
          // Replicated child: the host re-parents or despawns it itself.
          world.removeParent(child);
        } else {
          world.despawnRecursive(child); // client-local attachment
        }
      }
      world.removeParent(info.entity);
      world.despawn(info.entity);
    }
    _interp.remove(netId);
    _predicted.remove(netId);
    _inputHistory.remove(netId);
    _lastInput.remove(netId);
    for (final set in _orphans.values) {
      set.remove(netId);
    }
    NetworkSession._emit(world, NetEntityDespawned(info.entity, netId));
  }

  /// Interpolated components are buffered, except predicted components of
  /// entities this client owns (those come from prediction).
  bool _interpolates(int index, int owner) {
    if (!_registry.components[index].interpolated) return false;
    return owner != peerId || _registry.predictionFor(index) == null;
  }

  /// Newest snapshot chunkSeq received, and which of the 32 before it
  /// were (bit i: newest-1-i), acknowledged in every input packet.
  int _chunkAck = 0;
  int _chunkAckBits = 0;

  void _ackChunk(int seq) {
    if (seq == 0) return;
    if (seq > _chunkAck) {
      final shift = seq - _chunkAck;
      _chunkAckBits = shift >= 33
          ? 0
          : ((_chunkAckBits << shift) |
                    (_chunkAck == 0 ? 0 : 1 << (shift - 1))) &
                0xFFFFFFFF;
      _chunkAck = seq;
    } else if (seq < _chunkAck && _chunkAck - seq <= 32) {
      _chunkAckBits |= 1 << (_chunkAck - seq - 1);
    }
  }

  /// Per server tick: how many chunks it had, which arrived, and which
  /// entities they listed. Once every chunk of a tick is in, the entities
  /// not listed are known unchanged at that tick.
  final SplayTreeMap<int, _TickChunks> _ticks = SplayTreeMap();

  void _onSnapshot(World world, Uint8List data) {
    final r = PacketReader(data);
    final header = SnapshotHeader.read(r);
    final count = r.readVarUint();
    final states = <(int, EntityDeltaData)>[];
    for (var i = 0; i < count; i++) {
      states.add((r.readVarUint(), readEntityDelta(r)));
    }
    // A chunk can overtake the reliable spawn of an entity it lists (the
    // spawn lost and resent). Its state is dropped below, so the chunk is
    // left unacknowledged: the host keeps treating that state as unsent and
    // sends it again, rather than taking it as this client's baseline.
    final applicable = states.every((s) {
      final info = entities[s.$1];
      return info != null && world.isAlive(info.entity);
    });
    if (applicable) _ackChunk(header.chunkSeq);
    if (header.actionAck > _actionAck) {
      _actionAck = header.actionAck;
      while (_unacked.isNotEmpty && _unacked.firstKey()! <= _actionAck) {
        _unacked.remove(_unacked.firstKey());
      }
    }

    session.stats.snapshotChunksReceived++;
    channel.onAck(header.reliableAck);
    if (header.ackInputTick > ackedInputTick) {
      ackedInputTick = header.ackInputTick;
      for (final history in _inputHistory.values) {
        while (history.isNotEmpty && history.firstKey()! <= ackedInputTick) {
          history.remove(history.firstKey());
        }
      }
    }
    sync.reportLateInputs(header.lateInputs);
    if (header.serverTick > lastSnapshotTick) {
      lastSnapshotTick = header.serverTick;
      sync.observe(
        serverTick: header.serverTick,
        alpha: world.getResource<FixedTimestep>()?.alpha ?? 0,
      );
      if (sync.resets != _lastResets) {
        session.stats.tickResets += sync.resets - _lastResets;
        _lastResets = sync.resets;
        _syncNetworkTick(world);
        renderClock.resetOffset();
      }
      if (sync.synced) {
        renderClock.observe(
          serverTick: header.serverTick,
          timeline: _timeline(world),
        );
      }
    }
    for (final (netId, state) in states) {
      _applyState(world, netId, header.serverTick, state);
    }
    _trackTick(header, states);
  }

  void _trackTick(SnapshotHeader header, List<(int, EntityDeltaData)> states) {
    final tick = header.serverTick;
    final progress = _ticks.putIfAbsent(
      tick,
      () => _TickChunks(header.chunkCount),
    );
    if (!progress.chunks.add(header.chunkIndex)) return;
    progress.listed.addAll([for (final (netId, _) in states) netId]);
    if (progress.chunks.length < progress.count) return;
    // Every chunk of this tick arrived: an interpolated component nobody
    // mentioned held still, so record it there (else interpolation would
    // run on past where it stopped).
    for (final MapEntry(key: netId, value: buffers) in _interp.entries) {
      if (progress.listed.contains(netId)) continue;
      for (final buffer in buffers.values) {
        if (buffer.samples.isEmpty) continue;
        final last = buffer.samples.lastKey()!;
        if (last < tick) buffer.add(tick, buffer.samples[last]);
      }
    }
    _ticks.remove(tick);
    while (_ticks.length > 16) {
      _ticks.remove(_ticks.firstKey());
    }
  }

  void _applyState(World world, int netId, int tick, EntityDeltaData state) {
    final info = entities[netId];
    if (info == null || !world.isAlive(info.entity)) return;
    if (tick < info.lastStateTick) {
      // Older than what we have (reordered): only fill interpolation gaps.
      final buffers = _interp[netId];
      if (buffers == null) return;
      for (final MapEntry(key: index, value: buffer) in buffers.entries) {
        final bytes = state.changed[index];
        if (bytes != null) {
          buffer.addLate(tick, _registry.components[index].decode(bytes));
        }
      }
      return;
    }
    info.lastStateTick = tick;
    final e = info.entity;
    final owned = info.owner == peerId;
    for (final c in _registry.components) {
      final present = state.presentMask & (1 << c.index) != 0;
      if (!present) {
        if (c.has(world, e)) c.remove(world, e);
        _interp[netId]?.remove(c.index);
        continue;
      }
      final bytes = state.changed[c.index];
      if (bytes == null) {
        // Unchanged since the last copy.
        continue;
      }
      final prediction = owned ? _registry.predictionFor(c.index) : null;
      if (prediction != null) {
        final predicted = _predicted[netId];
        if (predicted == null || predicted.history.isEmpty) {
          c.insert(world, e, c.decode(bytes)); // not predicting yet
        } else {
          final pending = predicted.pendingServer[c.index];
          if (pending == null || pending.$1 < tick) {
            predicted.pendingServer[c.index] = (tick, bytes);
          }
        }
        continue;
      }
      final value = c.decode(bytes);
      if (_interpolates(c.index, info.owner)) {
        _interp
            .putIfAbsent(netId, () => {})
            .putIfAbsent(c.index, _InterpBuffer.new)
            .add(tick, value);
        if (!c.has(world, e)) c.insert(world, e, value);
      } else {
        c.insert(world, e, value);
      }
    }
  }

  // Interpolation (Schedules.first) -------------------------------------------

  /// Correction-free local timeline in ticks (see
  /// `ClientTickSync.timeline`).
  double _timeline(World world) {
    final ts = world.getResource<FixedTimestep>();
    final steps = ts == null || ts.stepSeconds <= 0
        ? 0.0
        : ts.accumulatorSeconds / ts.stepSeconds;
    return sync.timeline(steps);
  }

  void interpolate(World world) {
    final stepMs = session._stepMs;
    final delayTicks = _config.interpolationDelay / stepMs;
    // Advance every frame (even with nothing to interpolate) so the
    // render clock never sees a long gap.
    final at = sync.synced && renderClock.hasOffset
        ? renderClock.advance(
            timeline: _timeline(world),
            delayTicks: delayTicks,
          )
        : double.infinity;
    if (_interp.isEmpty) return;
    final maxExtrapTicks = math.max(0.0, _config.maxExtrapolation / stepMs);
    final blendTicks = _config.syncInterval.toDouble();
    final components = _registry.components;
    for (final MapEntry(key: netId, value: buffers) in _interp.entries) {
      final info = entities[netId];
      if (info == null || !world.isAlive(info.entity)) continue;
      for (final MapEntry(key: index, value: buffer) in buffers.entries) {
        if (buffer.samples.isEmpty) continue;
        final c = components[index];
        c.insert(
          world,
          info.entity,
          buffer.sample(
            at,
            c,
            maxExtrapTicks: maxExtrapTicks,
            blendTicks: blendTicks,
          ),
        );
      }
    }
  }

  // Inputs and prediction (fixed chain) ---------------------------------------

  void gatherInputs(World world) {
    final rep = _registry.inputReplicator;
    if (rep == null) return;
    final local = rep.takeLocal(world);
    if (!ready) {
      _tickInputs = const [];
      return;
    }
    final tick = sync.localTick;
    final maxRepeat = _config.maxInputRepeatTicks;
    final entries = <RawInputEntry>[];
    for (final info in entities.values) {
      if (info.owner != peerId || !world.isAlive(info.entity)) continue;
      final Object? input;
      var repeated = false;
      if (local.containsKey(info.entity)) {
        input = local[info.entity];
        _lastInput[info.netId] = (input, 0);
      } else {
        final last = _lastInput[info.netId];
        if (last == null || last.$2 >= maxRepeat) continue;
        input = last.$1;
        repeated = true;
        _lastInput[info.netId] = (input, last.$2 + 1);
      }
      final history = _inputHistory.putIfAbsent(info.netId, SplayTreeMap.new);
      history[tick] = rep.encode(input);
      while (history.length > 256) {
        history.remove(history.firstKey());
      }
      entries.add(
        RawInputEntry(peerId!, info.entity, info.netId, input, repeated),
      );
    }
    _tickInputs = entries;
    rep.publish(world, tick, entries);
  }

  void predict(World world) {
    final predictions = _registry.predictions;
    if (sync.consumeJump()) {
      // The local tick moved discontinuously, so recorded ticks no longer
      // line up with the host's. Start the history afresh, but keep the
      // predicted state (it already holds every local input) and ignore
      // server states from before the jump instead of snapping back to
      // them; reconciliation resumes at ticks recorded after it.
      for (final predicted in _predicted.values) {
        predicted
          ..history.clear()
          ..pendingServer.clear();
      }
      _inputHistory.clear();
      _lastInput.clear();
      _noSnapBefore = sync.localTick;
    }
    if (predictions.isEmpty || !ready) return;
    final dt = world.getResource<FixedTimestep>()?.stepSeconds ?? 0;
    final rep = _registry.inputReplicator!;
    final tick = sync.localTick;

    // 1. Reconcile against the newest server state of each entity.
    for (final MapEntry(key: netId, value: predicted)
        in _predicted.entries.toList()) {
      if (predicted.pendingServer.isEmpty) continue;
      final info = entities[netId];
      if (info == null || !world.isAlive(info.entity)) continue;
      final pending = Map.of(predicted.pendingServer);
      predicted.pendingServer.clear();
      var oldest = tick;
      for (final MapEntry(key: index, value: (serverTick, bytes))
          in pending.entries) {
        final p = _registry.predictionFor(index);
        if (p == null) continue;
        oldest = math.min(oldest, serverTick);
        _reconcile(world, info, predicted, p, serverTick, bytes, rep, dt, tick);
      }
      while (predicted.history.isNotEmpty &&
          predicted.history.firstKey()! < oldest) {
        predicted.history.remove(predicted.history.firstKey());
      }
    }

    // 2. Predict this tick; carry smoothed corrections along.
    for (final entry in _tickInputs) {
      final ghosts = _predicted[entry.netId]?.ghosts;
      final context = PredictContext(
        world: world,
        entity: entry.entity,
        tick: tick,
        dt: dt,
      );
      for (final p in predictions) {
        final c = p.component;
        if (!c.has(world, entry.entity)) continue;
        final state = p.step(c.get(world, entry.entity), entry.input, context);
        c.insert(world, entry.entity, state);
        final ghost = ghosts?[c.index];
        if (ghost == null) continue;
        final left = ghost.$2 * (1 - p.correctionBlend);
        if (left < 0.01) {
          ghosts!.remove(c.index);
          p.clearSmoothed(world, entry.entity);
          continue;
        }
        final carried = p.step(ghost.$1, entry.input, context);
        ghosts![c.index] = (carried, left);
        p.setSmoothed(world, entry.entity, c.lerp(carried, state, 1 - left));
      }
    }
  }

  /// Server states for ticks before this (the last tick jump) are not
  /// snapped to: they predate everything the client predicted since.
  int _noSnapBefore = 0;

  void _reconcile(
    World world,
    _ClientEntity info,
    _Predicted predicted,
    PredictionReplicator p,
    int serverTick,
    Uint8List serverBytes,
    InputReplicator<Object?> rep,
    double dt,
    int tick,
  ) {
    final c = p.component;
    final server = c.decode(serverBytes);
    final recorded = predicted.history[serverTick]?[c.index];
    if (recorded == null) {
      if (serverTick >= _noSnapBefore &&
          (predicted.history.isEmpty ||
              serverTick > predicted.history.lastKey()!)) {
        // Nothing predicted to compare with (an idle entity, or the server
        // is ahead of our prediction): take the server state.
        c.insert(world, info.entity, server);
      }
      return; // older than our history: nothing to compare against
    }
    final error = p.error(c.decode(recorded), server);
    if (error <= p.tolerance) return;

    // Mismatch: rewind to the server state and replay unacked inputs.
    final mispredicted = c.get(world, info.entity);
    var state = server;
    final inputs = _inputHistory[info.netId];
    for (var t = serverTick + 1; t < tick; t++) {
      final bytes = inputs?[t];
      if (bytes != null) {
        state = p.step(
          state,
          rep.decode(bytes),
          PredictContext(
            world: world,
            entity: info.entity,
            tick: t,
            dt: dt,
            replaying: true,
          ),
        );
      }
      predicted.history[t]?[c.index] = c.encodeValue(state);
    }
    if (p.correctionBlend < 1 && mispredicted != null) {
      // Draw from where the old prediction was (or was being drawn).
      final ghost = predicted.ghosts[c.index];
      final drawn = ghost == null
          ? mispredicted
          : c.lerp(ghost.$1, mispredicted, 1 - ghost.$2);
      predicted.ghosts[c.index] = (drawn, 1.0);
      p.setSmoothed(world, info.entity, drawn);
    }
    c.insert(world, info.entity, state);
    session.stats.corrections++;
    NetworkSession._emit(
      world,
      NetPredictionCorrected(info.entity, info.netId, serverTick, error),
    );
  }

  // Send (fixedLast) ----------------------------------------------------------

  void send(World world) {
    if (!connected) return;
    final tick = sync.localTick;
    if (ready) _recordPredictions(world, tick);

    final actions = _actionsToSend(world);
    var redundancy = math.max(1, _config.inputRedundancy);
    while (true) {
      final payload = InputPacket(
        clientTick: tick,
        reliableAck: channel.receivedAck,
        bulkAck: bulk.receivedAck,
        chunkAck: _chunkAck,
        chunkAckBits: _chunkAckBits,
        lastSnapshotTick: lastSnapshotTick,
        streams: ready ? _buildStreams(tick, redundancy) : const [],
        actions: actions,
      ).encode();
      if (payload.length <= Packet.maxPayloadBytes || redundancy == 1) {
        if (payload.length <= Packet.maxPayloadBytes) {
          _send(PacketType.input, payload);
        }
        break;
      }
      redundancy = (redundancy / 2).floor();
    }

    if (_rpcs.isNotEmpty) {
      final registry = world.getResource<NetworkEntityRegistry>();
      for (final (index, bytes, target, explicitNetId) in _rpcs) {
        final targetNetId =
            explicitNetId ??
            (target == null ? 0 : registry?.getNetId(target) ?? 0);
        if (channel.isFull) {
          // The host stopped acknowledging; the stream can't continue.
          _rpcs.clear();
          session._failClient('Reliable channel overflow');
          return;
        }
        channel.enqueue(_rpcMessage(index, targetNetId, bytes));
      }
      _rpcs.clear();
    }

    _flushChannel();
  }

  /// Bytes of an input packet actions may use, so inputs always fit.
  static const int _actionBudgetBytes = Packet.maxPayloadBytes ~/ 2;

  /// The unacknowledged actions, oldest first, as many as fit in
  /// [_actionBudgetBytes] (at least one).
  List<ActionEntry> _actionsToSend(World world) {
    final out = <ActionEntry>[];
    var bytes = 0;
    final registry = world.getResource<NetworkEntityRegistry>();
    for (final MapEntry(key: seq, value: (a, payload, netId))
        in _unacked.entries) {
      var targetNetId = netId;
      if (targetNetId == null) {
        final target = a.target;
        targetNetId = target == null ? 0 : registry?.getNetId(target) ?? 0;
        _unacked[seq] = (a, payload, targetNetId);
      }
      final entry = ActionEntry(a.index, seq, a.tick, targetNetId, payload);
      if (out.isNotEmpty &&
          bytes + entry.maxEncodedBytes > _actionBudgetBytes) {
        break;
      }
      bytes += entry.maxEncodedBytes;
      out.add(entry);
    }
    out.addAll(_rawActions);
    _rawActions.clear();
    return out;
  }

  void _recordPredictions(World world, int tick) {
    final predictions = _registry.predictions;
    if (predictions.isEmpty) return;
    for (final info in entities.values) {
      if (info.owner != peerId || !world.isAlive(info.entity)) continue;
      if (!(_inputHistory[info.netId]?.containsKey(tick) ?? false)) continue;
      final predicted = _predicted.putIfAbsent(info.netId, _Predicted.new);
      final snapshot = <int, Uint8List>{};
      for (final p in predictions) {
        final c = p.component;
        if (c.has(world, info.entity)) {
          snapshot[c.index] = c.encodeFrom(world, info.entity);
        }
      }
      predicted.history[tick] = snapshot;
      while (predicted.history.length > 256) {
        predicted.history.remove(predicted.history.firstKey());
      }
    }
  }

  List<InputStream> _buildStreams(int tick, int redundancy) {
    final streams = <InputStream>[];
    final from = math.max(ackedInputTick + 1, tick - redundancy + 1);
    for (final MapEntry(key: netId, value: history) in _inputHistory.entries) {
      final info = entities[netId];
      if (info == null || info.owner != peerId) continue;
      int? runStart;
      var run = <Uint8List>[];
      for (var t = from; t <= tick; t++) {
        final bytes = history[t];
        if (bytes == null) {
          if (run.isNotEmpty) streams.add(InputStream(netId, runStart!, run));
          run = <Uint8List>[];
          runStart = null;
          continue;
        }
        runStart ??= t;
        run.add(bytes);
      }
      if (run.isNotEmpty) streams.add(InputStream(netId, runStart!, run));
    }
    return streams;
  }
}
