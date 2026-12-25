import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../models/activity_result.dart';
import '../../models/child_profile.dart';

/// Informe PDF del cribado, pensado para llevarlo al especialista.
///
/// Contiene los datos del niño, el resultado del modelo (probabilidad,
/// confianza y nivel de riesgo con sus bandas calibradas), la
/// recomendación, la versión del modelo y el disclaimer clínico completo.
class ScreeningReportService {
  static const _ink = PdfColor.fromInt(0xFF0B0B0B);
  static const _inkSoft = PdfColor.fromInt(0xFF52514E);
  static const _accent = PdfColor.fromInt(0xFF2A78D6);
  static const _border = PdfColor.fromInt(0xFFC3C2B7);

  static const _riskColors = {
    'Bajo': PdfColor.fromInt(0xFF0CA30C),
    'Medio': PdfColor.fromInt(0xFFC98500),
    'Alto': PdfColor.fromInt(0xFFD03B3B),
  };

  static const _replacements = {
    '\u2014': '-', // raya
    '\u2013': '-', // semirraya
    '\u2212': '-', // signo menos
    '\u2018': "'",
    '\u2019': "'",
    '\u201C': '"',
    '\u201D': '"',
    '\u2026': '...',
    '\u2022': '\u00B7',
    '\u00A0': ' ',
  };

  /// Deja el texto en los caracteres que la fuente del PDF sabe dibujar.
  ///
  /// La fuente integrada solo cubre Latin-1: una raya o unas comillas
  /// tipográficas salían como un recuadro. Se sustituyen por su equivalente
  /// y cualquier otro carácter fuera de ese rango se cambia por `?`.
  static String pdfSafe(String text) {
    final buffer = StringBuffer();
    for (final rune in text.runes) {
      final char = String.fromCharCode(rune);
      final replacement = _replacements[char];
      if (replacement != null) {
        buffer.write(replacement);
      } else if (rune <= 0xFF) {
        buffer.write(char);
      } else {
        buffer.write('?');
      }
    }
    return buffer.toString();
  }

  /// Genera el PDF y abre el diálogo de compartir del sistema.
  Future<void> shareReport({
    required ActivityResult result,
    required ChildProfile child,
    String? tutorName,
  }) async {
    final bytes = await buildPdf(
      result: result,
      child: child,
      tutorName: tutorName,
    );
    final date = result.timestamp;
    final stamp = '${date.year}-${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'cribado_dislexia_$stamp.pdf',
    );
  }

  Future<Uint8List> buildPdf({
    required ActivityResult result,
    required ChildProfile child,
    String? tutorName,
  }) async {
    final doc = pw.Document();
    final riskLevel = pdfSafe(result.riskLevel);
    final riskColor = _riskColors[result.riskLevel] ?? _inkSoft;
    final recommendation = pdfSafe(
      (result.details['recommendation'] as String?) ?? '',
    );
    final modelVersion = pdfSafe(
      (result.details['model_version'] as String?) ?? 'desconocida',
    );
    final totalRounds = result.details['total_rounds']?.toString() ?? '-';
    final date = result.timestamp;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(48),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            _header(date),
            pw.SizedBox(height: 20),
            _sectionTitle('Datos del niño/a'),
            _childTable(child, tutorName),
            pw.SizedBox(height: 18),
            _sectionTitle('Resultado del cribado'),
            _resultBox(result, riskLevel, riskColor, totalRounds),
            pw.SizedBox(height: 18),
            _sectionTitle('Recomendación'),
            pw.Text(
              recommendation,
              style: const pw.TextStyle(
                fontSize: 10.5,
                color: _ink,
                lineSpacing: 3,
              ),
            ),
            pw.Spacer(),
            _disclaimer(),
            pw.SizedBox(height: 10),
            _footer(modelVersion),
          ],
        ),
      ),
    );

    return doc.save();
  }

  pw.Widget _header(DateTime date) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'Informe de Cribado de Dislexia',
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
                color: _accent,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Resultado orientativo generado por un modelo de '
              'machine learning. NO es un diagnóstico',
              style: const pw.TextStyle(fontSize: 9.5, color: _inkSoft),
            ),
          ],
        ),
        pw.Text(
          '${date.day.toString().padLeft(2, '0')}/'
          '${date.month.toString().padLeft(2, '0')}/${date.year}',
          style: const pw.TextStyle(fontSize: 10, color: _inkSoft),
        ),
      ],
    );
  }

  pw.Widget _sectionTitle(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        text.toUpperCase(),
        style: pw.TextStyle(
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
          color: _inkSoft,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  pw.Widget _childTable(ChildProfile child, String? tutorName) {
    pw.Widget row(String label, String value) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
          child: pw.Row(
            children: [
              pw.SizedBox(
                width: 150,
                child: pw.Text(
                  label,
                  style: const pw.TextStyle(fontSize: 10, color: _inkSoft),
                ),
              ),
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: 10.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _ink,
                ),
              ),
            ],
          ),
        );

    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Column(
        children: [
          row('Nombre', pdfSafe(child.name)),
          row('Edad', '${child.age} años'),
          row('Género', child.gender == 'Female' ? 'Femenino' : 'Masculino'),
          row('Español como lengua materna', child.nativeLang ? 'Sí' : 'No'),
          row('Habla otro idioma', child.otherLang ? 'Sí' : 'No'),
          if (tutorName != null) row('Tutor/a', pdfSafe(tutorName)),
        ],
      ),
    );
  }

  pw.Widget _resultBox(
    ActivityResult result,
    String riskLevel,
    PdfColor riskColor,
    String totalRounds,
  ) {
    pw.Widget metric(String label, String value, {PdfColor? color}) =>
        pw.Expanded(
          child: pw.Column(
            children: [
              pw.Text(
                value,
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                  color: color ?? _ink,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                label,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 8.5, color: _inkSoft),
              ),
            ],
          ),
        );

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(vertical: 14, horizontal: 12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _border, width: 0.8),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Row(
        children: [
          metric('Nivel de riesgo', riskLevel, color: riskColor),
          if (!result.isInconclusive) ...[
            metric(
              'Probabilidad calibrada',
              '${result.probability.toStringAsFixed(1)}%',
            ),
            metric(
              'Confianza del modelo',
              '${result.confidence.toStringAsFixed(0)}%',
            ),
          ],
          metric('Tareas evaluadas', totalRounds),
        ],
      ),
    );
  }

  pw.Widget _disclaimer() {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFF0EFEC),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Text(
        'AVISO IMPORTANTE: este informe es el resultado de un cribado '
        'orientativo basado en el desempeño en mini-juegos y NO constituye '
        'un diagnóstico de dislexia. El diagnóstico solo puede realizarlo '
        'un profesional especializado mediante una evaluación completa. '
        'Se recomienda compartir este informe con el especialista como '
        'información complementaria.',
        style: const pw.TextStyle(
          fontSize: 8.5,
          color: _inkSoft,
          lineSpacing: 2.5,
        ),
      ),
    );
  }

  pw.Widget _footer(String modelVersion) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          'DyslexiaApp · modelo de cribado v$modelVersion',
          style: const pw.TextStyle(fontSize: 8, color: _inkSoft),
        ),
        pw.Text(
          'Entrenado con el dataset Dytective (edades 7-17)',
          style: const pw.TextStyle(fontSize: 8, color: _inkSoft),
        ),
      ],
    );
  }
}
