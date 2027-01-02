import 'dart:async';
import 'dart:convert';
import 'package:dartssh2/dartssh2.dart';
import 'package:material_ui/material_ui.dart';

const probe = r'''
LC_ALL=C; export LC_ALL
awk '/^cpu /{printf "%.0f %.0f\n",$2+$3+$4+$5+$6+$7+$8+$9,$5+$6; exit}' /proc/stat
sleep 1
awk '/^cpu /{printf "%.0f %.0f\n",$2+$3+$4+$5+$6+$7+$8+$9,$5+$6; exit}' /proc/stat
awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END{if(t && a!="")print int(100*(t-a)/t)}' /proc/meminfo
df -Pk / | awk 'NR==2 {sub(/%/,"",$5);print $5}'
awk '{print int($1)}' /proc/uptime
awk '{print $1}' /proc/loadavg
''';

typedef Sample = ({int cpu, int memory, int disk, int uptime, double load});
Sample parseSample(String raw) {
  final fields = raw.trim().split(RegExp(r'\s+'));
  if (fields.length != 8) throw const FormatException();
  final v = fields.take(7).map(int.parse).toList();
  final total = v[2] - v[0], idle = v[3] - v[1];
  final load = double.parse(fields.last);
  if (total <= 0 ||
      idle < 0 ||
      idle > total ||
      v[4] < 0 ||
      v[4] > 100 ||
      v[5] < 0 ||
      v[5] > 100 ||
      v[6] < 0 ||
      !load.isFinite ||
      load < 0) {
    throw const FormatException();
  }
  return (
    cpu: (100 * (total - idle) / total).round(),
    memory: v[4],
    disk: v[5],
    uptime: v[6],
    load: load,
  );
}

class Monitor extends StatefulWidget {
  final Map<SSHClient, String> hosts;
  const Monitor(this.hosts, {super.key});
  @override
  State<Monitor> createState() => _MonitorState();
}

class _MonitorState extends State<Monitor> {
  final readings = <SSHClient, Sample?>{};
  final busy = <SSHClient>{};
  final channels = <SSHSession>{};
  Timer? timer;
  @override
  void dispose() {
    timer?.cancel();
    for (final c in channels) {
      c.close();
    }
    super.dispose();
  }

  Future<void> read(SSHClient client) async {
    if (!busy.add(client)) return;
    SSHSession? channel;
    try {
      final pending = client.execute(probe);
      channel = await pending.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          unawaited(
            pending.then<void>((v) => v.close(), onError: (Object _) {}),
          );
          throw TimeoutException('SSH');
        },
      );
      if (!mounted) return;
      channels.add(channel);
      final bytes = <int>[];
      await channel.stdout
          .forEach((part) {
            if (bytes.length + part.length > 1024) {
              throw const FormatException();
            }
            bytes.addAll(part);
          })
          .timeout(const Duration(seconds: 10));
      readings[client] = parseSample(ascii.decode(bytes));
    } catch (_) {
      readings[client] = null;
    } finally {
      if (channel != null) {
        channels.remove(channel);
        channel.close();
      }
      busy.remove(client);
      if (mounted) setState(() {});
    }
  }

  void refresh() {
    for (final c in widget.hosts.keys) {
      unawaited(read(c));
    }
    setState(() {});
  }

  Widget meter(String name, int value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        SizedBox(width: 84, child: Text(name)),
        Expanded(
          child: LinearProgressIndicator(
            value: value / 100,
            color: value >= 90 ? Colors.orange : Colors.teal,
          ),
        ),
        SizedBox(width: 54, child: Text('$value%', textAlign: TextAlign.end)),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Monitoring'),
      actions: [
        IconButton(
          tooltip: 'Refresh now',
          onPressed: widget.hosts.isEmpty || busy.isNotEmpty ? null : refresh,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Text(
          widget.hosts.isEmpty
              ? 'Connect to a Linux server first.'
              : 'Refresh runs read-only Linux commands on the open sessions below.',
        ),
        SwitchListTile(
          title: const Text('Refresh every 15 seconds'),
          value: timer != null,
          onChanged: widget.hosts.isEmpty
              ? null
              : (value) {
                  timer?.cancel();
                  timer = value
                      ? Timer.periodic(
                          const Duration(seconds: 15),
                          (_) => refresh(),
                        )
                      : null;
                  if (value) refresh();
                  setState(() {});
                },
        ),
        for (final entry in widget.hosts.entries)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.value,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (busy.contains(entry.key)) const LinearProgressIndicator(),
                  if (readings[entry.key] case final s?) ...[
                    meter('CPU', s.cpu),
                    meter('Memory', s.memory),
                    meter('Disk /', s.disk),
                    Text(
                      'Load (1m) ${s.load}   ·   Up ${s.uptime ~/ 86400}d ${s.uptime ~/ 3600 % 24}h ${s.uptime ~/ 60 % 60}m',
                    ),
                  ] else if (readings.containsKey(entry.key))
                    const Text(
                      'Unavailable. Check Linux support and SSH command access.',
                    ),
                ],
              ),
            ),
          ),
      ],
    ),
  );
}
