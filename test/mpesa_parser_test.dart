import 'package:flutter_test/flutter_test.dart';
import 'package:sms_fun/mpesa/parser.dart';
import 'package:sms_fun/mpesa/transaction.dart';

Tx? parse(String body, {DateTime? received}) =>
    parseMpesa(body, received: received ?? DateTime(2026, 11, 10, 12, 0));

void main() {
  group('parseMpesa', () {
    test('sent to a person strips the phone number and is a person', () {
      final t = parse(
          'UK9EP18EUG Confirmed. Ksh300.00 sent to WILFRED  KIOBO 0703420765 on 9/11/26 at 4:05 PM. New M-PESA balance is Ksh642.23. Transaction cost, Ksh7.00.  Amount you can transact within the day is 498,500.00.')!;
      expect(t.kind, TxKind.sent);
      expect(t.ref, 'UK9EP18EUG');
      expect(t.amount, 300);
      expect(t.fee, 7);
      expect(t.party, 'Wilfred Kiobo');
      expect(t.isPerson, isTrue);
      expect(t.balance, 642.23);
      expect(t.time, DateTime(2026, 11, 9, 16, 5));
      expect(t.flow, MoneyFlow.moneyOut);
    });

    test('sent to a paybill keeps the account and is not a person', () {
      final t = parse(
          'UK9EP17OP8 Confirmed. Ksh1,000.00 sent to Lipa na KCB for account 7869061 on 9/11/26 at 1:11 PM New M-PESA balance is Ksh1,149.23. Transaction cost, Ksh10.00.Amount you can transact within the day is 499,000.00.')!;
      expect(t.amount, 1000);
      expect(t.party, 'Lipa na KCB');
      expect(t.account, '7869061');
      expect(t.isPerson, isFalse);
      expect(t.fee, 10);
    });

    test('paid to a till drops the trailing full stop', () {
      final t = parse(
          'UKAEP1C2KW Confirmed. Ksh10.00 paid to NAOM MORAA NYABUTO. on 10/11/26 at 12:56 PM.New M-PESA balance is Ksh522.23. Transaction cost, Ksh0.00.')!;
      expect(t.kind, TxKind.paid);
      expect(t.party, 'NAOM MORAA NYABUTO');
      expect(t.time, DateTime(2026, 11, 10, 12, 56));
      expect(t.balance, 522.23);
    });

    test('uppercase KSH and a 12 AM time are handled', () {
      final t = parse(
          'UJ6EP8W0VJ Confirmed. KSH900.00 sent to SAFARICOM HOME for account 790936531 on 6/10/26 at 12:24 AM New M-PESA balance is KSH4,739.41. Transaction cost, KSH0.00.')!;
      expect(t.amount, 900);
      expect(t.balance, 4739.41);
      expect(t.time, DateTime(2026, 10, 6, 0, 24));
    });

    test('received strips masked and long trailing numbers', () {
      final a = parse(
          'UJB9T9LLBT Confirmed.You have received Ksh1,000.00 from DAVIS  MOGOI 0111***037 on 11/10/26 at 8:16 AM  New M-PESA balance is Ksh1,640.52.')!;
      expect(a.kind, TxKind.received);
      expect(a.party, 'Davis Mogoi');
      expect(a.flow, MoneyFlow.moneyIn);
      final b = parse(
          'UK1EP07EIU Confirmed.You have received Ksh3,000.00 from  ETICA CAPITAL LTD            3036873 on 1/11/26 at 4:18 PM New M-PESA balance is Ksh3,054.77.')!;
      expect(b.party, 'Etica Capital Ltd');
    });

    test('shouty or all-lowercase person names are title-cased, mixed case kept',
        () {
      Tx p(String name) => parse(
          'UK8EP15BW1 Confirmed. Ksh100.00 sent to $name 0796438130 on 8/11/26 at 8:03 PM. New M-PESA balance is Ksh860.23. Transaction cost, Ksh0.00.')!;
      expect(p('christine  nyagaka').party, 'Christine Nyagaka');
      expect(p("SHIRLEY ORANG'I").party, "Shirley Orang'i");
      expect(p('Gabriel  Okwenda').party, 'Gabriel Okwenda');
    });

    test('tills and paybills keep their original casing', () {
      final t = parse(
          'UKAEP1C2KW Confirmed. Ksh10.00 paid to PIONEER HOTEL. on 10/11/26 at 12:56 PM.New M-PESA balance is Ksh522.23. Transaction cost, Ksh0.00.')!;
      expect(t.party, 'PIONEER HOTEL');
    });

    test('a National Bank bulk payment is a move from your own account', () {
      final t = parse(
          'UJEEP9WVQB Confirmed.You have received Ksh85,000.00 from National Bank Bulk Payment 547701 on 14/10/26 at 4:30 PM New M-PESA balance is Ksh85,375.52.')!;
      expect(t.flow, MoneyFlow.transfer);
      expect(t.party, 'National Bank Bulk Payment');
    });

    test('airtime', () {
      final t = parse(
          'UK3EP0GZAT confirmed.You bought Ksh100.00 of airtime on 3/11/26 at 5:28 PM.New M-PESA balance is Ksh4,687.77. Transaction cost, Ksh0.00.')!;
      expect(t.kind, TxKind.airtime);
      expect(t.amount, 100);
      expect(t.flow, MoneyFlow.moneyOut);
    });

    test('withdraw drops the till number prefix', () {
      final t = parse(
          'UK3EP0HE1L Confirmed.on 3/11/26 at 7:04 PMWithdraw Ksh2,000.00 from 2832183 - BEGYNEL Fick Tech ShopMASENO New M-PESA balance is Ksh2,458.77. Transaction cost, Ksh29.00.')!;
      expect(t.kind, TxKind.withdraw);
      expect(t.amount, 2000);
      expect(t.fee, 29);
      expect(t.party, 'BEGYNEL Fick Tech ShopMASENO');
      expect(t.time, DateTime(2026, 11, 3, 19, 4));
    });

    test('cash deposit is money in', () {
      final t = parse(
          'UHREP44K3H Confirmed. On 27/8/26 at 8:17 AM Give Ksh700.00 cash to BEGYNEL Fick Tech ShopMASENO New M-PESA balance is Ksh729.60.')!;
      expect(t.kind, TxKind.deposit);
      expect(t.flow, MoneyFlow.moneyIn);
    });

    test('Etica and M-Shwari movements are transfers, not spending', () {
      final out = parse(
          'UJEEP9X3GB Confirmed. Ksh20,000.00 sent to ETICA CAPITAL LTD for account 222842F:11858965 on 14/10/26 at 4:37 PM New M-PESA balance is Ksh47,525.52. Transaction cost, Ksh62.00.')!;
      expect(out.flow, MoneyFlow.transfer);
      final shwari = parse(
          'UAJFQ492LT Confirmed.Ksh11.00 transferred from M-Shwari account on 19/1/26 at 5:29 PM. M-Shwari balance is Ksh0.96 .M-PESA balance is Ksh18.82 .Transaction cost Ksh.0.00')!;
      expect(shwari.kind, TxKind.shwari);
      expect(shwari.flow, MoneyFlow.transfer);
      expect(shwari.balance, 18.82);
    });

    test('reversals credit or debit by wording', () {
      final credit = parse(
          'UATEPHK58B confirmed. Reversal of transaction UATEP5583M has been successfully reversed  on 29/1/26  at 2:13 PM and Ksh250.00 is credited to your M-PESA account. New M-PESA account balance is Ksh2,288.00.')!;
      expect(credit.kind, TxKind.reversal);
      expect(credit.flow, MoneyFlow.moneyIn);
      final debit = parse(
          'UF4B6M6Q10  confirmed. Reversal of transaction UF4B66S0OW has been successfully reversed  on 4/6/26  at 7:28 PM and Ksh200.00 is debited from your M-PESA account. New M-PESA account balance is Ksh665.45.')!;
      expect(debit.flow, MoneyFlow.moneyOut);
    });

    test('Fuliza draw uses the SMS received time and carries fees', () {
      final t = parse(
          'TK7FQ9HE9Z Confirmed. Fuliza M-PESA amount is Ksh 30.00. Access Fee charged Ksh 0.30. Total Fuliza M-PESA outstanding amount is Ksh 412.27 due on 06/12/25. To check daily charges, Dial *334#OK Select Fuliza M-PESA to Query Charges.',
          received: DateTime(2025, 11, 14, 9, 30))!;
      expect(t.kind, TxKind.fulizaDraw);
      expect(t.flow, MoneyFlow.fuliza);
      expect(t.amount, 30);
      expect(t.accessFee, 0.30);
      expect(t.outstanding, 412.27);
      expect(t.time, DateTime(2025, 11, 14, 9, 30));
    });

    test('Fuliza repayment, full and partial', () {
      final full = parse(
          'UA5FQ2Y42P\n Confirmed. Ksh 501.70 from your M-PESA has been used to fully pay your outstanding Fuliza M-PESA. Available Fuliza M-PESA limit is Ksh 900.00. M-PESA balance is Ksh48,498.30.')!;
      expect(full.kind, TxKind.fulizaRepay);
      expect(full.amount, 501.70);
      expect(full.fullyRepaid, isTrue);
      expect(full.limit, 900);
      expect(full.balance, 48498.30);
      final part = parse(
          'UA5FQ2XP3Q\n Confirmed. Ksh 500.00 from your M-PESA has been used to partially pay your outstanding Fuliza M-PESA. Your available Fuliza M-PESA limit is Ksh 607.37. M-PESA balance is Ksh0.00.')!;
      expect(part.fullyRepaid, isFalse);
      expect(part.limit, 607.37);
    });

    test('non-transactions return null', () {
      for (final body in [
        'Failed, you have entered the wrong PIN. If forgotten please dial *334#',
        'Failed. Insufficient funds in your M-PESA account to pay Ksh90.00 to Lipa na KCB.Your M-PESA balance is Ksh72.66.',
        'You have cancelled the transaction of KSH10. Kindly note that if you cancel 5 times',
        'Confirmed. Your account balance was: M-PESA Account : Ksh1,906.42 Business Account : Ksh0.00 on 18/12/25 at 2:21 PM.',
        'Your M-PESA PIN is locked.',
      ]) {
        expect(parse(body), isNull, reason: body);
      }
    });
  });
}
