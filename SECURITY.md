# Security Policy

## Supported Versions

Security fixes are made in the latest minor version only. Older versions are not patched; update to the latest
release with `pipx upgrade ilyrics` or `pip install --upgrade ilyrics`, and run `ilyrics --version` to see which
version is installed.

| Version | Supported |
| ------- | --------- |
| 1.6.x   | Yes       |
| < 1.6   | No        |

## Reporting a Vulnerability

Do not open a public issue for a vulnerability. Report it privately through GitHub:
<https://github.com/x96x64/iLyrics/security/advisories/new>.

Include the version (`ilyrics --version`), the steps to reproduce the problem and its effect. You can expect an
answer within a few days. A fix is released together with a security advisory that credits the reporter, unless the
reporter asks not to be named.

## Scope

`ilyrics` runs locally on your Mac and needs no credentials. Its only network access is the one-time download of the
alignment models from their publishers, each checked against a pinned SHA-256 digest. It reads audio files with their
embedded metadata and artwork, lyrics, TTML, LRC and model files, and writes only the output files and the model cache
that you name or configure, together with temporary files that it removes. Reports about unsafe handling of files,
paths, downloads or untrusted input, and about the integrity of the published wheel, are in scope. Problems in the Music
app, in macOS, or in the third-party models themselves are not.
