/// Decodifica os campos da chave de acesso de 44 dígitos — padrão
/// NACIONAL, igual em NF-e e NFC-e de qualquer estado:
///
///   cUF(2) AAMM(4) CNPJ(14) mod(2) série(3) nNF(9) tpEmis(1) cNF(8) cDV(1)
///
/// Dá pra saber o CNPJ do emissor e o estado sem nenhuma chamada de rede
/// — só a chave. O restante do cupom (itens, preços) precisa mesmo da
/// consulta ao portal da SEFAZ (fora deste arquivo).
class ChaveAcesso {
  const ChaveAcesso({
    required this.codigoUf,
    required this.anoEmissao,
    required this.mesEmissao,
    required this.cnpjEmitente,
    required this.modelo,
    required this.serie,
    required this.numero,
  });

  /// Código IBGE do estado (2 dígitos) — ex.: '41' = Paraná.
  final String codigoUf;

  /// Ano com 2 dígitos (ex.: 26 = 2026).
  final int anoEmissao;
  final int mesEmissao;

  /// 14 dígitos, sem formatação (sem pontos/traço/barra).
  final String cnpjEmitente;

  /// '65' = NFC-e, '55' = NF-e.
  final String modelo;
  final String serie;
  final String numero;

  bool get isNfce => modelo == '65';
}

/// Sigla da UF a partir do código IBGE de 2 dígitos usado na chave de
/// acesso. Não exaustivo além dos 27 — se algum dia vier um código novo,
/// melhor não adivinhar.
const _ufPorCodigo = <String, String>{
  '11': 'RO', '12': 'AC', '13': 'AM', '14': 'RR', '15': 'PA', '16': 'AP',
  '17': 'TO', '21': 'MA', '22': 'PI', '23': 'CE', '24': 'RN', '25': 'PB',
  '26': 'PE', '27': 'AL', '28': 'SE', '29': 'BA', '31': 'MG', '32': 'ES',
  '33': 'RJ', '35': 'SP', '41': 'PR', '42': 'SC', '43': 'RS', '50': 'MS',
  '51': 'MT', '52': 'GO', '53': 'DF',
};

/// Sigla da UF (ex.: 'PR'), ou null se o código não for reconhecido.
String? ufDoCodigo(String codigoUf) => _ufPorCodigo[codigoUf];

/// null se [chave] não tiver exatamente 44 dígitos.
ChaveAcesso? parseChaveAcesso(String chave) {
  if (!RegExp(r'^\d{44}$').hasMatch(chave)) return null;

  return ChaveAcesso(
    codigoUf: chave.substring(0, 2),
    anoEmissao: int.parse(chave.substring(2, 4)),
    mesEmissao: int.parse(chave.substring(4, 6)),
    cnpjEmitente: chave.substring(6, 20),
    modelo: chave.substring(20, 22),
    serie: chave.substring(22, 25),
    numero: chave.substring(25, 34),
  );
}
