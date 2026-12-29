enum TipoArquivoComprovante {
  imagem('imagem', 'Imagem'),
  pdf('pdf', 'PDF');

  const TipoArquivoComprovante(this.codigo, this.label);

  final String codigo;
  final String label;

  static TipoArquivoComprovante fromCodigo(String value) {
    return switch (value.toLowerCase()) {
      'imagem' => TipoArquivoComprovante.imagem,
      'pdf' => TipoArquivoComprovante.pdf,
      _ => throw FormatException('Tipo de comprovante inválido: $value'),
    };
  }
}

class Comprovante {
  const Comprovante({
    this.id,
    required this.lancamentoId,
    required this.nomeOriginal,
    required this.caminhoArquivo,
    required this.tipoArquivo,
    required this.sha256,
    required this.tamanhoBytes,
    this.criadoEm,
  });

  final int? id;
  final int lancamentoId;
  final String nomeOriginal;
  final String caminhoArquivo;
  final TipoArquivoComprovante tipoArquivo;
  final String sha256;
  final int tamanhoBytes;
  final String? criadoEm;

  String get tamanhoFormatado {
    if (tamanhoBytes < 1024) return '$tamanhoBytes B';
    if (tamanhoBytes < 1024 * 1024) {
      return '${(tamanhoBytes / 1024).toStringAsFixed(1)} KB';
    }
    return '${(tamanhoBytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'lancamento_id': lancamentoId,
      'nome_original': nomeOriginal,
      'caminho_arquivo': caminhoArquivo,
      'tipo_arquivo': tipoArquivo.codigo,
      'sha256': sha256,
      'tamanho_bytes': tamanhoBytes,
      'criado_em': criadoEm ?? DateTime.now().toIso8601String(),
    };
  }

  factory Comprovante.fromMap(Map<String, Object?> map) {
    return Comprovante(
      id: map['id'] as int?,
      lancamentoId: map['lancamento_id'] as int,
      nomeOriginal: map['nome_original'] as String,
      caminhoArquivo: map['caminho_arquivo'] as String,
      tipoArquivo:
          TipoArquivoComprovante.fromCodigo(map['tipo_arquivo'] as String),
      sha256: map['sha256'] as String,
      tamanhoBytes: (map['tamanho_bytes'] as num).toInt(),
      criadoEm: map['criado_em'] as String?,
    );
  }
}

