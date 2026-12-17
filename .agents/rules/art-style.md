---
trigger: always_on
description: Permanent art direction and mandatory image-generation style bible for HarborStory2D_Godot ("巨兽鱼骨港 / Giant Deep-Sea Fish Skeleton Fishing Outpost").
---

# HarborStory2D_Godot — 永久统一美术风格规范（Art Style Bible）

> **强制规则**：在本项目内生成**任何**图片素材（场景、建筑、人物、NPC、渔船、鱼类、道具、UI 图标、宣传图）时，**必须**严格遵守本规范，并**必须**把下方金标准参考图路径传给 `image-generator` 作为视觉风格锚点，确保全项目画风 100% 统一。

---

## 1. 金标准参考图（Golden Anchors — 生图必传）

- **主风格参考图（默认首选，巨型灯笼鱼骨架）**：
  `/Users/yuchen/Desktop/HarborStory2D_Godot/assets/art_direction/golden_scene_anglerfish.jpg`
- **备选风格参考图（经典巨型深海硬骨鱼骨架）**：
  `/Users/yuchen/Desktop/HarborStory2D_Godot/assets/art_direction/golden_scene_classic_fish.jpg`

每次调用 `image-generator` 生成或编辑本项目美术素材时，必须在 Prompt 中显式引用主风格参考图（如需要骨架细节可同时引用备选参考图），并要求严格匹配其笔触、线条粗细、颗粒质感与色板。

---

## 2. 世界观与题材锚点（World Hook）

- **主题**：**巨兽鱼骨港（Giant Deep-Sea Fish Skeleton Fishing Outpost）**——100% 以捕鱼、渔船、鱼市、深海渔获为核心的怪诞治愈系渔港。
- **骨架解剖铁律（严禁画成恐龙）**：
  - 凡涉及巨兽骨架，**必须是真·深海硬骨鱼/灯笼鱼骨架**：钝圆鱼头、大圆眼眶窗、层叠**鳃盖骨（operculum）**、细长弯曲鱼肋骨、扇形**背鳍棘与胸鳍骨**、左端明显的**扇形/叉形鱼尾骨**（灯笼鱼版额头带弯曲钓竿骨与悬挂大灯笼）。
  - **严禁**出现霸王龙/爬行动物长吻、陆生恐龙粗脊柱或哺乳动物头骨特征。

---

## 3. 画风铁律（Style Pillars）

### 3.1 媒介与渲染（Medium & Rendering）
- **风格定位**：手绘木刻墨线 × 哑光水粉（Stylized quirky woodcut-ink & matte-gouache 2D indie game art）。
- **气质**：酷萌、怪诞、温暖、有烟火气（类似《饥荒》的独特手绘个性 ＋ 治愈系渔港经营的暖灯氛围；**不阴森、不恐怖、不廉价甜腻**）。
- **材质**：轻微纸面/版画颗粒感（subtle print grain），哑光厚涂上色，禁止油腻高光或 3D 塑料反光。

### 3.2 线条统一（Linework）
- 人物、建筑、渔船、鱼类、地形、道具**全部使用完全一致的手绘深炭棕墨线**（`#231F1D`–`#2B2623`），在暗部可带少量克制的木刻排线（woodcut hatching）。
- **严禁**人物走细线日系 Q 版而建筑走写实厚涂的画风割裂。

### 3.3 限定色板（Strict Color Palette）
全游戏严格收敛在以下色域内，禁止引入高饱和霓虹色或突兀全色相：

