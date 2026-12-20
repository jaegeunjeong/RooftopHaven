# art/

Game art, sorted by kind. File names are the game data ids, so the game finds a picture
by id alone. Rules (sizes, view, colours, PixelLab settings) are in the Obsidian note
`03-참고자료/03-03 스타일 가이드`.

```
art/
  background/   street below, neighbouring blocks, sky (per floor / roof)
  tiles/        floor, walls, parapet (16x16)
  characters/   hero/, companions/<job>/, enemies/ (infected, raiders), traders/
  facilities/   <facility id>/  built, building, broken
  items/        food/ materials/ medical/ gear/ other/   (<item id>.png, 16x16)
  events/       radio events, expedition places
  ui/           panels, buttons, status icons
  fx/           fire, rain, blowing sand, light
```

- Examples: `facilities/rain_collector/rain_collector.png`, `facilities/rain_collector/rain_collector_broken.png`,
  `items/materials/scrap.png`, `characters/hero/hero_walk.png`
- Light maps: same name + `_emissive` (`stove_emissive.png`)
- Import: filter off (Nearest), no mipmaps, Lossless
- Sizes in world pixels, people about 30 tall: workbench 72x36, stove 42x40, bed 64x32,
  table 68x40, door 34x48, garden bed 56x34, rain collector 48x56, comms tower 20x70
- PixelLab originals go to `assets/ai_raw/` (not in git); `tools/mockup/pixellab_prep.py`
  tidies them (drops the baked shadow, pulls colours to the dust grade) before they come here.
