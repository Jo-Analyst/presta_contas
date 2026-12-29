import 'package:intl/intl.dart';

/// Utilitário central de datas para garantir separação rigorosa:
/// - SQLite (`BETWEEN`, `ORDER BY`, `strftime`): ISO `yyyy-MM-DD`
/// - Interface, `DatePicker` (`pt_BR`), PDF e rótulos: `dd/MM/yyyy`
/// - Nomes de arquivos exportados: `dd-MM-yyyy` (nunca `/`)
class DateUtilsBr {
  DateUtilsBr._();

  static final DateFormat _isoFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat _brFormat = DateFormat('dd/MM/yyyy', 'pt_BR');
  static final DateFormat _fileFormat = DateFormat('dd-MM-yyyy');
  static final DateFormat _brDateTimeFormat =
      DateFormat('dd/MM/yyyy HH:mm', 'pt_BR');
  static final DateFormat _brDateTimeSegundosFormat =
      DateFormat('dd/MM/yyyy HH:mm:ss', 'pt_BR');
  static final DateFormat _fileDateTimeFormat = DateFormat('dd-MM-yyyy_HHmm');
  static final DateFormat _mesAnoFormat = DateFormat('MMMM/yyyy', 'pt_BR');

  static final RegExp _isoRegex = RegExp(r'^\d{4}-\d{2}-\d{2}$');
  static final RegExp _brRegex = RegExp(r'^\d{2}/\d{2}/\d{4}$');

  /// Remove horário mantendo apenas ano, mês e dia locais (evita shift de fuso).
  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Converte [DateTime] para ISO `yyyy-MM-DD` (armazenamento e queries SQLite).
  static String toIso(DateTime date) => _isoFormat.format(dateOnly(date));

  /// Converte [DateTime] para `dd/MM/yyyy` (UI, PDF, rótulos).
  static String toBr(DateTime date) => _brFormat.format(dateOnly(date));

  /// Converte [DateTime] para `dd-MM-yyyy` (nomes de arquivos exportados).
  static String toFileName(DateTime date) => _fileFormat.format(dateOnly(date));

  /// Converte [DateTime] para `dd/MM/yyyy HH:mm`.
  static String toBrDateTime(DateTime dateTime) =>
      _brDateTimeFormat.format(dateTime);

  /// Converte [DateTime] para `dd/MM/yyyy HH:mm:ss` (com segundos).
  static String toBrDateTimeComSegundos(DateTime dateTime) =>
      _brDateTimeSegundosFormat.format(dateTime);

  /// Converte [DateTime] para `dd-MM-yyyy_HHmm` (arquivos de backup/exportação).
  static String toFileDateTime(DateTime dateTime) =>
      _fileDateTimeFormat.format(dateTime);

  /// Rótulo de mês/ano em português (ex.: `Dezembro/2026`).
  static String toMesAnoLabel(int ano, int mes) {
    final text = _mesAnoFormat.format(DateTime(ano, mes, 1));
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  /// Faz parse seguro de data ISO (`yyyy-MM-DD`) para [DateTime] local.
  static DateTime parseIso(String value) {
    final trimmed = value.trim();
    if (!_isoRegex.hasMatch(trimmed)) {
      throw FormatException('Data ISO inválida (esperado yyyy-MM-DD): $value');
    }
    final parts = trimmed.split('-');
    final year = int.parse(parts[0]);
    final month = int.parse(parts[1]);
    final day = int.parse(parts[2]);
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      throw FormatException('Data ISO inexistente no calendário: $value');
    }
    return parsed;
  }

  /// Faz parse seguro de data brasileira (`dd/MM/yyyy`) para [DateTime] local.
  static DateTime? tryParseBr(String value) {
    final trimmed = value.trim();
    if (!_brRegex.hasMatch(trimmed)) return null;
    final parts = trimmed.split('/');
    final day = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final year = int.tryParse(parts[2]);
    if (day == null || month == null || year == null) return null;
    final parsed = DateTime(year, month, day);
    if (parsed.year != year || parsed.month != month || parsed.day != day) {
      return null;
    }
    return parsed;
  }

  /// Converte ISO (`yyyy-MM-DD`) diretamente para `dd/MM/yyyy`.
  static String isoToBr(String isoDate) => toBr(parseIso(isoDate));

  /// Converte ISO (`yyyy-MM-DD`) diretamente para `dd-MM-yyyy` (uso em arquivos).
  static String isoToFileName(String isoDate) => toFileName(parseIso(isoDate));

  /// Retorna `dd/MM/yyyy` para exibição de string ISO de data/hora (`yyyy-MM-DDTHH:mm...`).
  static String isoDateTimeToBr(String isoDateTime) {
    final parsed = DateTime.tryParse(isoDateTime);
    if (parsed == null) return isoDateTime;
    return toBrDateTime(parsed.toLocal());
  }

  /// Primeiro dia do ano informado.
  static DateTime startOfYear(int year) => DateTime(year, 1, 1);

  /// Último dia do ano informado.
  static DateTime endOfYear(int year) => DateTime(year, 12, 31);

  /// Primeiro dia do mês/ano informado.
  static DateTime startOfMonth(int year, int month) => DateTime(year, month, 1);

  /// Último dia do mês/ano informado.
  static DateTime endOfMonth(int year, int month) =>
      DateTime(year, month + 1, 0);

  /// Formata intervalo no padrão obrigatório `dd/MM/yyyy a dd/MM/yyyy`.
  static String formatIntervaloBr(DateTime inicio, DateTime fim) =>
      '${toBr(inicio)} a ${toBr(fim)}';

  /// Formata intervalo seguro para nome de arquivo (`dd-MM-yyyy_a_dd-MM-yyyy`).
  static String formatIntervaloArquivo(DateTime inicio, DateTime fim) =>
      '${toFileName(inicio)}_a_${toFileName(fim)}';

  /// Remove caracteres inválidos e barras para uso seguro em nomes de arquivo.
  static String sanitizeFileSegment(String raw) {
    final normalized = raw
        .trim()
        .replaceAll('/', '-')
        .replaceAll('\\', '-')
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return normalized.isEmpty ? 'geral' : normalized.toLowerCase();
  }
}

