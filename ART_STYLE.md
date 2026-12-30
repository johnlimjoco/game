# Art style: painted pixel minimalism

A muted, rainy fantasy world built from big flat shapes, like a gouache painting cut down to a few
colors and seen through chunky pixels. The world is still; the wind, the cloak and the light bring
it to life. 3D gives it depth and smooth movement, but each frame should read as a flat
illustration. `scenes/flat.tscn` is the example to match.

When working from a reference, take its design (silhouette, proportions, mood), not its rendering
(textures, gradients, lighting).

## Shape
1. The silhouette comes first. The hunter is about 60 pixels tall: whatever doesn't read as a solid
   black shape at that size gets simplified.
2. Merge small parts into big masses. A tree is a few clumps of leaves; grass is a solid block, not
   blades.
3. Nothing thinner than one big pixel. It flickers.
4. Exaggerate one or two features, like the hood or a hat.

## Color
5. Exactly three flat tones to a material: dark, middle, light. No gradients, texture or shine.
6. Muted and earthy. A shadow is a darker version of the same color, never black.
7. Neighbors of the same kind share the same three tones, so they merge into one mass.

| Material | Dark | Middle | Light |
|---|---|---|---|
| Grass | `#454f2e` | `#6d7a48` | `#8b9258` |
| Earth | `#55483c` | `#7d6a55` | `#988467` |
| Leaves | `#2c3d2c` | `#465c3b` | `#69794c` |
| Pine | `#243630` | `#385140` | `#527050` |
| Bush | `#33472e` | `#536a3e` | `#78884f` |
| Bark | `#3b2b23` | `#5d4232` | `#7f5e45` |
| Stone | `#58606a` | `#85898a` | `#adaca1` |
| Cloak | `#2b3d2d` | `#46603f` | `#68805a` |
| Leather and linen | `#2d2822` | `#50463a` | `#786a52` |

The working copy of these is `KINDS` in `scripts/core/look.gd`, with the rest of the game's materials.

## Light and edges
8. One sun decides the tones: light where it hits, middle on the sides, dark in shade.
9. Tones meet at hard, slightly ragged edges, like a dry brush. Never blurred.
10. Outlines are optional (O): one screen pixel, in the object's own darkest tone.

## Detail and motion
11. Large surfaces stay plain. Interest comes from shadows, silhouettes and movement.
12. Texture never stands in for motion. If a surface feels empty, let something pass over it, like
    the wind.
13. Movement is smooth and has weight, however chunky the pixels.

## Camera
14. 360 rows, in a window 1080 tall so that each is exactly 3 x 3 screen pixels, from far back and about 40 degrees above, the hunter about a sixth of the screen.
15. Mist tells near from far, since flat shapes can't: none for the first 25 meters around the hunter (14 in
    forest and caves), then clearly paler, so one hill's edge parts from the next, then slowly thicker, with the mountains still showing. In caves things fade
    into the dark instead. This is the one soft fade in the picture.

## The exception
The bear stays a matte near-black silhouette with small eyes: its darkest tone covers most of it.

## Test
Shrink the picture to 360 pixels tall. If everything in it can be named, and each object has three
tones, it fits.
