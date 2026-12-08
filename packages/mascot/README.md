# Zu, the Zusaid character

![All ten poses](docs-sheet.jpg)

"Zu" is a working name pending founder approval.

## The idea

The Zusaid mark ends in one hooked stroke with a flat cut. Zu wears that stroke as a crest. It is what identifies Zu in silhouette, in one colour, at small sizes and without any logo.

Directions considered and rejected: a hooded cream figure (too close to the reference), a head made of the whole mark (distorts the logo), and a screen-faced companion (reads as a generic AI robot).

## Fixed rules

| Element | Rule |
|---|---|
| Body | One soft squircle, deep green `#0D2420` plush, slightly narrower at the top |
| Crest | One lime `#D6F086` flocked stroke, rooted left of centre, hooking down on the viewer's right, flat end. Never mirrored, never removed |
| Eyes | Two upright warm-white capsules. Happy is two arches; resting is two shallow curves |
| Mouth | A thin line, optional. No teeth or tongue |
| Limbs | Short mitten arms and rounded feet. No fingers |
| Badge | The official mark, unaltered, on the chest. Left off when a prop would half cover it |
| Props | One per pose, in lime, deep green, white or metal |

Colours are those of the character brief. Rendered fur reads lighter or darker than the flat hex values because it is lit.
Do not stretch, recolour, outline or redraw Zu. For a new pose, add it to `source/zu.py` and render it.

## Using it

Copy `assets/*.webp` into the app's `public/mascot/`, import the stylesheet once, then:

```tsx
import '@zusaid/mascot/styles.css';
import { ZuMascot } from '@zusaid/mascot/react';

<ZuMascot pose="empty" size={200} />
<ZuMascot pose="welcome" size={320} priority alt="Zu waving hello" />
```

Zu takes no clicks and reserves its own square. Motion exists only for `loading` and `celebrating` and stops under reduced motion. Pair it with text that states what happened; the picture never carries the message alone.

Below 96px the face and badge stop reading, so use the official logo instead. On dark backgrounds, give Zu a light panel: deep-green fur disappears into ink.

## Re-rendering

Needs Python with `bpy` 5.x and Pillow. From `source/`:

```bash
python3 zu.py 1600 48 default welcome   # width, samples, poses
python3 post.py default welcome         # contact shadow; render default first
python3 export.py                       # WebP assets
```
