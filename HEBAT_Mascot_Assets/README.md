# HEBAT Mascot Assets

Six coordinated otter illustrations for the financial cash-flow mobile app.
Heba is a working asset identifier; Hebalance remains a proposed app name.

All six files are original generated 1254 x 1254 RGBA PNGs with real alpha
transparency. The originals are copied byte-for-byte; no resizing or background
replacement was applied. These are static raster illustrations, not SVG or
animated assets. Generated with the built-in image generation tool.

## Files and suggested usage
| File | State |
| --- | --- |
| assets/mascot/heba_welcome.png | Welcome/onboarding |
| assets/mascot/heba_record.png | Transaction entry and review |
| assets/mascot/heba_projection.png | Projection and what-if exploration |
| assets/mascot/heba_alert.png | Gentle risk/balance attention |
| assets/mascot/heba_success.png | Transaction confirmation/task completion |
| assets/mascot/heba_empty.png | No transactions yet |

The mascot is caramel brown with a cream muzzle/belly and a burgundy wallet
pouch. Keep those identity details when requesting future poses. The projection
card is decorative artwork, not a real chart or forecast result.

## Flutter integration
1. Copy assets/mascot/ into your Flutter app's assets/mascot/ directory.
2. Merge pubspec.fragment.yaml with your existing pubspec.yaml, preserving other
   Flutter settings and asset declarations.
3. Load the corresponding filename, for example:

```dart
Image.asset(
  'assets/mascot/heba_welcome.png',
  width: 200,
  height: 200,
  fit: BoxFit.contain,
  excludeFromSemantics: true,
)
```

Keep labels and explanations in accessible app text. Treat a mascot as decorative
when adjacent text already communicates the state. Never use facial expression
or color as the only warning. Use the success state for an actual completed task;
do not show it before backend confirmation. Permission denial should leave the
assistant supportive and the app's core features available.

Maintain aspect ratio and use contain rather than cropping ears, feet or tail.
The illustrations are designed for onboarding/empty-state areas, not tiny toolbar
icons. There are no words in the artwork, so screen copy can be localized.

## Reuse and generation records
asset-manifest.json records filenames, dimensions, checksums and suggested uses.
generation-prompts.json includes the exact base and state prompts and records the
built-in tool used. Pose variants use the welcome image as an identity reference.
No application code was modified or tested in this task.
