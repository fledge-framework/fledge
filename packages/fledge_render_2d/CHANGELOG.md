## 0.9.0

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): make GlobalTransform2D.inverse return the inverse. ([61a4e8a4](https://github.com/fledge-framework/fledge/commit/61a4e8a4cd348c3f371d1fffbc4a4a019f17fbf0))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(fledge_render_2d): skip extraction while nothing views the render world. ([506ae4d0](https://github.com/fledge-framework/fledge/commit/506ae4d00ce8c0d95d81751aafbda4c82a17ebf6))
 - **FEAT**(fledge_yarn): add support for confirmation boxes. ([6e610e79](https://github.com/fledge-framework/fledge/commit/6e610e79a7eec6cfa406a97859110f63fd667362))
 - **FEAT**(*): corrections for retina displays. ([969c8b04](https://github.com/fledge-framework/fledge/commit/969c8b0412126a9693d7418bdceaa4d36e25aee7))
 - **FEAT**(fledge_render_2d): cull atlas sprites like plain sprites. ([2b1bb4df](https://github.com/fledge-framework/fledge/commit/2b1bb4dfd8a1e691424fd1ded780953485f9551a))
 - **FEAT**(fledge_render_2d): improve culling. ([966e8657](https://github.com/fledge-framework/fledge/commit/966e86576f4f886ad4afcd24958e607188e222f6))
 - **FEAT**(fledge_core): performance enhancements. ([839f52da](https://github.com/fledge-framework/fledge/commit/839f52dacb8eab4c1c69d7610cafb52b3af7601f))
 - **FEAT**(fledge_physics): prevent clipping during pathfinding. ([dac8ffaf](https://github.com/fledge-framework/fledge/commit/dac8ffaf3c8dd2815a626ae80694561823530a08))
 - **FEAT**: make vsync checks asyncronous to prevent frame skips. ([a1f5cc97](https://github.com/fledge-framework/fledge/commit/a1f5cc97cca011e8f9be638bc4473eeb97858718))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))
 - **DOCS**(*): correct README quick starts and point links at the new docs. ([50d6e5da](https://github.com/fledge-framework/fledge/commit/50d6e5da2e8bf3eb220be3782b66e0b74438fd06))

## 0.8.2

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): make GlobalTransform2D.inverse return the inverse. ([61a4e8a4](https://github.com/fledge-framework/fledge/commit/61a4e8a4cd348c3f371d1fffbc4a4a019f17fbf0))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(fledge_render_2d): skip extraction while nothing views the render world. ([506ae4d0](https://github.com/fledge-framework/fledge/commit/506ae4d00ce8c0d95d81751aafbda4c82a17ebf6))
 - **FEAT**(fledge_yarn): add support for confirmation boxes. ([6e610e79](https://github.com/fledge-framework/fledge/commit/6e610e79a7eec6cfa406a97859110f63fd667362))
 - **FEAT**(*): corrections for retina displays. ([969c8b04](https://github.com/fledge-framework/fledge/commit/969c8b0412126a9693d7418bdceaa4d36e25aee7))
 - **FEAT**(fledge_render_2d): cull atlas sprites like plain sprites. ([2b1bb4df](https://github.com/fledge-framework/fledge/commit/2b1bb4dfd8a1e691424fd1ded780953485f9551a))
 - **FEAT**(fledge_render_2d): improve culling. ([966e8657](https://github.com/fledge-framework/fledge/commit/966e86576f4f886ad4afcd24958e607188e222f6))
 - **FEAT**(fledge_core): performance enhancements. ([839f52da](https://github.com/fledge-framework/fledge/commit/839f52dacb8eab4c1c69d7610cafb52b3af7601f))
 - **FEAT**(fledge_physics): prevent clipping during pathfinding. ([dac8ffaf](https://github.com/fledge-framework/fledge/commit/dac8ffaf3c8dd2815a626ae80694561823530a08))
 - **FEAT**: make vsync checks asyncronous to prevent frame skips. ([a1f5cc97](https://github.com/fledge-framework/fledge/commit/a1f5cc97cca011e8f9be638bc4473eeb97858718))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))
 - **DOCS**(*): correct README quick starts and point links at the new docs. ([50d6e5da](https://github.com/fledge-framework/fledge/commit/50d6e5da2e8bf3eb220be3782b66e0b74438fd06))

## 0.8.1

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): make GlobalTransform2D.inverse return the inverse. ([61a4e8a4](https://github.com/fledge-framework/fledge/commit/61a4e8a4cd348c3f371d1fffbc4a4a019f17fbf0))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(fledge_render_2d): skip extraction while nothing views the render world. ([506ae4d0](https://github.com/fledge-framework/fledge/commit/506ae4d00ce8c0d95d81751aafbda4c82a17ebf6))
 - **FEAT**(fledge_yarn): add support for confirmation boxes. ([6e610e79](https://github.com/fledge-framework/fledge/commit/6e610e79a7eec6cfa406a97859110f63fd667362))
 - **FEAT**(*): corrections for retina displays. ([969c8b04](https://github.com/fledge-framework/fledge/commit/969c8b0412126a9693d7418bdceaa4d36e25aee7))
 - **FEAT**(fledge_render_2d): cull atlas sprites like plain sprites. ([2b1bb4df](https://github.com/fledge-framework/fledge/commit/2b1bb4dfd8a1e691424fd1ded780953485f9551a))
 - **FEAT**(fledge_render_2d): improve culling. ([966e8657](https://github.com/fledge-framework/fledge/commit/966e86576f4f886ad4afcd24958e607188e222f6))
 - **FEAT**(fledge_core): performance enhancements. ([839f52da](https://github.com/fledge-framework/fledge/commit/839f52dacb8eab4c1c69d7610cafb52b3af7601f))
 - **FEAT**(fledge_physics): prevent clipping during pathfinding. ([dac8ffaf](https://github.com/fledge-framework/fledge/commit/dac8ffaf3c8dd2815a626ae80694561823530a08))
 - **FEAT**: make vsync checks asyncronous to prevent frame skips. ([a1f5cc97](https://github.com/fledge-framework/fledge/commit/a1f5cc97cca011e8f9be638bc4473eeb97858718))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))
 - **DOCS**(*): correct README quick starts and point links at the new docs. ([50d6e5da](https://github.com/fledge-framework/fledge/commit/50d6e5da2e8bf3eb220be3782b66e0b74438fd06))

## 0.8.0

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): make GlobalTransform2D.inverse return the inverse. ([61a4e8a4](https://github.com/fledge-framework/fledge/commit/61a4e8a4cd348c3f371d1fffbc4a4a019f17fbf0))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(fledge_yarn): add support for confirmation boxes. ([6e610e79](https://github.com/fledge-framework/fledge/commit/6e610e79a7eec6cfa406a97859110f63fd667362))
 - **FEAT**(*): corrections for retina displays. ([969c8b04](https://github.com/fledge-framework/fledge/commit/969c8b0412126a9693d7418bdceaa4d36e25aee7))
 - **FEAT**(fledge_render_2d): cull atlas sprites like plain sprites. ([2b1bb4df](https://github.com/fledge-framework/fledge/commit/2b1bb4dfd8a1e691424fd1ded780953485f9551a))
 - **FEAT**(fledge_render_2d): improve culling. ([966e8657](https://github.com/fledge-framework/fledge/commit/966e86576f4f886ad4afcd24958e607188e222f6))
 - **FEAT**(fledge_core): performance enhancements. ([839f52da](https://github.com/fledge-framework/fledge/commit/839f52dacb8eab4c1c69d7610cafb52b3af7601f))
 - **FEAT**(fledge_physics): prevent clipping during pathfinding. ([dac8ffaf](https://github.com/fledge-framework/fledge/commit/dac8ffaf3c8dd2815a626ae80694561823530a08))
 - **FEAT**: make vsync checks asyncronous to prevent frame skips. ([a1f5cc97](https://github.com/fledge-framework/fledge/commit/a1f5cc97cca011e8f9be638bc4473eeb97858718))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))
 - **DOCS**(*): correct README quick starts and point links at the new docs. ([50d6e5da](https://github.com/fledge-framework/fledge/commit/50d6e5da2e8bf3eb220be3782b66e0b74438fd06))

## 0.7.2

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): make GlobalTransform2D.inverse return the inverse. ([61a4e8a4](https://github.com/fledge-framework/fledge/commit/61a4e8a4cd348c3f371d1fffbc4a4a019f17fbf0))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(*): corrections for retina displays. ([969c8b04](https://github.com/fledge-framework/fledge/commit/969c8b0412126a9693d7418bdceaa4d36e25aee7))
 - **FEAT**(fledge_render_2d): cull atlas sprites like plain sprites. ([2b1bb4df](https://github.com/fledge-framework/fledge/commit/2b1bb4dfd8a1e691424fd1ded780953485f9551a))
 - **FEAT**(fledge_render_2d): improve culling. ([966e8657](https://github.com/fledge-framework/fledge/commit/966e86576f4f886ad4afcd24958e607188e222f6))
 - **FEAT**(fledge_core): performance enhancements. ([839f52da](https://github.com/fledge-framework/fledge/commit/839f52dacb8eab4c1c69d7610cafb52b3af7601f))
 - **FEAT**(fledge_physics): prevent clipping during pathfinding. ([dac8ffaf](https://github.com/fledge-framework/fledge/commit/dac8ffaf3c8dd2815a626ae80694561823530a08))
 - **FEAT**: make vsync checks asyncronous to prevent frame skips. ([a1f5cc97](https://github.com/fledge-framework/fledge/commit/a1f5cc97cca011e8f9be638bc4473eeb97858718))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))
 - **DOCS**(*): correct README quick starts and point links at the new docs. ([50d6e5da](https://github.com/fledge-framework/fledge/commit/50d6e5da2e8bf3eb220be3782b66e0b74438fd06))

## 0.7.1

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): make GlobalTransform2D.inverse return the inverse. ([61a4e8a4](https://github.com/fledge-framework/fledge/commit/61a4e8a4cd348c3f371d1fffbc4a4a019f17fbf0))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(*): corrections for retina displays. ([969c8b04](https://github.com/fledge-framework/fledge/commit/969c8b0412126a9693d7418bdceaa4d36e25aee7))
 - **FEAT**(fledge_render_2d): cull atlas sprites like plain sprites. ([2b1bb4df](https://github.com/fledge-framework/fledge/commit/2b1bb4dfd8a1e691424fd1ded780953485f9551a))
 - **FEAT**(fledge_render_2d): improve culling. ([966e8657](https://github.com/fledge-framework/fledge/commit/966e86576f4f886ad4afcd24958e607188e222f6))
 - **FEAT**(fledge_core): performance enhancements. ([839f52da](https://github.com/fledge-framework/fledge/commit/839f52dacb8eab4c1c69d7610cafb52b3af7601f))
 - **FEAT**(fledge_physics): prevent clipping during pathfinding. ([dac8ffaf](https://github.com/fledge-framework/fledge/commit/dac8ffaf3c8dd2815a626ae80694561823530a08))
 - **FEAT**: make vsync checks asyncronous to prevent frame skips. ([a1f5cc97](https://github.com/fledge-framework/fledge/commit/a1f5cc97cca011e8f9be638bc4473eeb97858718))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))
 - **DOCS**(*): correct README quick starts and point links at the new docs. ([50d6e5da](https://github.com/fledge-framework/fledge/commit/50d6e5da2e8bf3eb220be3782b66e0b74438fd06))

## 0.7.0

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): make GlobalTransform2D.inverse return the inverse. ([61a4e8a4](https://github.com/fledge-framework/fledge/commit/61a4e8a4cd348c3f371d1fffbc4a4a019f17fbf0))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(fledge_render_2d): cull atlas sprites like plain sprites. ([2b1bb4df](https://github.com/fledge-framework/fledge/commit/2b1bb4dfd8a1e691424fd1ded780953485f9551a))
 - **FEAT**(fledge_render_2d): improve culling. ([966e8657](https://github.com/fledge-framework/fledge/commit/966e86576f4f886ad4afcd24958e607188e222f6))
 - **FEAT**(fledge_core): performance enhancements. ([839f52da](https://github.com/fledge-framework/fledge/commit/839f52dacb8eab4c1c69d7610cafb52b3af7601f))
 - **FEAT**(fledge_physics): prevent clipping during pathfinding. ([dac8ffaf](https://github.com/fledge-framework/fledge/commit/dac8ffaf3c8dd2815a626ae80694561823530a08))
 - **FEAT**: make vsync checks asyncronous to prevent frame skips. ([a1f5cc97](https://github.com/fledge-framework/fledge/commit/a1f5cc97cca011e8f9be638bc4473eeb97858718))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))
 - **DOCS**(*): correct README quick starts and point links at the new docs. ([50d6e5da](https://github.com/fledge-framework/fledge/commit/50d6e5da2e8bf3eb220be3782b66e0b74438fd06))

## 0.6.0

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(fledge_render_2d): improve culling. ([966e8657](https://github.com/fledge-framework/fledge/commit/966e86576f4f886ad4afcd24958e607188e222f6))
 - **FEAT**(fledge_core): performance enhancements. ([839f52da](https://github.com/fledge-framework/fledge/commit/839f52dacb8eab4c1c69d7610cafb52b3af7601f))
 - **FEAT**(fledge_physics): prevent clipping during pathfinding. ([dac8ffaf](https://github.com/fledge-framework/fledge/commit/dac8ffaf3c8dd2815a626ae80694561823530a08))
 - **FEAT**: make vsync checks asyncronous to prevent frame skips. ([a1f5cc97](https://github.com/fledge-framework/fledge/commit/a1f5cc97cca011e8f9be638bc4473eeb97858718))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))

## 0.5.0

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))

## 0.4.0

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**: update render graph. ([1a2aa4f7](https://github.com/fledge-framework/fledge/commit/1a2aa4f762ac933ac1aa9d8ebce431e8016908a8))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))

## 0.3.1

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(fledge_render_2d): expose systemName on transform / animation / transition systems. ([5813ff7a](https://github.com/fledge-framework/fledge/commit/5813ff7a34bba1623b5abdec394d8bcfa304e6d6))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))

## 0.3.0

 - **REFACTOR**(fledge_render): combine core systems from fledge_render_flutter. ([4126c272](https://github.com/fledge-framework/fledge/commit/4126c272f2ddd3a198a285c5a80afdbea79aa126))
 - **FIX**(fledge_render_2d): canvas drawer supports mirrored sprites. ([fc2b3440](https://github.com/fledge-framework/fledge/commit/fc2b34408cf39ea7ff0420a6b7100ff9ba41cad0))
 - **FIX**(fledge_render_2d): Y-sort keeps working past y = 100 px. ([faa9fd04](https://github.com/fledge-framework/fledge/commit/faa9fd04fab36f3a2b61b74155d9223eaba802ce))
 - **FIX**(fledge_render_2d): sprite anchor formula no longer mirrored. ([dcd70d65](https://github.com/fledge-framework/fledge/commit/dcd70d65a88a2cc51aaf9a4b95e0fecfb15ff91f))
 - **FIX**(fledge_render_2d): atlas/tile frames no longer draw offset by source position. ([c786f3b2](https://github.com/fledge-framework/fledge/commit/c786f3b28483f558c18078eb4417eff40a00850e))
 - **FIX**: bump versions to stable. ([13c9aa7f](https://github.com/fledge-framework/fledge/commit/13c9aa7f0d2702dabaa7088a8679c2113f8d295d))
 - **FIX**(fledge_render_2d): fix null safety error on private field. ([6378bb1e](https://github.com/fledge-framework/fledge/commit/6378bb1eb375413aebc469a49353bbcf126f615c))
 - **FIX**(fledge): update dependencies, upgrade melos to v7. ([e513327a](https://github.com/fledge-framework/fledge/commit/e513327a9f77e28d2126f9140e146a9b322c7b94))
 - **FIX**: update dependencies to latest stable versions. ([9e696757](https://github.com/fledge-framework/fledge/commit/9e696757bef8acc802da081690dc918e51f20b9d))
 - **FEAT**(fledge_render_2d): pixel-snap the camera canvas offset when pixelPerfect. ([3137dc16](https://github.com/fledge-framework/fledge/commit/3137dc16178b2d2c35eb4aa9d6d08eae13ccdbe9))
 - **FEAT**: camera-aware widget render path. ([6b8ff1b7](https://github.com/fledge-framework/fledge/commit/6b8ff1b7f1eaf6a930a73d7a4c5a0c4e26f12385))
 - **FEAT**(fledge_render_2d): AtlasSprite gains an anchor field. ([d713ff50](https://github.com/fledge-framework/fledge/commit/d713ff5000a9673fc30b363d7833cf5a1a6be499))
 - **FEAT**(fledge_render_2d): render interpolation between fixed ticks. ([6179b2d5](https://github.com/fledge-framework/fledge/commit/6179b2d5d1392d5719448521f100bbac640b6b7a))
 - **FEAT**(fledge_render_2d): emit TransitionCompleted when a fade transition finishes. ([85d3f225](https://github.com/fledge-framework/fledge/commit/85d3f2250be1ff9b952a5ddf50c6db9eaf78a097))
 - **FEAT**: upgrade tiled version. ([306fdb67](https://github.com/fledge-framework/fledge/commit/306fdb6708c06ff8c29a1a745a9899677bf9ce27))
 - **FEAT**: v0.2 engine restructure — 2D/2.5D desktop game engine. ([bf7c2b6c](https://github.com/fledge-framework/fledge/commit/bf7c2b6cc47837c998786f25bc87997f474c5b1d))
 - **FEAT**(fledge_save): create fledge_save package. ([48a3a327](https://github.com/fledge-framework/fledge/commit/48a3a327b9c0950ec320d7f805cce19bf7a300f6))
 - **FEAT**(fledge_tiled): add CulledTilemapExtractor. ([8ad8e658](https://github.com/fledge-framework/fledge/commit/8ad8e65817ad8074f55929085fe6d8747da6e114))
 - **FEAT**(fledge_tiled): refactor TilemapSpawnConfig API. ([35b12d1e](https://github.com/fledge-framework/fledge/commit/35b12d1eaa72f7e703f6820b4e0f8d69452f509e))
 - **FEAT**: initial commit. ([0e057c5a](https://github.com/fledge-framework/fledge/commit/0e057c5a4646a51d2f7f4c6bd5ed552b745b1b7d))

# Changelog

## [0.2.2] - 2026-09-21



## [0.2.1] - 2026-09-20

### Changed

- SDK floor bumped to Dart `>=3.11.0` / Flutter `>=3.41.0` (was 3.6 / 3.38). Matches the workspace-wide floor.


## [0.2.0] - 2026-09-20

### Changed

- `fledge_render` merged into this package; the old package remains as a re-export shim for one release.
- Sprites now use a real Canvas backend via `drawRawAtlas`.
- `Sprite` / `AtlasSprite` participate in the `DrawLayer` sort scheme.

### Added

- `SpriteDrawer` + `CanvasSpriteDrawer`; `GpuSpriteDrawer` stub for the future GPU path.
- Typed `BackendSpriteData` payload for the extract → draw path.
- `FledgeRenderView` widget as the retained-mode entry point.
- `SpriteMaterial.normalMap` slot (consumed by `fledge_lighting_2d`).


## [0.1.14] - 2026-04-14



## [0.1.13] - 2026-04-14



## [0.1.12] - 2026-04-14



## [0.1.11] - 2026-01-21



## [0.1.10] - 2026-01-06

## [0.1.10] - 2026-01-06

### Features

- **fledge_save:** Create fledge_save package

### Miscellaneous

- Bump versions
- Bump versions



## [0.1.9] - 2026-01-06

## [0.1.9] - 2026-01-06

### Features

- **fledge_tiled:** Add CulledTilemapExtractor



## [0.1.8] - 2026-01-06



## [0.1.7] - 2026-01-05

## [0.1.7] - 2026-01-05

### Miscellaneous

- Bump dependencies



## [0.1.6] - 2026-01-05

## [0.1.5] - 2026-01-04



## [0.1.4] - 2026-01-04



## [0.1.3] - 2026-01-04

## [0.1.2] - 2026-01-03

## [0.1.0] - 2025-01-02

### Added

- Initial release of fledge_render_2d
- Transform2D component for local position, rotation, and scale
- GlobalTransform2D with hierarchy propagation
- TransformPropagateSystem for computing world transforms
- Camera2D with orthographic projection
- Pixel-perfect rendering utilities and camera snapping
- Sprite component for textured quad rendering
- SpriteBundle for convenient entity spawning
- TextureAtlas for sprite sheet support
- AtlasSprite for rendering from texture atlases
- AnimationClip and AnimationPlayer for sprite animation
- Material2D system with shader support
- Orientation component for tracking entity facing direction
