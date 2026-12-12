# Decisions
- Keep Android settings intact to minimize upstream conflicts. Use arm64 simulator and device, with no Intel runner requirement.
- Begin with user-selected audio from Files to exercise playback without credentials or unsupported stream extraction. This does not provide YouTube Music parity.
- Generate the Xcode project from a versioned specification to keep integration reproducible.
- Use a dedicated Gradle heap for Kotlin/Native after a 512 MiB daemon stopped during framework linking. Restrict workers to two on the runner.
- Keep development signing opt-in and encrypt the IPA for the owner's age key before publishing a workflow artifact. A development provisioning profile may identify registered devices.
