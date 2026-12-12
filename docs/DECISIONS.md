# Decisions
- Keep Android settings intact to minimize upstream conflicts. Use arm64 simulator and device, with no Intel runner requirement.
- Begin with user-selected audio from Files to exercise playback without credentials or unsupported stream extraction. This does not provide YouTube Music parity.
- Generate the Xcode project from a versioned specification to keep integration reproducible.
