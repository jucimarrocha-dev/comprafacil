/// Reconhece e decodifica a URL de consulta que vem no QR code de um
/// cupom fiscal (NFC-e). O formato é padrão NACIONAL — o mesmo em todos
/// os estados, só o domínio do portal muda:
///
///   `https://<portal-do-estado>/...?p=<chave44>|<versao>|<tpAmb>`
///     `[|<dia>|<vNF>|<tpIdDest>|<idDest>|<assinatura>]`
///
/// Fonte: manual de orientação do contribuinte (MOC) da NFC-e, seção QR
/// Code — conferido contra o portal do Paraná (sped.fazenda.pr.gov.br).
class NfceQrCode {
  const NfceQrCode({
    required this.chaveAcesso,
    required this.versao,
    required this.ambiente,
    required this.url,
  });

  /// 44 dígitos.
  final String chaveAcesso;
  final String versao;

  /// '1' = produção (cupom real), '2' = homologação (teste).
  final String ambiente;
  final Uri url;

  bool get isProducao => ambiente == '1';
}

/// null se o texto escaneado não for uma URL de NFC-e reconhecível —
/// por exemplo, é o código de barras comum de um produto.
NfceQrCode? parseNfceQrCode(String raw) {
  final uri = Uri.tryParse(raw.trim());
  if (uri == null || !uri.hasScheme || !uri.hasAuthority) return null;

  final p = uri.queryParameters['p'];
  if (p == null) return null;

  final partes = p.split('|');
  if (partes.length < 3) return null;

  final chave = partes[0];
  if (!RegExp(r'^\d{44}$').hasMatch(chave)) return null;

  return NfceQrCode(
    chaveAcesso: chave,
    versao: partes[1],
    ambiente: partes[2],
    url: uri,
  );
}
