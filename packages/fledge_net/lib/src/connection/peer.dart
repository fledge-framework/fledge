import '../protocol/net_clock.dart';
import '../transport/transport.dart';

/// Peer connection state.
enum PeerState {
  /// Peer is connecting.
  connecting,

  /// Peer is connected.
  connected,

  /// Peer is disconnecting.
  disconnecting,

  /// Peer is disconnected.
  disconnected,
}

/// The identifier a client presents when it has no player identity. Peers
/// with it are never treated as the same player.
const anonymousClientId = 'FledgeClient';

/// Represents a connected peer in the network.
class Peer {
  /// Unique peer ID (assigned by host).
  final int id;

  /// Network address of the peer.
  final NetAddress address;

  /// Player name (optional).
  String name;

  /// The identifier the client presented when connecting: its player
  /// identity (see `ClientIdentity`). Stable across reconnects, unlike [id]
  /// and [address].
  String identity;

  /// Current connection state.
  PeerState state;

  /// Smoothed round-trip time in milliseconds (0 until the first sample).
  ///
  /// Measured by the host from ping/pong echoes of its own clock; see
  /// [updateRtt].
  double rtt = 0;

  /// Last received sequence number.
  int lastReceivedSequence = 0;

  /// Last sent sequence number.
  int lastSentSequence = 0;

  /// Recently received sequences for ack bits.
  final List<int> _recentReceivedSequences = [];

  /// Monotonic clock for [timeSinceLastReceive] (defaults to
  /// [NetClock.system]; `NetworkHost` passes its own clock).
  final NetClock clock;

  /// [clock] time (ms) of the last received packet.
  ///
  /// Drives [timeSinceLastReceive] and therefore the host's peer timeout.
  int lastReceiveMs;

  /// [clock] time (ms) of the last sent packet.
  int lastSendMs;

  DateTime _lastReceiveTime = DateTime.now();
  DateTime _lastSendTime = DateTime.now();

  /// Wall-clock time of the last received packet (informational).
  ///
  /// Timeouts use [lastReceiveMs] on [clock]. Assigning this shifts
  /// [lastReceiveMs] by the same offset from now, so back-dating it still
  /// makes the peer look stale.
  DateTime get lastReceiveTime => _lastReceiveTime;
  set lastReceiveTime(DateTime value) {
    _lastReceiveTime = value;
    lastReceiveMs =
        clock.nowMs - DateTime.now().difference(value).inMilliseconds;
  }

  /// Wall-clock time of the last sent packet (informational; see
  /// [lastSendMs]). Assigning it shifts [lastSendMs] like
  /// [lastReceiveTime] does.
  DateTime get lastSendTime => _lastSendTime;
  set lastSendTime(DateTime value) {
    _lastSendTime = value;
    lastSendMs = clock.nowMs - DateTime.now().difference(value).inMilliseconds;
  }

  /// Bytes sent to this peer: whole packets as fledge_net builds them
  /// (header included), before any transport encryption or framing.
  int get bytesSent => _bytesSent;
  int _bytesSent = 0;

  /// Bytes received from this peer, measured like [bytesSent].
  int get bytesReceived => _bytesReceived;
  int _bytesReceived = 0;

  /// Packets sent to this peer.
  int get packetsSent => _packetsSent;
  int _packetsSent = 0;

  /// Packets received from this peer.
  int get packetsReceived => _packetsReceived;
  int _packetsReceived = 0;

  /// Count a packet of [bytes] sent to this peer (`NetworkHost` does).
  void countSent(int bytes) {
    _bytesSent += bytes;
    _packetsSent++;
  }

  /// Count a packet of [bytes] received from this peer (`NetworkHost`
  /// does).
  void countReceived(int bytes) {
    _bytesReceived += bytes;
    _packetsReceived++;
  }

  /// Custom data attached to the peer.
  final Map<String, dynamic> userData = {};

  Peer({
    required this.id,
    required this.address,
    this.name = '',
    this.identity = '',
    this.state = PeerState.connecting,
    NetClock? clock,
  }) : clock = clock ?? NetClock.system,
       lastReceiveMs = (clock ?? NetClock.system).nowMs,
       lastSendMs = (clock ?? NetClock.system).nowMs;

  /// Whether this peer is connected.
  bool get isConnected => state == PeerState.connected;

  /// Time since last packet was received, measured on [clock].
  Duration get timeSinceLastReceive =>
      Duration(milliseconds: clock.nowMs - lastReceiveMs);

  /// Record that a packet was just sent to this peer (updates [lastSendMs]
  /// and [lastSendTime]).
  void markSent() {
    lastSendMs = clock.nowMs;
    _lastSendTime = DateTime.now();
  }

  /// Next outgoing sequence number.
  int get nextSequence {
    lastSentSequence = (lastSentSequence + 1) & 0xFFFF;
    return lastSentSequence;
  }

  /// Process an incoming sequence number.
  void processReceivedSequence(int sequence) {
    lastReceiveMs = clock.nowMs;
    _lastReceiveTime = DateTime.now();

    // Update recent sequences
    _recentReceivedSequences.add(sequence);
    if (_recentReceivedSequences.length > 32) {
      _recentReceivedSequences.removeAt(0);
    }

    // Update last received
    if (_isSequenceNewer(sequence, lastReceivedSequence)) {
      lastReceivedSequence = sequence;
    }
  }

  /// Get ack bits for recent received sequences.
  int getAckBits() {
    int bits = 0;
    for (final seq in _recentReceivedSequences) {
      final diff = (lastReceivedSequence - seq) & 0xFFFF;
      if (diff > 0 && diff <= 32) {
        bits |= 1 << (diff - 1);
      }
    }
    return bits;
  }

  /// Largest RTT sample accepted, in ms. Larger (or negative) samples come
  /// from stale, corrupt or forged echoes and are ignored.
  static const int maxRttSampleMs = 60000;

  /// Update RTT from a pong that echoed [sentTimestamp].
  ///
  /// [sentTimestamp] is the 32-bit [NetClock] value this side put in the
  /// ping; [nowTimestamp] is the same clock's current 32-bit value
  /// (defaults to [clock]). The difference is computed
  /// wrap-safely. Both values must come from the **local** clock — never
  /// pass a timestamp generated by the remote peer.
  ///
  /// Returns `false` (and leaves [rtt] unchanged) for out-of-range samples.
  bool updateRtt(int sentTimestamp, {int? nowTimestamp}) {
    final now = nowTimestamp ?? clock.nowMs32;
    final sample = NetClock.elapsed32(now, sentTimestamp);
    if (sample < 0 || sample > maxRttSampleMs) return false;
    addRttSample(sample.toDouble());
    return true;
  }

  /// Fold an RTT measurement (ms) into the smoothed [rtt]
  /// (exponential moving average, alpha 0.1).
  void addRttSample(double sampleMs) {
    if (rtt == 0) {
      // A 0ms sample would leave rtt "unknown"; floor at 1ms.
      rtt = sampleMs < 1 ? 1 : sampleMs;
    } else {
      rtt = rtt * 0.9 + sampleMs * 0.1;
    }
  }

  bool _isSequenceNewer(int seq1, int seq2) {
    return ((seq1 > seq2) && (seq1 - seq2 <= 32768)) ||
        ((seq1 < seq2) && (seq2 - seq1 > 32768));
  }
}
