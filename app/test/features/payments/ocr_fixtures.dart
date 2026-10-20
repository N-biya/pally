import 'package:parchi/core/models/enums.dart';
import 'package:parchi/features/payments/domain/ocr/payment_ocr.dart';

/// Recorded ML Kit text from payment screenshots, anonymised: names,
/// numbers and IDs replaced, layout and wording kept (ARCH §7).
typedef OcrFixture = ({
  String name,
  String text,
  OcrProvider provider,
  int? amountPaisa,
  String? ref,

  /// Karachi local time as `YYYY-MM-DD HH:MM`.
  String? at,
  PaymentMethod? method,
});

const List<OcrFixture> ocrFixtures = [
  (
    name: 'jazzcash money sent',
    text: '''
JazzCash
Money Sent Successfully
Rs. 2,000.00
To
Ayesha K
0300 *** 4567
TID
51234567890
17 Oct 2026 04:12 PM
Fee Rs. 0.00''',
    provider: OcrProvider.jazzcash,
    amountPaisa: 200000,
    ref: '51234567890',
    at: '2026-10-17 16:12',
    method: PaymentMethod.jazzcash,
  ),
  (
    name: 'jazzcash with labels on one line',
    text: '''
JazzCash
Transaction Successful
Amount: Rs 3,450
Transaction ID: 61234567001
Date & Time: 18-Oct-2026 09:05 AM
Sent to: Sana R
Total Charges: Rs 0''',
    provider: OcrProvider.jazzcash,
    amountPaisa: 345000,
    ref: '61234567001',
    at: '2026-10-18 09:05',
    method: PaymentMethod.jazzcash,
  ),
  (
    name: 'jazzcash to bank, fee and balance present',
    text: '''
JazzCash
Funds Transferred
PKR 12,500.00
TID 70012345678
Fee PKR 25.00
Available Balance PKR 48,210.55
20/10/2026 21:40''',
    provider: OcrProvider.jazzcash,
    amountPaisa: 1250000,
    ref: '70012345678',
    at: '2026-10-20 21:40',
    method: PaymentMethod.jazzcash,
  ),
  (
    name: 'easypaisa sent',
    text: '''
easypaisa
Transaction Successful
Rs 1,800
Sent to Mobile Account
Hina S.
Trx ID: 31234567890
Oct 19, 2026 at 11:22 AM''',
    provider: OcrProvider.easypaisa,
    amountPaisa: 180000,
    ref: '31234567890',
    at: '2026-10-19 11:22',
    method: PaymentMethod.easypaisa,
  ),
  (
    name: 'easypaisa receipt with amount label on its own line',
    text: '''
easypaisa
Payment Receipt
Amount
2,250.00
Transaction ID
32345678901
Date
21 Oct 2026
Time
07:15 PM''',
    provider: OcrProvider.easypaisa,
    amountPaisa: 225000,
    ref: '32345678901',
    at: '2026-10-21 12:00',
    method: PaymentMethod.easypaisa,
  ),
  (
    name: 'easypaisa raast',
    text: '''
easypaisa
Raast Payment Successful
Rs. 5,000.00
To Meezan Bank
Raast ID 03XX1234567
Transaction ID: 33456789012
2026-10-22 13:47:09''',
    provider: OcrProvider.easypaisa,
    amountPaisa: 500000,
    ref: '33456789012',
    at: '2026-10-22 13:47',
    method: PaymentMethod.easypaisa,
  ),
  (
    name: 'bank ibft',
    text: '''
Funds Transfer
IBFT
Transfer Successful
Amount PKR 7,500.00
From Account ****1234
To HBL ****9876
Reference No. FT26294ABCD12
Date 21/10/2026 10:02 AM''',
    provider: OcrProvider.bank,
    amountPaisa: 750000,
    ref: 'FT26294ABCD12',
    at: '2026-10-21 10:02',
    method: PaymentMethod.bankTransfer,
  ),
  (
    name: 'bank raast with RRN and STAN',
    text: '''
RAAST
Payment Sent
PKR 3,000
To: Zara B
IBAN PK** **** **** 4421
RRN: 629412345678
STAN 123456
19 October 2026 18:30''',
    provider: OcrProvider.bank,
    amountPaisa: 300000,
    ref: '629412345678',
    at: '2026-10-19 18:30',
    method: PaymentMethod.bankTransfer,
  ),
  (
    name: 'bank app transaction details',
    text: '''
Transaction Details
Transaction Successful
Transferred Amount
Rs. 15,000.00
Transaction Reference
TRX9876543210
Transaction Date
2026-10-18 08:15
Charges Rs. 0.00
Bank Alfalah''',
    provider: OcrProvider.bank,
    amountPaisa: 1500000,
    ref: 'TRX9876543210',
    at: '2026-10-18 08:15',
    method: PaymentMethod.bankTransfer,
  ),
  (
    name: 'bank with amount after the number',
    text: '''
Meezan Bank
Fund Transfer Receipt
4,200.00 PKR
Ref # MZ20261020456
20-10-2026 05:55 PM
Thank you for banking with us''',
    provider: OcrProvider.bank,
    amountPaisa: 420000,
    ref: 'MZ20261020456',
    at: '2026-10-20 17:55',
    method: PaymentMethod.bankTransfer,
  ),
  (
    name: 'generic wallet, labels present',
    text: '''
SadaPay
Payment sent
Rs 950
to Maham
Transaction ID 9A8B7C6D5E4F
17/10/2026 12:01''',
    provider: OcrProvider.generic,
    amountPaisa: 95000,
    ref: '9A8B7C6D5E4F',
    at: '2026-10-17 12:01',
    method: null,
  ),
  (
    name: 'generic, largest amount wins',
    text: '''
NayaPay
Rs 50 cashback earned
You paid Rs 1,200
Ref: NP12345678
Oct 20, 2026''',
    provider: OcrProvider.generic,
    amountPaisa: 120000,
    ref: 'NP12345678',
    at: '2026-10-20 12:00',
    method: null,
  ),
  (
    name: 'jazzcash with OCR noise and decimals',
    text: '''
JazzCash
Money Sent
Rs.1,234.50
TID:  81234567012
22 Oct 2026, 3:07 pm
Share''',
    provider: OcrProvider.jazzcash,
    amountPaisa: 123450,
    ref: '81234567012',
    at: '2026-10-22 15:07',
    method: PaymentMethod.jazzcash,
  ),
  (
    name: 'easypaisa bill style, no time',
    text: '''
Easypaisa
Payment Successful
Total Amount Rs. 600
Transaction ID 34567890123
23-Oct-2026''',
    provider: OcrProvider.easypaisa,
    amountPaisa: 60000,
    ref: '34567890123',
    at: '2026-10-23 12:00',
    method: PaymentMethod.easypaisa,
  ),
  (
    name: 'midnight jazzcash',
    text: '''
JazzCash
Rs. 999
TID 71234567890
24 Oct 2026 12:05 AM''',
    provider: OcrProvider.jazzcash,
    amountPaisa: 99900,
    ref: '71234567890',
    at: '2026-10-24 00:05',
    method: PaymentMethod.jazzcash,
  ),
  (
    name: 'not a receipt',
    text: '''
Chocolate cake menu
2 pound
Order now''',
    provider: OcrProvider.generic,
    amountPaisa: null,
    ref: null,
    at: null,
    method: null,
  ),
  (
    name: 'bank, IDs without digits are ignored',
    text: '''
UBL Digital
Transfer
Amount Rs 2,000
Reference: Successful
RRN 612398765432
25/10/2026''',
    provider: OcrProvider.bank,
    amountPaisa: 200000,
    ref: '612398765432',
    at: '2026-10-25 12:00',
    method: PaymentMethod.bankTransfer,
  ),
  (
    name: 'jazzcash, balance larger than amount',
    text: '''
JazzCash
Money Sent Successfully
Rs. 500
Balance Rs. 25,000
TID 52345678901
26 Oct 2026 10:00 AM''',
    provider: OcrProvider.jazzcash,
    amountPaisa: 50000,
    ref: '52345678901',
    at: '2026-10-26 10:00',
    method: PaymentMethod.jazzcash,
  ),
];
