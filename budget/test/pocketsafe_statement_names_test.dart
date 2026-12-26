import 'package:budget/pocketsafe/statementCsv.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('statement names lose the bank codes', () {
    expect(cleanStatementTitle("TPA-CAFE EXEMPLO        LOULE"), "CAFE EXEMPLO LOULE");
    expect(cleanStatementTitle("TPA-LJ12345-CENTRO      1000-001 LISBOA"), "LJ12345-CENTRO LISBOA");
    expect(cleanStatementTitle("TRANSF.009900001234567890123 2W000000001"), "Transferência");
    expect(cleanStatementTitle("TRANSF.009900001234567890123 2W000000001", pt: false), "Transfer");
    expect(cleanStatementTitle("PAG.PAG-ESTADO"), "PAG-ESTADO");
    expect(cleanStatementTitle("ANA M S COSTA"), "ANA M S COSTA");
    expect(cleanStatementTitle("Transf. 74JOAO SILVA"), "Transf. 74JOAO SILVA");
    expect(cleanStatementTitle("MANUTENÇÃO DE CONTA"), "MANUTENÇÃO DE CONTA");
    expect(cleanStatementTitle("Pagamento de Amort./Renda3882-001112"), "Pagamento de Amort./Renda3882-001112");
  });

  test('bank codes read as words', () {
    const names = {
      "TRF IMEDIATA C/CARTAO (MBWAY)-APP TERCEIROS P/ ANA EXEMPLO": "Ana Exemplo",
      "Trf Imediata C/cartao (mbway)-app Terceiros P/ Ana Exemplo": "Ana Exemplo", // as saved before
      "TRF MBWAY DE RUI  EXEMPLO": "Rui Exemplo",
      "TRF IMEDIATA SEPA+ DE RUI DA SILVA": "Rui Silva",
      "TRF CRED SEPA+ DE EMPRESA EXEMPLO": "Empresa Exemplo",
      "TRF IMEDIATA SEPA+ Online PARA ANA": "Ana",
      "COM S/ TRF IMEDIATA C/CARTAO (MBWAY)-APP TERCEIROS": "Comissão, MB WAY",
      "IMP SELO S/ COM TRF IMEDIATA C/CARTAO (MBWAY)-APP TERCEIROS": "Imposto do selo, MB WAY",
      "IMP SELO S/ COMISSAO PROCESSAMENTO TRANSACAO INTERNACIONAL": "Imposto do selo, pagamento internacional",
      "COMISSAO PROC. TRANSACAO INTERNACIONAL CARTAO 977": "Comissão, pagamento internacional",
      "COMPRA MBWAY CARTAO 977 LOJA EXEMPLO LOULE": "Loja Exemplo",
      "Internet Cartao Loja Exemplo": "Loja Exemplo",
      "WWW.AMAZON EUR CARTAO": "Amazon",
      "TPA-CAFE EXEMPLO LOULE": "Cafe Exemplo",
    };
    for (final e in names.entries) expect(bankLineName(e.key), e.value);
    // names people write, and the readable ones, stay
    for (final n in ["MB WAY para Ana", "Transferência de Rui", "Transfer from Ana", "Transferência", "Compras do mês", "Comissão, MB WAY",
        "Transf. 74JOAO SILVA", "Internet", "Imposto do carro", "Amazon"]) expect(readableBankName(n), null, reason: n);
    expect(readableBankName("TRF MBWAY DE RUI", pt: false), "Rui");
  });

  test('bank named in the file', () {
    expect(statementBank("Extrato Millennium BCP"), "millennium");
    expect(statementBank("Extrato Novo Banco"), "novo banco");
    expect(statementBank("Data;Descritivo;Montante"), null);
  });
}
