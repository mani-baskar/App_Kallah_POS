/// The only diagnostic projection contains a count. No caller-controlled
/// identifiers, filters, field lists or SQL reach SQLite.
abstract final class DeviceDataAccessPolicy {
  static const query = 'device.queue_summary';
  static const version = 1;
  static const permission = 'device.diagnostics.queue.read';
  static const purpose = 'sync_diagnostics';
  static const table = 'syn_queue';
  static const fields = ['pending_count'];
  static const countLimit = 1000;
  static const maxBytes = 256;
  static const maxLifetime = Duration(minutes: 5);
  static const timeout = Duration(seconds: 3);
}
