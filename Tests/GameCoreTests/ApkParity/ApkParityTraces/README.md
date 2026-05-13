# APK Golden Traces

Drop APK run logs here as `.json` files (one run per file).

They should follow the schema described in `APK_RUN_LOG_FORMAT.md`.

The test `ApkGoldenTraceSuiteTests` will load every `.json` file in this folder and replay/diff it.

