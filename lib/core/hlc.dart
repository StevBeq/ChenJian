import 'dart:math';

/// Hybrid Logical Clock (HLC) for deterministic conflict-free multi-device ordering
/// across Android and Windows even when system clocks drift slightly.
class HlcClock {
  HlcClock({required this.nodeId, String? initialHlc}) {
    if (initialHlc != null && initialHlc.isNotEmpty) {
      final parsed = HlcTimestamp.tryParse(initialHlc);
      if (parsed != null) {
        _lastWallMs = parsed.wallMs;
        _counter = parsed.counter;
      }
    }
  }

  final String nodeId;
  int _lastWallMs = 0;
  int _counter = 0;

  String now({int? physicalNowMs}) {
    final phys = physicalNowMs ?? DateTime.now().millisecondsSinceEpoch;
    if (phys > _lastWallMs) {
      _lastWallMs = phys;
      _counter = 0;
    } else {
      _counter += 1;
    }
    return HlcTimestamp(
      wallMs: _lastWallMs,
      counter: _counter,
      nodeId: nodeId,
    ).pack();
  }

  /// Advances local clock upon observing a remote HLC timestamp.
  void receive(String remoteHlc, {int? physicalNowMs}) {
    final parsed = HlcTimestamp.tryParse(remoteHlc);
    if (parsed == null) return;
    final phys = physicalNowMs ?? DateTime.now().millisecondsSinceEpoch;
    final maxWall = max(phys, max(_lastWallMs, parsed.wallMs));
    if (maxWall == _lastWallMs && maxWall == parsed.wallMs) {
      _counter = max(_counter, parsed.counter) + 1;
    } else if (maxWall == _lastWallMs) {
      _counter += 1;
    } else if (maxWall == parsed.wallMs) {
      _lastWallMs = maxWall;
      _counter = parsed.counter + 1;
    } else {
      _lastWallMs = maxWall;
      _counter = 0;
    }
  }

  String get currentPacked => HlcTimestamp(
    wallMs: _lastWallMs,
    counter: _counter,
    nodeId: nodeId,
  ).pack();
}

class HlcTimestamp implements Comparable<HlcTimestamp> {
  const HlcTimestamp({
    required this.wallMs,
    required this.counter,
    required this.nodeId,
  });

  final int wallMs;
  final int counter;
  final String nodeId;

  String pack() {
    final wallStr = wallMs.toRadixString(10).padLeft(15, '0');
    final counterStr = counter.toRadixString(16).padLeft(4, '0');
    return '$wallStr-$counterStr-$nodeId';
  }

  static HlcTimestamp? tryParse(String raw) {
    final parts = raw.split('-');
    if (parts.length < 3) return null;
    final wall = int.tryParse(parts[0]);
    final cnt = int.tryParse(parts[1], radix: 16);
    if (wall == null || cnt == null) return null;
    final node = parts.sublist(2).join('-');
    return HlcTimestamp(wallMs: wall, counter: cnt, nodeId: node);
  }

  @override
  int compareTo(HlcTimestamp other) {
    if (wallMs != other.wallMs) return wallMs.compareTo(other.wallMs);
    if (counter != other.counter) return counter.compareTo(other.counter);
    return nodeId.compareTo(other.nodeId);
  }
}

class IdGenerator {
  static final Random _rng = Random.secure();

  static String newId() {
    final bytes = List<int>.generate(16, (_) => _rng.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    String hex(int b) => b.toRadixString(16).padLeft(2, '0');
    final h = bytes.map(hex).join();
    return '${h.substring(0, 8)}-${h.substring(8, 12)}-'
        '${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20, 32)}';
  }

  static String newNodeId() {
    final bytes = List<int>.generate(4, (_) => _rng.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
