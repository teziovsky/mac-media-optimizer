# Mac Media Optimizer

Native macOS app for offline compression of images, videos, PDFs, and GIFs. Drop files on the main window or floating shelf — the app optimizes them locally with no cloud uploads.

> The Xcode target, scheme, and Swift module are all named `MacMediaOptimizer`; the user-facing app name is **Mac Media Optimizer**.

## Features

- **Drop to optimize** — main window drop zone plus a drag-activated floating shelf (hold ⇧ Shift while dragging files)
- **Supported formats** — PNG, JPEG, WebP, HEIC, TIFF, MP4, MOV, PDF, GIF
- **Quality presets** — Visually lossless (default), Balanced, Smallest
- **Smart skip** — keeps the original when optimization would not reduce size
- **Save modes** — copy with `-optimized` suffix (default) or replace in place
- **Hot folder** — watch a folder and auto-optimize new files
- **Space saved stats** — lifetime bytes saved counter
- **Dependency installer** — one-click Homebrew install for libvips, FFmpeg, Ghostscript, Gifsicle, QPDF

### Compression engines

| Type   | Primary                          | Fallback / optional                       |
| ------ | -------------------------------- | ----------------------------------------- |
| Images | libvips (`vips`)                 | ImageIO (built-in)                        |
| Video  | AVFoundation HEVC (VideoToolbox) | FFmpeg (`hevc_videotoolbox` / SVT-AV1)    |
| PDF    | Ghostscript                      | QPDF linearize (visually lossless preset) |
| GIF    | Gifsicle `-O3`                   | —                                         |

Video optimization works without Homebrew. PDF and GIF require Ghostscript and Gifsicle respectively. Images reach best quality with libvips installed.

## Requirements

- macOS 14+
- Xcode 15+
- Optional: [Homebrew](https://brew.sh) for libvips, FFmpeg, Ghostscript, Gifsicle, QPDF

## Build & run

```bash
npm run open    # open in Xcode
npm run run     # debug build and launch
npm run install # release build to /Applications
```

SPM compile-only:

```bash
swift build
swift test
```

## Settings

- **Quality preset** — Visually lossless / Balanced / Smallest
- **Save mode** — `-optimized` sibling or replace in place
- **Hot folder** — enable and choose a watched directory
- **Dependencies** — tool paths and Homebrew install button
- **Maximum compression video mode** — SVT-AV1 via FFmpeg (Smallest preset)

## Notes

- **Drop shelf** — appears while dragging files when the modifier key is held (default: ⇧ Shift); corner and key configurable in Settings
- All processing is local; files never leave your Mac.
