import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/errors/app_exception.dart';
import '../core/utils/date_utils_br.dart';
import '../models/comprovante.dart';

/// Gerencia seleção, validação, hash SHA-256 e armazenamento seguro de comprovantes.
class ArquivoComprovanteService {
  static const List<String> extensoesImagem = ['jpg', 'jpeg', 'png', 'webp'];
  static const List<String> extensoesPermitidas = [...extensoesImagem, 'pdf'];
  static const int tamanhoMaximoBytes = 15 * 1024 * 1024; // 15 MB

  /// Abre o seletor nativo permitindo múltiplos arquivos
  /// (imagens ou PDF). Retorna lista vazia se o usuário cancelar.
  Future<List<File>> selecionarArquivosComprovante() async {
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: extensoesPermitidas,
        dialogTitle: 'Selecionar comprovantes (imagens ou PDF)',
      );
      final arquivos = <File>[];
      for (final item in picked) {
        final path = item.path;
        if (path == null || path.isEmpty) {
          throw const FileOperationException(
            'Não foi possível acessar o caminho de um dos arquivos selecionados.',
          );
        }
        arquivos.add(File(path));
      }
      return arquivos;
    } on AppException {
      rethrow;
    } catch (e) {
      throw FileOperationException(
        'Erro ao abrir seletor de comprovante.',
        cause: e,
      );
    }
  }

  /// Copia o arquivo para o diretório interno do app e calcula o SHA-256.
  Future<Comprovante> importarParaLancamento({
    required int lancamentoId,
    required File arquivoOrigem,
  }) async {
    if (!await arquivoOrigem.exists()) {
      throw const FileOperationException('O arquivo selecionado não existe.');
    }

    final tamanho = await arquivoOrigem.length();
    if (tamanho <= 0) {
      throw const ValidationException('O arquivo selecionado está vazio.');
    }
    if (tamanho > tamanhoMaximoBytes) {
      throw const ValidationException(
        'O comprovante excede o limite máximo permitido de 15 MB.',
      );
    }

    final nomeOriginal = p.basename(arquivoOrigem.path);
    final extensao = p.extension(nomeOriginal).replaceFirst('.', '').toLowerCase();

    if (!extensoesPermitidas.contains(extensao)) {
      throw ValidationException(
        'Formato não suportado (.$extensao). Utilize PNG, JPG, WEBP ou PDF.',
      );
    }

    final tipo = extensoesImagem.contains(extensao)
        ? TipoArquivoComprovante.imagem
        : TipoArquivoComprovante.pdf;

    try {
      final bytes = await arquivoOrigem.readAsBytes();
      final hash = sha256.convert(bytes).toString();

      final supportDir = await getApplicationSupportDirectory();
      final targetDir = Directory(
        p.join(supportDir.path, 'comprovantes', '$lancamentoId'),
      );
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }

      final baseSanitizado = DateUtilsBr.sanitizeFileSegment(
        p.basenameWithoutExtension(nomeOriginal),
      );
      final stamp = DateUtilsBr.toFileDateTime(DateTime.now());
      final fileName = '${stamp}_${hash.substring(0, 8)}_$baseSanitizado.$extensao';
      final destino = File(p.join(targetDir.path, fileName));

      await destino.writeAsBytes(bytes, flush: true);

      return Comprovante(
        lancamentoId: lancamentoId,
        nomeOriginal: nomeOriginal,
        caminhoArquivo: destino.path,
        tipoArquivo: tipo,
        sha256: hash,
        tamanhoBytes: tamanho,
      );
    } catch (e) {
      throw FileOperationException(
        'Falha ao copiar comprovante para o armazenamento seguro do app.',
        cause: e,
      );
    }
  }

  Future<void> removerArquivoFisico(Comprovante comprovante) async {
    try {
      final file = File(comprovante.caminhoArquivo);
      if (await file.exists()) {
        await file.delete();
      }
    } catch (_) {
      // Registro de banco já foi removido; falha física não deve bloquear o fluxo.
    }
  }
}
