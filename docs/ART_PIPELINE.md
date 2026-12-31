# 《百鬼結界 TD》水墨美術資產替換管線（Art Pipeline）

本專案採用「**程式繪製水墨佔位 ＋ 資料驅動零程式碼替換**」管線，由 Autoload `ArtRegistry`（`res://scripts/core/art_registry.gd`）統一載入。
只要依照下列路徑與規格放入貼圖，遊戲就會自動啟用正式水墨美術，無需修改任何 GDScript。

---

## 1. 目錄與檔名規格

| 類型 | 放置路徑 | 建議尺寸 | 格式要求 |
| :--- | :--- | :--- | :--- |
| **場上式神／大妖怪棋子** | `res://assets/sprites/shikigami/<id>.png` | `128×128` px | PNG（透明背景，主體留 12% 邊距供品階光環包覆） |
| **圖鑑／資訊卡立繪** | `res://assets/portraits/<id>.png` | `256×256` px | PNG（透明背景，未提供時自動沿用場上棋子圖） |
| **穢鬼敵人精靈圖** | `res://assets/sprites/enemies/<enemy_id>.png` | `96×96` px | PNG（透明背景，Boss 建議使用濃墨外框強化存在感） |
| **宣紙底紋貼圖** | `res://assets/ui/washi_bg.png` | `512×512` px | PNG（已內建，無縫平鋪和紙紋理） |
| **主選單水墨卷軸背景** | `res://assets/ui/menu_bg.png` | `1280×720` px | PNG（已內建，遠山、翠竹與朱紅鳥居） |
| **9-Slice 墨筆邊框** | `res://assets/ui/panel_frame.png` | `256×256` px | PNG（已內建，四隅祥雲金紋，`texture_margin=32`） |
| **標題鳥居勾玉紋章** | `res://assets/ui/title_crest.png` | `256×256` px | PNG（已內建，圓相墨環與鳥居勾玉） |
| **全域繁中水墨／明體字型** | `res://assets/fonts/NotoSerifTC-Regular.ttf`（或 `sumi_font.ttf`） | — | TTF / OTF（自動掛載至 `SumiTheme`） |

---

## 2. 合法 ID 清單

### 基礎式神（6 種）
- `kitsune`（白狐）
- `yukionna`（雪女）
- `raiju`（雷獸）
- `karasu`（鴉天狗）
- `kodama`（木靈）
- `kappa`（河童）

### 大妖怪／神明（8 種）
- `kyubi`（九尾白狐）
- `daitengu`（大天狗）
- `nekomata`（雙尾貓又）
- `yuki_hime`（冰華姬）
- `raijin`（雷神）
- `kirin`（祥瑞麒麟）
- `ryujin`（水墨龍神）
- `amaterasu_avatar`（天照日輪）

### 敵人 ID（已全數內建 Q 版重水墨精靈圖）
- `ink_wisp`（墨影靈 — `96×96`）
- `paper_crane_spirit`（玄鶴飛靈／空軍 — `96×96`）
- `ink_boss`（墨雲大靈王 — `128×128`，所有 `ink_boss_*` 與無盡 Boss 自動對應）

---

## 3. 和紙水墨配色規範（Palette Tokens）

- **宣紙底色（Washi Paper）**：`#F6F0E4`
- **卷軸邊框（Washi Edge）**：`#E8DEC8`
- **濃墨主字（Sumi Ink）**：`#2B2621`
- **朱砂印記（Vermilion Seal）**：`#C43B2B`
- **泥金高光（Gold Leaf）**：`#C6932B`
- **靛青飛靈（Indigo Mist）**：`#2A547D`
- **神格紫墨（Divine Violet）**：`#5B3A8C`
