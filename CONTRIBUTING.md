# Contributing

This project is open source but **not open to outside contributions**. Pull
requests from people other than the maintainer will be closed without review.
The app ships through the Mac App Store, and keeping every line under a single
copyright holder is what keeps that distribution compatible with the GPL.

You are welcome to:

- Open an issue for a bug or an idea.
- Fork it and change it however you like under [GPL-3.0-only](LICENSE); see
  [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for what the license covers.
- Report security problems privately as described in [SECURITY.md](SECURITY.md).

## Running it yourself

Use macOS 14+ with Xcode for the app, and Node 24 for the website:

```sh
bash app/scripts/test-security.sh
cd website && npm ci --ignore-scripts && npm run build && npm run verify
```

The unsigned Debug build needs no private Firebase plist. Follow the reproducible
build instructions in [app/README.md](app/README.md). A fork needs its own cloud
projects, score source, signing identity and bundle id; do not point write
or load-test tools at this project's production services.

The backend is private; [docs/backend.md](docs/backend.md) describes it. Fork pull
requests never receive deployment credentials.
