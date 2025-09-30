enum FaceSdkError { invalidSerialNumber, notInitialized, cameraDenied, noFaceDetected, modelLoadFailed }

class FaceSdkException implements Exception {
  const FaceSdkException(this.code, [this.message]);

  final FaceSdkError code;
  final String? message;

  @override
  String toString() => 'FaceSdkException(${code.name}${message != null ? ': $message' : ''})';
}
