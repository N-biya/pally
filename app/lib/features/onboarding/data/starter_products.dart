import 'package:parchi/core/models/enums.dart';

/// A suggested first product (PRD ACC-4). Prices are typical starting
/// points in paisa; the seller edits them before adding.
typedef StarterProduct = ({
  String en,
  String ur,
  ProductUnit unit,
  String? unitLabel,
  int pricePaisa,
});

StarterProduct _p(
  String en,
  String ur,
  int rupees, {
  ProductUnit unit = ProductUnit.piece,
  String? label,
}) => (en: en, ur: ur, unit: unit, unitLabel: label, pricePaisa: rupees * 100);

/// Type-specific suggestion chips for onboarding step 2 (ONB-02).
const _deg = 'deg';

final Map<BusinessType, List<StarterProduct>> starterProducts = {
  BusinessType.bakery: [
    _p('Chocolate cake (1 lb)', 'چاکلیٹ کیک (1 پاؤنڈ)', 1800),
    _p('Chocolate cake (2 lb)', 'چاکلیٹ کیک (2 پاؤنڈ)', 3200),
    _p('Red velvet cake (2 lb)', 'ریڈ ویلویٹ کیک (2 پاؤنڈ)', 3800),
    _p('Cupcakes', 'کپ کیک', 1800, unit: ProductUnit.dozen),
    _p('Brownies', 'براؤنیز', 1500, unit: ProductUnit.box),
    _p('Cookies', 'کوکیز', 900, unit: ProductUnit.box),
    _p('Cheesecake', 'چیز کیک', 3500),
    _p('Banana bread', 'بنانا بریڈ', 1200),
    _p('Birthday cake (custom)', 'سالگرہ کا کیک', 4500),
    _p('Tea cake', 'ٹی کیک', 800),
  ],
  BusinessType.food: [
    _p(
      'Chicken biryani',
      'چکن بریانی',
      18000,
      unit: ProductUnit.custom,
      label: _deg,
    ),
    _p(
      'Beef biryani',
      'بیف بریانی',
      22000,
      unit: ProductUnit.custom,
      label: _deg,
    ),
    _p('Chicken karahi', 'چکن کڑاہی', 2200, unit: ProductUnit.kg),
    _p('Mutton karahi', 'مٹن کڑاہی', 4200, unit: ProductUnit.kg),
    _p('Haleem', 'حلیم', 1600, unit: ProductUnit.kg),
    _p('Nihari', 'نہاری', 2000, unit: ProductUnit.kg),
    _p('Daal chawal', 'دال چاول', 450),
    _p('Kheer', 'کھیر', 1200, unit: ProductUnit.kg),
    _p('Shami kabab', 'شامی کباب', 1500, unit: ProductUnit.dozen),
    _p('Lunch box', 'لنچ باکس', 550, unit: ProductUnit.box),
  ],
  BusinessType.clothing: [
    _p('Lawn suit 3-pc', 'لان سوٹ 3 پیس', 4500, unit: ProductUnit.suit),
    _p('Lawn suit 2-pc', 'لان سوٹ 2 پیس', 3200, unit: ProductUnit.suit),
    _p('Embroidered kurta', 'کڑھائی والا کرتا', 2800),
    _p(
      'Shalwar kameez (stitched)',
      'شلوار قمیض (سلا ہوا)',
      3500,
      unit: ProductUnit.suit,
    ),
    _p('Dupatta', 'دوپٹہ', 1200),
    _p('Kids frock', 'بچوں کی فراک', 1800),
    _p('Stitching only', 'صرف سلائی', 1500, unit: ProductUnit.suit),
    _p('Formal dress', 'فارمل ڈریس', 9500, unit: ProductUnit.suit),
    _p('Abaya', 'عبایا', 4000),
  ],
  BusinessType.crafts: [
    _p('Gift hamper', 'گفٹ ہیمپر', 3500, unit: ProductUnit.box),
    _p('Bridal mehndi tray', 'مہندی کی تھال', 4500),
    _p(
      'Handmade candles',
      'ہاتھ سے بنی موم بتیاں',
      1200,
      unit: ProductUnit.set,
    ),
    _p('Resin keychain', 'ریزن کی چین', 400),
    _p('Customized mug', 'کسٹم مگ', 1100),
    _p('Bangles set', 'چوڑیوں کا سیٹ', 900, unit: ProductUnit.set),
    _p('Jewellery set', 'جیولری سیٹ', 2500, unit: ProductUnit.set),
    _p('Eid gift box', 'عید گفٹ باکس', 2800, unit: ProductUnit.box),
    _p('Wall hanging', 'وال ہینگنگ', 1800),
  ],
  BusinessType.other: [
    _p('Standard item', 'عام آئٹم', 1000),
    _p('Large item', 'بڑا آئٹم', 2000),
    _p('Small item', 'چھوٹا آئٹم', 500),
    _p('Box', 'ڈبہ', 1500, unit: ProductUnit.box),
    _p('Set', 'سیٹ', 2500, unit: ProductUnit.set),
    _p('Per kg', 'فی کلو', 1200, unit: ProductUnit.kg),
    _p('Per dozen', 'فی درجن', 1200, unit: ProductUnit.dozen),
    _p('Custom order', 'کسٹم آرڈر', 3000),
  ],
};
