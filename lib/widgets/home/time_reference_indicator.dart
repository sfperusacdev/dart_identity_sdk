import 'package:dart_identity_sdk/kdialogs/kdialogs.dart';
import 'package:dart_identity_sdk/src/managers/time/time_manager.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class TimeReferenceIndicator extends StatelessWidget {
  const TimeReferenceIndicator({super.key});

  @override
  Widget build(BuildContext context) => const _TimeReferenceView();
}

class _TimeReferenceView extends StatefulWidget {
  final bool details;

  const _TimeReferenceView({this.details = false});

  @override
  State<_TimeReferenceView> createState() => _TimeReferenceViewState();
}

class _TimeReferenceViewState extends State<_TimeReferenceView> {
  late final Stream<int> _ticks;

  @override
  void initState() {
    super.initState();
    _ticks = Stream<int>.periodic(const Duration(seconds: 1), (tick) => tick);
  }

  String _milliseconds(double? value, {String prefix = ''}) =>
      value == null ? '—' : '$prefix${value.toStringAsFixed(2)} ms';

  String _humanizedOffset(double? value) {
    if (value == null) return '—';
    final sign = value < 0 ? '−' : '+';
    final milliseconds = value.abs();
    if (milliseconds < 1000) {
      return '$sign${milliseconds.toStringAsFixed(2)} ms';
    }
    if (milliseconds < 60000) {
      return '$sign${(milliseconds / 1000).toStringAsFixed(2)} s';
    }
    final seconds = (milliseconds / 1000).floor();
    final minutes = seconds ~/ 60;
    if (minutes < 60) {
      return '$sign$minutes min ${seconds % 60} s';
    }
    final remainingMinutes = (minutes % 60).toString().padLeft(2, '0');
    return '$sign${minutes ~/ 60} h $remainingMinutes min';
  }

  String _age(Duration? age) {
    if (age == null) return '—';
    if (age.inHours > 0) {
      return 'Hace ${age.inHours} h ${age.inMinutes.remainder(60)} min';
    }
    if (age.inMinutes > 0) return 'Hace ${age.inMinutes} min';
    return 'Hace ${age.inSeconds} s';
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: _ticks,
      builder: (context, snapshot) {
        final status = TimeManagerSDK.status;
        final reference = status.isAvailable ? TimeManagerSDK.now() : null;
        final local = DateTime.now();
        final offset = reference == null
            ? null
            : reference.difference(local).inMicroseconds / 1000;
        final offsetText = _milliseconds(
          offset,
          prefix: offset != null && offset >= 0 ? '+' : '',
        );

        if (!widget.details) {
          return Semantics(
            button: true,
            label: 'Ver detalles de referencia horaria',
            child: GestureDetector(
              key: const ValueKey('time-reference-indicator'),
              behavior: HitTestBehavior.opaque,
              onTap: () => showKDialogContent<void>(
                context,
                title: 'Referencia horaria',
                builder: (_) => const _TimeReferenceView(details: true),
              ),
              child: Text(
                'Δ ${_humanizedOffset(offset)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.white,
                    ),
              ),
            ),
          );
        }

        final timeFormat = DateFormat('HH:mm:ss.SSS');
        final quality = switch (status.quality) {
          TimeReferenceQuality.valid => 'Válida',
          TimeReferenceQuality.degraded => 'Degradada',
          TimeReferenceQuality.unavailable => 'No disponible',
          TimeReferenceQuality.disabled => 'Desactivada',
        };
        final rows = <String, String>{
          'Hora de referencia':
              reference == null ? '—' : timeFormat.format(reference.toLocal()),
          'Hora del dispositivo': timeFormat.format(local),
          'Desfase': offsetText,
          'Incertidumbre':
              _milliseconds(status.uncertaintyMilliseconds, prefix: '±'),
          'Estado': quality,
          'Última sincronización': _age(status.age),
          'Latencia': _milliseconds(status.latencyMilliseconds),
          'Corrigiendo': status.correcting ? 'Sí' : 'No',
          'Corroborada': status.corroborated ? 'Sí' : 'No',
          'Recuperada': status.recovered ? 'Sí' : 'No',
          if (status.lastError != null) 'Último error': status.lastError!,
        };
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in rows.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(entry.key)),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(entry.value, textAlign: TextAlign.end),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
