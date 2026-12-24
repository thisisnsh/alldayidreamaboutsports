# Backend

Two programs that share no code and run in different places:

| Folder | What it does | Runs on |
|---|---|---|
| [`scores/`](scores/README.md) | Collects scores for 13 sports and publishes the files the apps read | a Mac mini |
| [`push/`](push/README.md) | Reads those files and sends alerts to locked iPhones and iPads | Google Cloud Run |

```
scores/ ──▶ Cloudflare R2 ──▶ CDN ──▶ Mac and iPhone apps
                               └────▶ push/ ──▶ APNs ──▶ locked iPhones
```

The files are described in [`app/README.md`](../app/README.md#score-files). Each
folder has its own packages, tests and `.env.example`. Real settings and keys are
never committed.
