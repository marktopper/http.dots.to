# HTTP Dots

A static gallery of HTTP status memes, with five character styles and a text-free source illustration for every poster.

- Home page: `index.html`
- Style pages: `troll-face/index.html`, `pepe/index.html`, `this-is-fine/index.html`, `anonymous/index.html`, `yao-ming/index.html`
- Posters: `<style>/status-<status>.png`
- Transparent, text-free originals: `<style>/<status>.png`
- Original art source archive: `<style>/originals/<status>.png`

The gallery contains 64 registered statuses across the five styles (320 posters and 320 original illustrations). Unassigned codes are omitted. IANA currently lists status 104, Upload Resumption Supported, as a temporary registration expiring 2027-11-13; status 306 and 418 are marked unused, and 510 is marked obsoleted. The page labels these registration notes.

Registry: [IANA HTTP Status Code Registry](https://www.iana.org/assignments/http-status-codes)

Rebuild every cutout original and composed poster with the built-in macOS image APIs:

```sh
swift scripts/build-posters.swift --all
```

To rebuild one image pair, pass a style and registered status code, for example:

```sh
swift scripts/build-posters.swift pepe 404
```
