String formatClock(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
}

String formatThreshold(double value) {
  return value.toStringAsFixed(2).replaceAll('.', ',');
}
