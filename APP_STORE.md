# App Store listing copy

Verified against App Store Connect on 2026-12-28 (Asia/Taipei). This section records the live Traditional Chinese listing. See the [0.3.0 proposal](#next-release) below for unpublished drafts.

## App 資訊

### 名稱

條色盤

### 副標題

> 為你的載具挑選完美配色，或是貓貓

## iOS 0.2.0 已可發佈

Build: `6`

### 描述

> 填入載具號碼，讓條色盤從你的桌布中抓出主色並建立適合的條碼配色方案。儲存後，添加可選額外裝飾並把小工具加到主畫面，就能在需要刷載具時快速亮出條碼，又不破壞桌面的氛圍。

### 此版本的新增功能

> 新增全新貓貓裝飾選擇，讓人懷疑這個 App 一開始就選錯方向了。

### 關鍵字

`手機載具、發票載具、條碼、發票、電子發票、統一發票、載具、載具條碼、載具小工具、自製載具、ColorInvo、調色盤、條色盤、台灣`

### 支援 URL

https://colorinvo.hsichen.dev/support

### 行銷 URL

https://colorinvo.hsichen.dev/

### 版本

`0.2.0`

### 版權

© 2026 Hsi Chen

### Other live fields

- Primary and only store locale is `zh-Hant`. Primary category is Utilities, secondary is Lifestyle.
- Privacy policy is https://colorinvo.hsichen.dev/privacy. The marketing, support and privacy links all returned HTTP 200.
- Promotional text is empty. There are three iPhone 6.5-inch screenshots, no preview video, custom product pages or in-app events. TestFlight has no beta app description or build 16 testing notes.
- The current screenshots form a panorama. The first reads 「選擇額外裝飾」and mentions a cat while showing part of Paint. The second has no caption. The third reads 「提取桌布配色」and shows the other half of the cat. None shows a complete widget by itself.
- The archived 0.1.0 listing used the same keywords and URLs, with no release notes. The main change in 0.2.0 was the addition of decorations. Keep historical release notes as published.

## Next release

Version 0.3.0 is in Prepare for Submission with build 20 attached. The files below are the source for the localized descriptions and release notes.

### Traditional Chinese

**Name**　條色盤

**Subtitle**　電子發票載具小工具，從桌布取色

**Keywords**　`手機條碼,統一發票,雲端,主畫面,配色,貓咪,調色盤,台灣,ColorInvo,自訂,手機載具,發票載具,自製載具`

[Description](store/apple/zh-Hant.txt) · [What’s New](release/notes/zh-TW.txt)

### English (US)

**Name**　ColorInvo

**Subtitle**　Taiwan E-Invoice Widget

**Keywords**　`barcode,receipt,wallpaper,home screen,colors,personalize,cat,design,theme,customize`

[Description](store/apple/en-US.txt) · [What’s New](release/notes/en-US.txt)

**Links**　[Marketing](https://colorinvo.hsichen.dev/en/) · [Support](https://colorinvo.hsichen.dev/en/support/) · [Privacy](https://colorinvo.hsichen.dev/en/privacy/)

### Screenshot brief

Each frame should stand alone. Use actual app UI, a sample code and a real photograph. Keep the complete barcode visible.

1. **裝飾你的載具** Show the complete widget preview over the matching photograph. Lead with the result.
2. **一張桌布，三組配色。** Show the Wallpaper tab with the same photo and its three suggestions. The six curated palettes in Picks illustrate a different feature.
3. **同一組配色，換個樣式。** Show the style picker with the same colors across designs. Avoid promises about every checkout scanner.

### TestFlight build 16

**Beta description**　從桌布取色，自訂電子發票載具小工具的顏色和圖案。

**What to test**　請用測試條碼試試桌布取色、隱藏桌布、儲存與重新命名配色。修改後先不要套用，重新開啟 App，確認草稿還在、主畫面小工具維持原樣。接著點「套用」，確認小工具更新。回報問題時請遮住個人條碼。

### Search and measurement

[Apple’s search guidance](https://developer.apple.com/app-store/search/) identifies name, subtitle, keywords and primary category as relevance factors. Keep the short brand, put the category and distinguishing feature in the subtitle, use ASCII comma separators and avoid repeating the name. The existing field uses ideographic separators. Its actual tokenization is unknown. Treat keywords as hypotheses until there is traffic data. Promotional text is for visitors. [Apple’s product page guidance](https://developer.apple.com/app-store/product-page/) explains why the first screenshots matter.

Compare Taiwan App Store Search impressions, product page views and first-time downloads over matched 28-day periods before and after release. Record any changes in paid traffic or featuring. Test screenshot changes separately if traffic allows. On the web, compare Search Console clicks and impressions for branded queries and nonbranded terms such as 電子發票載具小工具 and 手機條碼. No search volume or ranking improvement is assumed.
