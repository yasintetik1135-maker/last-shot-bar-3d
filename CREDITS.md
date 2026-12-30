# 3D Assets & PBR Texture Credits

All 3D models and PBR texture sets under `assets/` are licensed under **CC0 1.0 Universal (Public Domain)**.

## 3D Models (`assets/models/`)

| File | Source | License | Triangles | Size (KB) | Notes |
| --- | --- | --- | ---: | ---: | --- |
| `assets/models/bar_table.glb` | [Poly Haven: round_wooden_table_01](https://polyhaven.com/a/round_wooden_table_01) | `CC0-1.0` | 8,640 | 511.6 |  |
| `assets/models/bar_stool.glb` | [Poly Haven: bar_chair_round_01](https://polyhaven.com/a/bar_chair_round_01) | `CC0-1.0` | 14,373 | 1127.7 | Backrest on +X; rotated -90° Y in scene |
| `assets/models/bottle_bordeaux.glb` | [Poly Haven: wine_bottles_01 (wine_bottles_01_bordeaux)](https://polyhaven.com/a/wine_bottles_01) | `CC0-1.0` | 6,520 | 283.3 | Extracted standalone bottle; opaque glossy PBR glass |
| `assets/models/bottle_burgundy.glb` | [Poly Haven: wine_bottles_01 (wine_bottles_01_burgundy)](https://polyhaven.com/a/wine_bottles_01) | `CC0-1.0` | 6,408 | 259.0 | Extracted standalone bottle; opaque glossy PBR glass |
| `assets/models/bottle_alsace.glb` | [Poly Haven: wine_bottles_01 (wine_bottles_01_alsace)](https://polyhaven.com/a/wine_bottles_01) | `CC0-1.0` | 7,720 | 293.1 | Extracted standalone bottle; opaque glossy PBR glass |
| `assets/models/pendant_lamp.glb` | [Poly Haven: hanging_industrial_lamp](https://polyhaven.com/a/hanging_industrial_lamp) | `CC0-1.0` | 9,530 | 511.7 | Top-anchored; glass shade converted to alpha blend |
| `assets/models/vintage_lighter.glb` | [Poly Haven: vintage_lighter](https://polyhaven.com/a/vintage_lighter) | `CC0-1.0` | 3,366 | 237.4 |  |
| `assets/models/cigarette_pack.glb` | [Poly Haven: cigarette_pack](https://polyhaven.com/a/cigarette_pack) | `CC0-1.0` | 11,956 | 391.7 |  |
| `assets/models/whiskey_glass.glb` | [Custom sculpted procedural glTF 2.0 (embedded Poly Haven CC0 PBR maps)](https://polyhaven.com/a/brown_leather) | `CC0-1.0` | 2,504 | 346.4 |  |
| `assets/models/ashtray_cigar.glb` | [Custom sculpted procedural glTF 2.0 (embedded Poly Haven CC0 PBR maps)](https://polyhaven.com/a/brown_leather) | `CC0-1.0` | 1,664 | 271.1 | Cigar ember tip at [-0.0019, 0.0212, -0.0503] |

## PBR Texture Sets (`assets/textures/`)

| Prefix | Source | License | Resolution | Total (KB) | Files |
| --- | --- | --- | --- | ---: | --- |
| `brick_wall` | [Poly Haven: brick_wall_001](https://polyhaven.com/a/brick_wall_001) | `CC0-1.0` | 1024x1024 | 576.9 | `brick_wall_diff.jpg`, `brick_wall_nor.jpg`, `brick_wall_rough.jpg` |
| `wood_panel` | [Poly Haven: plank_flooring_04](https://polyhaven.com/a/plank_flooring_04) | `CC0-1.0` | 1024x1024 | 319.0 | `wood_panel_diff.jpg`, `wood_panel_nor.jpg`, `wood_panel_rough.jpg` |
| `parquet_floor` | [Poly Haven: herringbone_parquet](https://polyhaven.com/a/herringbone_parquet) | `CC0-1.0` | 1024x1024 | 304.0 | `parquet_floor_diff.jpg`, `parquet_floor_nor.jpg`, `parquet_floor_rough.jpg` |
| `dark_wood` | [Poly Haven: dark_wood](https://polyhaven.com/a/dark_wood) | `CC0-1.0` | 1024x1024 | 344.9 | `dark_wood_diff.jpg`, `dark_wood_nor.jpg`, `dark_wood_rough.jpg` |
| `leather` | [Poly Haven: brown_leather](https://polyhaven.com/a/brown_leather) | `CC0-1.0` | 512x512 | 185.8 | `leather_diff.jpg`, `leather_nor.jpg`, `leather_rough.jpg` |
| `gunmetal` | [Poly Haven: metal_plate_02](https://polyhaven.com/a/metal_plate_02) | `CC0-1.0` | 512x512 | 120.9 | `gunmetal_diff.jpg`, `gunmetal_nor.jpg`, `gunmetal_rough.jpg` |
| `walnut` | [Poly Haven: dark_wood](https://polyhaven.com/a/dark_wood) | `CC0-1.0` | 512x512 | 79.0 | `walnut_diff.jpg`, `walnut_nor.jpg`, `walnut_rough.jpg` |

## Optimization Notes (Mobile 60 FPS)
- `KHR_materials_transmission` was stripped from glass bottles and pendant lamp dome to avoid extra Mobile Vulkan screen-copy passes.
- Textures are capped at 1024×1024 (hero table & room surfaces) and 512×512 (props, stools, revolver maps) with JPEG compression.
- Total `assets/` footprint: **6.02 MB**.