| 角色 | 颜色名称 | 参考色值 | 用途 |
|---|---|---|---|
| 主视觉锚点 | 做旧鱼骨象牙白 | `#E5DAC3` / `#C8B99B` | 巨型鱼骨、船帆、高亮石块 |
| 环境底色 | 深海藻青绿 | `#2E5D63` / `#1D3E45` / `#4A8085` | 海水、阴暗礁石、深海阴影 |
| 结构主色 | 做旧船木棕 | `#7A5638` / `#523925` | 木栈道、渔屋木板、渔船、木箱 |
| 建筑点缀 | 珊瑚砖红 / 铁锈红 | `#B84A39` / `#8C3427` | 鱼屋瓦顶、补丁铁皮、船身条纹 |
| 唯一暖光源 | 鱼油琥珀暖黄 | `#F4B844` / `#FFE184` | 窗光、鱼灯笼、灯塔光源、焦点高亮 |
| 角色识别色 | 防风油布黄 | `#E2AE3B` | 主角雨衣等极少数高识别点缀 |

### 3.4 视角与光影（Camera & Lighting）
- **游戏内素材视角**：等轴测 / 约 3/4 俯视（isometric ~3/4 top-down），与金标准参考图透视一致。
- **光影逻辑**：柔和阴天/暮色海湾冷环境光（海藻青），配局部高对比**温暖琥珀色灯火与窗光**，形成强视觉焦点。

### 3.5 人物设计规范（Character Rules）
- **比例**：约 **2.5–3 头身**的接地气怪萌比例（**不是**大眼日系二次元 Q 版）。
- **剪影测试**：每个角色必须有涂黑也能认出的夸张轮廓特征（如大号防风黄雨衣兜帽、鱼头帽、细长鱼叉匠身材、厚重胶鞋、背大鱼篓等）。
- **画法统一**：必须与建筑保持完全相同的粗墨线、哑光水粉和低饱和做旧色板。

### 3.6 建筑与道具规范（Architecture & Prop Rules）
- 歪斜、拼接感强的实用渔港手工建筑：做旧雪松木板、珊瑚红瓦与生锈铁皮补丁屋顶、粗麻绳捆扎、晾鱼架、渔网、黄铜鱼秤、木鱼箱、吊灯。
- 所有独立素材图（角色、建筑、船、道具）默认输出在**纯色简洁底**上，便于切图与 Godot 导入，不带文字、水印或 UI。

---

## 4. 禁止清单（Anti-Style）

- ❌ 恐龙/爬行动物头骨或非鱼类骨架
- ❌ 日系大眼二次元 Q 版或水彩萌系画风
- ❌ 常规欧式童话半木结构小屋、红白条纹标准灯塔
- ❌ 赛博荧光霓虹、高饱和塑料 3D 渲染、油腻光滑渐变
- ❌ 未经要求添加文字、数字、水印或游戏 UI

---

## 5. `image-generator` 强制风格提示词模板

每次调用 `image-generator` 生成本项目素材时，必须附上参考图路径并包含以下英文风格锁定段：

```text
Style reference (MUST strictly match its linework, palette, matte gouache texture, and proportions):
/Users/yuchen/Desktop/HarborStory2D_Godot/assets/art_direction/golden_scene_anglerfish.jpg

Mandatory Art Style Rules:
- Stylized quirky woodcut-ink and matte-gouache 2D indie game art (cool-cute eccentric fishing-harbor vibe, warm and cozy, NOT scary, NOT anime/chibi, NOT glossy 3D).
- Consistent hand-inked dark charcoal-brown outlines (#231F1D) with subtle woodcut hatching and gentle print grain; characters, buildings, boats, and props MUST share the exact same line weight and gouache shading.
- Strictly limited palette: aged fishbone ivory (#E5DAC3), deep seaweed-teal (#2E5D63 / #1D3E45), weathered cedar wood (#7A5638), muted coral-red/rust (#B84A39), glowing fish-oil amber lantern light (#F4B844), and oilskin yellow (#E2AE3B) sparingly.
- If depicting the giant skeleton, it MUST be a true deep-sea bony fish / anglerfish skeleton (blunt fish head, round eye socket, bony operculum gill plates, fin rays, fan/forked fish tail) — NEVER a dinosaur or reptile.
- Isometric ~3/4 top-down game view (for world assets/buildings/props/scenes). No text, no watermarks, no UI.
```
