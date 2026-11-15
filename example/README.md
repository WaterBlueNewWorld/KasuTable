# kasu_table example

One app, one tab per way of using `KasuTable`:

- **Scrolling:** every row in one virtualised list, sortable headers (merge sort by default,
  radix sort for the number and date columns), a footer, and a context menu on right-click
  or long-press.
- **Local pages:** every row loaded, shown 25 at a time with a `KasuPager`.
- **Server pages:** `KasuRemotePaging` against a fake server that sorts and pages.
- **Load more:** rows arrive in batches as the list reaches its end.

The code is in [lib/main.dart](lib/main.dart).

## Running it

The example has no platform folders. Add the platforms you want, then run:

```bash
cd example
flutter create . --platforms=web,windows,macos,linux,android,ios
flutter run
```
