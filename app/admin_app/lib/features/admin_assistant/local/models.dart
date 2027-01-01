enum Model {
  small(
    '0.6',
    '50968a4468ef4233ed78cd7c3de230dd1d61a56b',
    396705472,
    'ac2d97712095a558e31573f62f466a3f9d93990898b0ec79d7c974c1780d524a',
  ),
  large(
    '1.7',
    'd7f544eead698dbd1f15126ef60b45a1e1933222',
    1107409472,
    'b139949c5bd74937ad8ed8c8cf3d9ffb1e99c866c823204dc42c0d91fa181897',
  );

  const Model(this.scale, this.version, this.bytes, this.digest);
  final String scale, version, digest;
  final int bytes;
  String get label => 'Qwen3-${scale}B';
  Uri get uri => Uri.https(
    'huggingface.co',
    '/unsloth/$label-GGUF/resolve/$version/$label-Q4_K_M.gguf',
  );
}

enum Phase {
  uninstalled,
  downloading,
  ready,
  loading,
  running,
  waiting,
  generating,
  cancelling,
  disposing,
  idle,
  error,
}

enum Mode { cloud, local, preferred }

class IntegrityReport {
  const IntegrityReport({
    required this.valid,
    required this.fullHash,
    required this.bytesRead,
    required this.elapsed,
    required this.fileRead,
  });

  final bool valid;
  final bool fullHash;
  final int bytesRead;
  final Duration elapsed;
  final Duration fileRead;
}

class LocalRequestMetrics {
  const LocalRequestMetrics({
    required this.elapsed,
    required this.verification,
    required this.fileRead,
    required this.verificationBytes,
    required this.fullHash,
    required this.modelLoadWall,
    required this.modelLoadNative,
    required this.promptEvaluation,
    required this.tokenGeneration,
    required this.generationWall,
    required this.toolExecution,
    required this.disposal,
    required this.promptTokens,
    required this.generatedTokens,
    required this.toolCalls,
    required this.generationCalls,
    required this.cancelled,
  });

  final Duration elapsed;
  final Duration verification;
  final Duration fileRead;
  final int verificationBytes;
  final bool fullHash;
  final Duration modelLoadWall;
  final Duration modelLoadNative;
  final Duration promptEvaluation;
  final Duration tokenGeneration;
  final Duration generationWall;
  final Duration toolExecution;
  final Duration disposal;
  final int promptTokens;
  final int generatedTokens;
  final int toolCalls;
  final int generationCalls;
  final bool cancelled;

  double get generatedTokensPerSecond => tokenGeneration.inMicroseconds <= 0
      ? 0
      : generatedTokens *
            Duration.microsecondsPerSecond /
            tokenGeneration.inMicroseconds;
}
