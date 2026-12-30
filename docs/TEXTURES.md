# The scale of textures

**The rule: 128 pixels to a meter, and things drawn at their real size.** A block is 1 m. An average person is 1.75 m.

The owner (2026-12): "Things like bricks should be drawn to real brick scale. There is a little wiggle room for making
things viewable, but we should start with real-world scale." And: "Higher pixel density, less repetition."

## Drawing a texture for the blocks

- **512 by 512 pixels, covering 4 by 4 meters.** Set its **Repeat** to 4 m on the Materials page.
- **1 pixel is 8 mm** (7.8). 1 block is 128 pixels. 10 cm is about 13 pixels.
- **Pixels = centimeters x 1.28.**
- It must tile: the left edge meets the right, the top meets the bottom.
- No light, shadow or bevel is painted in: the game's shader lights it.
- The wiggle room is for thin things only. A joint, a gap or a nail is at least 1 pixel, though a real one may be less.

Another size of area keeps the same 128 pixels to a meter:

| The picture covers (Repeat) | Pixels |
|---|---|
| 1 m | 128 |
| 2 m | 256 |
| **4 m (the starters)** | **512** |
| 8 m | 1024 (the most that can be brought in) |
| 16 m | 1024, which is only 64 to a meter: half as sharp |

**The export writes every picture at one size**, the largest there is, rounded to a power of two. One picture of 1024
makes them all 1024, which is four times the memory for each; it does not make the others sharper.

## How big things are in the 43 starters

The sizes `tools/starter_textures.py` draws. A new texture beside these should match them.

| Texture | Real size | In pixels |
|---|---|---|
| Brick (all three) | 22 cm long, 7.7 cm tall, with its joint | 28 by 10 |
| Brick joint | 1.1 cm | 1.4 |
| Concrete block | 40 by 20 cm, with a 1 cm joint | 51 by 26 |
| Stone block | 25 cm tall, 30 to 65 cm long, joints 1 cm | 32 tall, 38 to 83 long |
| Oak plank | 14 cm wide, 1 to 3 m long | 18 wide |
| Cobble | stones 8 to 25 cm, joints 1 to 2 cm | 10 to 32 |
| Gravel | stones 2 to 5 cm | 3 to 6 |
| Asphalt | chips 1 to 2 cm | 1 to 3 |
| Slate | roof slates: 20 cm of each shows, 17 to 32 cm wide | 26 tall, 22 to 41 wide |
| Concrete | cast in panels 2 by 1 m | 256 by 128 |
| Steel, rusted steel | plates 2 by 1 m, bolts 2.5 cm, one every half meter | 256 by 128, bolts 3 |
| Corrugated steel | waves 7.7 cm apart, sheets 80 cm wide | 10 apart, 102 wide |
| Rough stone | faces about 30 cm across | 38 |
| Flecks of ore | 1 to 5 cm | 1 to 6 |
| Leaves | 5 to 9 cm long | 6 to 12 |
| Grass | blades 3 to 7 cm long | 4 to 9 |
| Sand | ripples about 10 cm apart | 13 |
| Water | meshes of light 20 to 50 cm | 26 to 64 |
| Red dirt | crumbs 2 to 4 cm, stones 2 to 8 cm, cracks 18 cm apart where it is hard | 2 to 5, 2 to 10, 23 |
| Red sand | ripples about 10 cm apart | 13 |
| Red rock | beds 10 to 40 cm thick, upright joints 40 to 90 cm apart | 13 to 50, 51 to 102 |
| Salt crust | plates 40 to 80 cm across, a raised rim of 2 to 4 cm between them | 51 to 102, 3 to 5 |
| Black plastic panel | sheets 1 by 2 m, a rib every 25 cm, strips 6 cm wide over the joints, a screw every half meter | 128 by 256, 32, 8, 64 |
| Fiberglass | molded in pieces 2 by 2 m, a 1 cm seam | 256, 1.4 |
| Bitumen | rolled on in strips 1 m wide | 128 |
| Painted plastic (orange, violet, green) | flat sheets 1 by 2 m, a screw every half meter | 128 by 256, 64 |
| Sulfur concrete | slabs 2 by 2 m, stones 1 to 3 cm in it | 256, 1 to 4 |
| Stained concrete | the plain concrete's panels, 2 by 1 m; rust runs 25 cm to 1.2 m down | 256 by 128, 30 to 150 |
| Steel grating | panels 1 by 1 m; a bar every 6 cm, a cross bar every 12 cm, each 1.6 cm wide (a real one's are 3 cm apart and 5 mm wide: the wiggle room) | 128; 8, 16, 2 |
| Brine | as water's | 26 to 64 |

Dirt, mud, snow, ice, window glass and wood have no one thing in them to measure.

## Other pictures

Each has its own scale, because each is looked at closely.

| Picture | Size | Scale |
|---|---|---|
| Portrait | 256 pixels a block (256 by 256; 256 by 512; 512 by 512) | 256 to a meter |
| Static sign icon | 256 by 256 asked for (16 to 1024 taken) | drawn to fill its slot, not to a real size |
| Sweep board icon | 32 by 32 | a pixel is one flip pixel: 32 to a block |
| Face mask texture | 128 by 120 | about 5 mm a pixel (190 to a meter) |

Characters, clothes, held items and objects have no textures: each part is a flat color, one of the game's 64.

## Where this is in the code

- `tools/starter_textures.py`: the starters, and `PX`, the 128.
- `core/block_material.gd`: `STARTER_SIZE` (4 m), the sizes a Repeat can be, the largest picture taken, the export.
- `SPEC.md` section 7.9: the owner's decisions on materials.
