import 'package:flutter_test/flutter_test.dart';

import 'package:gopeed/shared/widgets/responsive_navigation_layout.dart';

/// Every character is 10 px, so widths are easy to reason about.
double _measure(String label) => label.length * 10.0;

const _failed = (label: '失敗', count: 0);
const _completed = (label: '完了', count: 0);
const _downloading = (label: 'ダウンロード中', count: 3);

void main() {
  test('the padding is narrowed before a zero count is dropped', () {
    // Labels only: 20 + 20 = 40; with a " 0" each: 80.
    final items = [_failed, _completed];
    final wide = planMobileTabs(items: items, maxWidth: 400, measureText: _measure);
    expect(wide.horizontalPadding, 16);
    expect(wide.showZeroCounts, isTrue);

    // With the counts the row needs 80 + 4 * padding: 144 at 16 px, 128 at
    // 12 px, so 136 only fits once the padding narrows and the counts stay.
    final narrow = planMobileTabs(items: items, maxWidth: 136, measureText: _measure);
    expect(narrow.horizontalPadding, 12);
    expect(narrow.showZeroCounts, isTrue);

    // At 96 the counts no longer fit even at 8 px (80 + 32 = 112); dropping
    // them needs 40 + 4 * padding, which first fits at 12 px (88).
    final narrower = planMobileTabs(items: items, maxWidth: 96, measureText: _measure);
    expect(narrower.horizontalPadding, 12);
    expect(narrower.showZeroCounts, isFalse);
  });

  test('a count, zero or not, stays while the row has room for it', () {
    final live = planMobileTabs(items: [_downloading], maxWidth: 200, measureText: _measure);
    expect(live.showZeroCounts, isTrue);
    expect(live.horizontalPadding, 16);
    final zero = planMobileTabs(items: [_failed], maxWidth: 200, measureText: _measure);
    expect(zero.showZeroCounts, isTrue);
  });

  test('a row that cannot fit at all falls back to the smallest padding', () {
    final plan = planMobileTabs(items: [_downloading], maxWidth: 40, measureText: _measure);
    expect(plan.horizontalPadding, 4);
    expect(plan.showZeroCounts, isFalse);
  });
}
