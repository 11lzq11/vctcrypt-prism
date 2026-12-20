# Third-party notices

This project is a UI port of [VCTCrypt](https://github.com/Tommyaaaa/vctcrypt)
v2.8.0 and is distributed as a whole under the **GNU Affero General Public
License v3.0 (AGPL-3.0)** — see [LICENSE](LICENSE).

## VCTCrypt (upstream)

- Source: https://github.com/Tommyaaaa/vctcrypt
- Author: Tommy
- License: GNU Affero General Public License v3.0 (AGPL-3.0)
- Usage: original application, cryptography engine, file formats, screens and
  all non-UI code. This edition replaces the interface layer only.

The cryptographic engine also vendors `pqcrypto`'s ML-KEM-768 implementation
under `lib/crypto/vendor/mlkem/` (notices preserved in that directory, see
`lib/crypto/vendor/mlkem/LICENSE-pqcrypto`).

## prism_ui

- Source: https://github.com/chen08209/prism_ui
- Author: chen08209
- License: GNU General Public License v3.0 (GPL-3.0)
- Usage: the complete user interface — `PrismApp`, theme and HCT color
  schemes, `PrismScaffold`, `ScaffoldBar`, `AppBar`, `NavigationDock`,
  `NavigationSidebar`, cards, buttons, chips, segmented controls, switches,
  sliders, progress indicators, dialogs, pop-up menus, sheets, banners,
  text fields, selectable text and its long-press edit menu (Copy / Paste /
  Cut / Select all), tooltips, and the `Glyph` icon engine.

prism_ui is licensed under GPL-3.0. GPLv3 and AGPLv3 are compatible in the
direction used here (GPLv3 code may be combined into an AGPLv3 work), so this
combined application is distributed under AGPL-3.0. The full GPL-3.0 license
text is available at https://www.gnu.org/licenses/gpl-3.0.html and the AGPL-3.0
text in [LICENSE](LICENSE).

## Lucide icons

`lib/ui/vct_glyphs.dart` contains glyph path data adapted from
[Lucide](https://lucide.dev) (`lucide-static` 1.94.0).

```
ISC License

Copyright (c) for portions of Lucide are held by Cole Bemis 2013-2022 as part of Feather (MIT).
All other copyright (c) for Lucide are held by Lucide Contributors 2022.

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted, provided that the above
copyright notice and this permission notice appear in all copies.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
```

## Other packages

Dart/Flutter packages used at runtime keep their own licenses; see
`pubspec.lock` and the respective packages on pub.dev.
