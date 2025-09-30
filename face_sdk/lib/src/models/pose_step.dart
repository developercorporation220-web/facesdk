enum PoseStep {
  blink('Kedipkan kedua mata Anda'),
  smile('Tersenyumlah'),
  turnRight('Hadapkan wajah Anda ke kanan'),
  turnLeft('Hadapkan wajah Anda ke kiri');

  const PoseStep(this.instruction);
  final String instruction;
}
