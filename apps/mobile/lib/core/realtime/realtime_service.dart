import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Subscribes to Supabase Realtime `postgres_changes` so any change made
/// on the Web ERP immediately triggers a callback in the Flutter app.
class RealtimeSyncHandle {
  final RealtimeChannel _channel;
  Timer? _debounce;

  RealtimeSyncHandle(this._channel);

  void dispose() {
    _debounce?.cancel();
    Supabase.instance.client.removeChannel(_channel);
  }
}

RealtimeSyncHandle subscribeToTables(
  List<String> tables,
  VoidCallback onSync,
) {
  final client = Supabase.instance.client;
  final name = 'mobile-${tables.join('-').toLowerCase()}-${DateTime.now().millisecondsSinceEpoch}';
  final channel = client.channel(name);
  Timer? debounce;

  for (final table in tables) {
    channel.onPostgresChanges(
      event: PostgresChangeEvent.all,
      schema: 'public',
      table: table,
      callback: (_) {
        debounce?.cancel();
        debounce = Timer(const Duration(milliseconds: 350), onSync);
      },
    );
  }

  channel.subscribe();
  return RealtimeSyncHandle(channel);
}
