# Package repository

- Keep releases.env as the selection of platform releases. Check the manifest digest and package checksums. Sign staged RPM copies only. Preserve upstream Release assets.
- Keep the build, client checks and deployment distinct. Use a disposable key for verification. The production key belongs in the protected deployment environment. Never put secret material in Git, artifacts or logs.
- check.sh contacts the live site. It downloads packages without installing them. Run it on a disposable host and compare candidate versions after deployment.
- Keep publication explicit. Do not enable publish, change the trusted fingerprint or deploy without maintainer authorization.
- Keep APT, DNF5 and Pacman signature checks enabled. Test new package families or migration procedures separately before documenting them as supported.
