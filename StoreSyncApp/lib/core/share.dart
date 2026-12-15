import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Envia um arquivo pela folha de compartilhamento do sistema (WhatsApp, e-mail, salvar…).
typedef Compartilhar = Future<void> Function(List<int> bytes, String nome, String mime);

/// Os testes trocam por uma função que só guarda o que foi enviado.
final compartilharProvider = Provider<Compartilhar>((ref) => compartilharArquivo);

Future<void> compartilharArquivo(List<int> bytes, String nome, String mime) async {
  final dir = await getTemporaryDirectory();
  final arquivo = File('${dir.path}${Platform.pathSeparator}$nome');
  await arquivo.writeAsBytes(Uint8List.fromList(bytes), flush: true);
  await SharePlus.instance.share(ShareParams(files: [XFile(arquivo.path, mimeType: mime, name: nome)], title: nome));
}

/// Comprovante em texto (WhatsApp, e-mail…).
typedef CompartilharTexto = Future<void> Function(String texto, {String? assunto});

final compartilharTextoProvider = Provider<CompartilharTexto>((ref) => compartilharTexto);

Future<void> compartilharTexto(String texto, {String? assunto}) async {
  await SharePlus.instance.share(ShareParams(text: texto, subject: assunto, title: assunto));
}
