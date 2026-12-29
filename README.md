# iconify

iconify is a small native macOS app for making app icons. You pick a background, an icon/emoji, text or an image, and save a folder of PNGs sized for macOS, iOS, iPadOS and the App Store

![iconify in light mode](docs/screenshots/main-light.png)

## Features

### Backgrounds

Four background types, each with its own control:

- **Solid**: single colour
- **Linear**: two colours and a direction - drag the dial to set the angle
- **Radial**: two colours spreading from a centre point you pick
- **Mesh**: a soft blend of the two colours in randomly generated patches


| Solid | Radial | Mesh |
| --- | --- | --- |
| ![Solid background](docs/screenshots/background-solid.png) | ![Radial background](docs/screenshots/background-radial.png) | ![Mesh background](docs/screenshots/background-mesh.png) |

### The icon

The icon section sets what sits on top of the background:

- **Icon**: a Lucide icon, or emoji, chosen from a searchable picker
- **Text**: any text - boldened, scaled to fit
- **Image**: an image file, scaled to fit
- **None**: the background alone

![The icon and emoji picker](docs/screenshots/picker-dark.png)

### Colours

Every colour swatch opens a palette of preset colours, with an additional option for the system colour panel

### Randomise

Randomise picks a random background type, two palette colours, an angle, centre or mesh layout, and a random Lucide icon. The icon colour is chosen from the presets that stay readable against the whole background. There is no undo, so save first if you want to keep a design

### Saving

Give the icon a name and press Save (or ⌘S). iconify asks where to save, then writes a folder named after the icon with eight PNGs:

| File | Size | Notes |
| --- | --- | --- |
| `mac-1024.png` | 1024 × 1024 | Pre-shaped Mac icon: rounded body, transparent padding and a shadow |
| `appstore-1024.png` | 1024 × 1024 | Full square, no transparency |
| `iphone-180.png` | 180 × 180 | Full square, no transparency |
| `ipad-pro-167.png` | 167 × 167 | Full square, no transparency |
| `ipad-152.png` | 152 × 152 | Full square, no transparency |
| `spotlight-120.png` | 120 × 120 | Full square, no transparency |
| `settings-87.png` | 87 × 87 | Full square, no transparency |
| `notification-60.png` | 60 × 60 | Full square, no transparency |

If the folder already holds an earlier iconify export, iconify asks before replacing it

![An exported icon folder](docs/screenshots/export-folder.png)

### Light and dark

iconify follows the system appearance

| Light | Dark |
| --- | --- |
| ![iconify in light mode](docs/screenshots/main-light.png) | ![iconify in dark mode](docs/screenshots/main-dark.png) |

## Releases

Download the latest `.dmg` or `.zip` from the [Releases page](../../releases). Both hold the same app: open the disk image and drag iconify to Applications, or unzip it

Releases aren't signed with a Developer ID yet, this is TBD

## Requirements

- macOS 26 or later on Apple silicon

## Credits

- Icons from [Lucide](https://lucide.dev), under the ISC licence, with some icons from Feather under MIT.
- Emoji names and groups from Unicode's [emoji test data](https://www.unicode.org/Public/emoji/), under the Unicode License v3.

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for versions and full licence texts.

## Licence

iconify is released under the [MIT licence](LICENSE).
