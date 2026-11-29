class ImageEditResult {
  final String imagePath;
  final Map<String, dynamic>? analysisData;

  /// analyze-instant's `analysis_token`, for `complete` (see
  /// `AnalyzeGarmentResult.analysisToken`).
  final String? analysisToken;

  ImageEditResult({
    required this.imagePath,
    this.analysisData,
    this.analysisToken,
  });
}
