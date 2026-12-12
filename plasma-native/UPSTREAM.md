# Reference source

The specification is [CruxGarden/plasma-ui at 8a93bee4780eba47eefcb5d9725ffe782d8421f6](https://github.com/CruxGarden/plasma-ui/tree/8a93bee4780eba47eefcb5d9725ffe782d8421f6), package `@cruxgarden/plasma-ui` 0.8.0, MIT © 2026 Crux Garden. The parent of this directory contains the source. Native development can advance the branch while those input files stay identical.

[upstream.lock.json](upstream.lock.json) records the revision, Git blob IDs and SHA-256 digests of the library sources, package manifest and license. [The importer](tools/import-upstream.mjs) checks both hashes for every recorded input before executing the TypeScript shader generator. [The import test](tests/import-test.mjs) corrupts a temporary copy to verify rejection. Only configure with trusted sources. To use a separate checkout, pass `-DPLASMA_UPSTREAM=/absolute/path/to/plasma-ui`. The tests and Electron comparison use the parent checkout.

The merge into main advances the pin from `8fd6799` to `8a93bee`. Only the Playwright and Prettier development dependency versions and the npm lockfile changed. All library source and license hashes match the original reference.

## Adaptations

- Call the original `makeShaders` and specialize the surface array lengths at GL program creation. Switch GLSL ES 300 to desktop 330 core, remove the ES precision declaration, explicitly implement the cubic ramp for reversed edges, and premultiply the clear-ground output at Qt's alpha boundary. Keep the original seven material equations. The importer inserts [the native Pearl branch](src/pearl.glsl) ahead of the original material selection. Only the plasma material with rim mode 3 uses it. The default path and source pin remain intact.
- Strip TypeScript syntax for QML's JS engine. Replace the snap candidate `flatMap` with an order-preserving one-level concatenation. Use the original mood resolver, hex conversion and velocity tracker. The full upstream spring runs against a synthetic animation clock in tests. QML advances its own layer state and checks positions against that implementation.
- C++ owns OpenGL targets and pass scheduling. QML supplies layout, input, the frame clock, palette and accessibility. The comparison host builds the unchanged React library in the parent, including its original WebGL2 renderer.
- The generated header and JS are build outputs. CMake installs the source manifest and both license notices with the module. To update the pin, review the upstream diff, regenerate the hashes from the reviewed tree, run the upstream and native suites, then compare new matched frames and measurements. Never update the lock just to bypass an import failure.

## Experimental Metal benchmark

[metal.mjs](tools/metal.mjs) reads the generated desktop header, specializes its array marker to the fixture's 16-surface budget, moves uniform values to 16-byte slots in a std140 block and assigns explicit output locations and texture bindings. Qt Shader Baker translates the resulting GLSL to MSL 2.0. The generator resolves final texture indices from the emitted function arguments. The harness supplies a fullscreen triangle, keeps the GL row order throughout the pass graph and mirrors the texture once at the Qt presentation boundary. The original package source and pin are unchanged.
