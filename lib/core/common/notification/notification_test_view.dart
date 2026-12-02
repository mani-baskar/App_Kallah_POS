import 'package:flutter/material.dart';
import 'notification_engine.dart';

class NotificationTestView extends StatefulWidget {
  const NotificationTestView({super.key, required this.engine});
  final NotificationEngine engine;
  @override
  State<NotificationTestView> createState() => _NotificationTestViewState();
}
class _NotificationTestViewState extends State<NotificationTestView> {
  final _title = TextEditingController(text: 'Test notification');
  final _message = TextEditingController(text: 'Notification engine test');
  NotificationPriority _priority = NotificationPriority.info;
  NotificationDelivery _delivery = NotificationDelivery.inApp;
  String _status = '';
  String? _lastId, _eventKey;
  bool _busy = false;
  NotificationEngine get engine => widget.engine;
  Future<void> _run(Future<void> Function() task) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await task();
      if (mounted) setState(() => _status = 'Completed');
    } catch (e) {
      if (mounted) setState(() => _status = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }
  Future<void> _publish({bool duplicate = false, bool scheduled = false, bool wrongRole = false}) async {
    final now = DateTime.now();
    if (!duplicate || _eventKey == null) _eventKey = now.microsecondsSinceEpoch.toString();
    _lastId = await engine.publish(source: 'developer.test', eventKey: _eventKey!,
      title: _title.text, message: _message.text, priority: _priority, delivery: _delivery,
      target: wrongRole ? const NotificationTarget(roles: ['__NO_MATCH__']) : NotificationTarget.currentDevice,
      scheduledAt: scheduled ? now.add(const Duration(seconds: 5)) : null,
      expiresAt: scheduled ? now.add(const Duration(seconds: 20)) : null,
      actionKey: 'notification.test');
  }
  @override
  void dispose() { _title.dispose(); _message.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => StreamBuilder<List<NotificationEntry>>(
    stream: engine.watchNotifications(), initialData: engine.entries,
    builder: (context, snapshot) {
      final items = (snapshot.data ?? const <NotificationEntry>[])
          .where((n) => n.source == 'developer.test').toList();
      final prefs = engine.preferences;
      return ListView(padding: const EdgeInsets.all(16), children: [
        Text('Notification engine · local test', style: Theme.of(context).textTheme.titleLarge),
        TextField(controller: _title, decoration: const InputDecoration(labelText: 'Title')),
        TextField(controller: _message, decoration: const InputDecoration(labelText: 'Message')),
        DropdownButton<NotificationPriority>(value: _priority,
          items: NotificationPriority.values.map((v) => DropdownMenuItem(value: v, child: Text(v.name))).toList(),
          onChanged: (v) { if (v != null) setState(() => _priority = v); }),
        DropdownButton<NotificationDelivery>(value: _delivery,
          items: const [NotificationDelivery.inApp, NotificationDelivery.popup].map(
            (v) => DropdownMenuItem(value: v, child: Text(v.name))).toList(),
          onChanged: (v) { if (v != null) setState(() => _delivery = v); }),
        Wrap(spacing: 8, runSpacing: 8, children: [
          FilledButton(onPressed: _busy ? null : () => _run(() => _publish()), child: const Text('Publish')),
          OutlinedButton(onPressed: _busy ? null : () => _run(() => _publish(duplicate: true)), child: const Text('Duplicate')),
          OutlinedButton(onPressed: _busy ? null : () => _run(() => _publish(scheduled: true)), child: const Text('Schedule + expire')),
          OutlinedButton(onPressed: _busy ? null : () => _run(() => _publish(wrongRole: true)), child: const Text('Denied role')),
          OutlinedButton(onPressed: _busy || _lastId == null ? null : () => _run(() => engine.cancel(_lastId!)), child: const Text('Cancel last')),
          OutlinedButton(onPressed: _busy ? null : () => _run(() async {
            for (final n in items) { await engine.markAsRead(n.uid); }
          }), child: const Text('Read test items')),
          OutlinedButton(onPressed: _busy ? null : () => _run(() async {
            for (final n in items) { await engine.clear(n.uid); }
          }), child: const Text('Clear test items')),
        ]),
        Text(_status),
        Text('Test items: ${items.length} · Unread: ${items.where((n) => !n.read).length}'),
        SwitchListTile(title: const Text('Notifications enabled'), value: prefs.enabled,
          onChanged: (v) => _run(() => engine.updatePreferences(NotificationPreferences(
            enabled: v, muted: prefs.muted, sound: prefs.sound, vibration: prefs.vibration)))),
        SwitchListTile(title: const Text('Mute popups'), value: prefs.muted,
          onChanged: (v) => _run(() => engine.updatePreferences(NotificationPreferences(
            enabled: prefs.enabled, muted: v, sound: prefs.sound, vibration: prefs.vibration)))),
        SwitchListTile(title: const Text('Sound'), value: prefs.sound,
          onChanged: (v) => _run(() => engine.updatePreferences(NotificationPreferences(
            enabled: prefs.enabled, muted: prefs.muted, sound: v, vibration: prefs.vibration)))),
        SwitchListTile(title: const Text('Vibration'), value: prefs.vibration,
          onChanged: (v) => _run(() => engine.updatePreferences(NotificationPreferences(
            enabled: prefs.enabled, muted: prefs.muted, sound: prefs.sound, vibration: v)))),
        for (final n in items) ListTile(title: Text(n.title),
          subtitle: Text('${n.message} · ${n.priority.name} · ${n.read ? "read" : "unread"}'),
          onTap: () => _run(() async { await engine.executeAction(n.uid); await engine.markAsRead(n.uid); }),
          trailing: IconButton(icon: const Icon(Icons.close), onPressed: () => _run(() => engine.clear(n.uid)))),
      ]);
    });
}
