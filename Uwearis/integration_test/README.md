# Integration tests (opt-in)

These run the real app against a backend on your machine. `flutter test` only
runs `test/`, so they never run unless you start them yourself.

## `wardrobe_insights_test.dart`

This test covers Wardrobe Insights end to end:
- Overview, Color Palette and Not Yet Styled counts;
- category filtering and paging past 100;
- changes made through the app's own services (hide/unhide, a Manual outfit and its deletion), with both sections updating;
- Garment Details navigation, with a double tap opening only one page;
- My Closet keeping its category;
- signing out and in as another account, with no frame of the previous account;
- the image disk cache keyed by `image_cache_key`;
- zh-TW at 2× text.

**Backend first.** Follow `scripts/e2e/wardrobe_insights/README.md` in the
backend repo:
1. Create the isolated database.
2. `seed.py --reset`. Add `--image-objects` for the image checks.
3. `run_server.py`, which listens on 127.0.0.1:8001 with AI and weather disabled.

Reseed before every run: the test expects the seed's fixed ids.

**Then, on an iOS simulator:**

```bash
flutter drive \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/wardrobe_insights_test.dart \
  -d <simulator id> \
  --dart-define=BASE_URL=http://127.0.0.1:8001 \
  --dart-define=WI_E2E_REAL_IMAGES=true      # only if seeded with --image-objects
  # --dart-define=WI_E2E_SHOTS=<folder>       # optional: screenshots (simulator only)
```

On an Android emulator use `BASE_URL=http://10.0.2.2:8001`.

**What it does and doesn't do:**
- It signs in through the backend's dev-only `POST /auth/dev-token`, so it needs no password and stores no token.
- It refuses any `BASE_URL` that isn't a local address.
- Every result is printed as `WI PASS|FAIL|SKIP …`, and the run ends with `WI SUMMARY n failed of m`.
- `flutter drive` uninstalls the app when it finishes.
- iOS's `takeScreenshot` returns a blank image, so screenshots paint the app's own layer tree instead.
