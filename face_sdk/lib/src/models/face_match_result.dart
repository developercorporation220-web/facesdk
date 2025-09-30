class FaceMatchResult {
  const FaceMatchResult({
    required this.similarity,
    required this.isMatch,
    this.faceFoundA = true,
    this.faceFoundB = true,
  });

  /// Tingkat kemiripan 0.0 - 1.0 (0.93 = 93,0%).
  final double similarity;

  /// true bila similarity >= matchThreshold.
  final bool isMatch;

  final bool faceFoundA;
  final bool faceFoundB;
}
