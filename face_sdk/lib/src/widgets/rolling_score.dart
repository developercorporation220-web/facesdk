/// Rata-rata skor dari N frame terakhir (rolling window).
class RollingScore {
  RollingScore(this.size);

  final int size;
  final List<double> _values = [];

  void add(double v) {
    _values.add(v);
    if (_values.length > size) _values.removeAt(0);
  }

  bool get isFull => _values.length >= size;
  double get average => _values.isEmpty ? 0 : _values.reduce((a, b) => a + b) / _values.length;
  void clear() => _values.clear();
}
