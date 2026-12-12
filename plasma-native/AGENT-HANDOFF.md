# Plasma Native checkpoint

Use the workspace NEXT-AGENT-HANDOFF.md and ROADMAP.md for project state. This module is an isolated Qt experiment on the Plasma UI feature branch. The published package remains the reference.

- [Build and API](README.md) covers the module, example windows, reference host and media commands.
- [Source pin](UPSTREAM.md) records the reviewed inputs and required adaptations.
- [Feature matrix](PARITY.md) separates tested behavior from the remaining physical-device, accessibility and lifecycle checks.
- [Performance](PERFORMANCE.md) records the first matched workloads and the gaps before optimization.

The December 11 local run passed the parent, native, installed-module and 25 matched scene checks. To reproduce, enable PLASMA_TEST_GL on a physical desktop with the verified Qt kit. Inspect renderer identities and effective dimensions before interpreting results. Keep the original captures and records until any replacement evidence has been reviewed.
