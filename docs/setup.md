# Setup

Apps consuming prebuilt modules need Node and their normal platform build tools, **not Rust or Nix**.
Install `@rnrs/runtime` and the module package; rendering apps also install `@rnrs/surface`.
Follow the [app setup](#use-a-module-in-an-app) below.

Module authors and apps opting into source builds also need the Rust tools listed here.

## Use a module in an app

Apps install `@rnrs/runtime` and the module package, for example a module archive from `npm pack`:

```sh
npm install @rnrs/runtime /absolute/path/to/demo-crc-0.1.0.tgz
```

Android and iOS apps link modules' prebuilt binaries and need no Rust. Modules without one
are built from source when the app lists them in `rustNativeApp.sourceBuild`
([app builds](packaging.md#app-builds)). The first source build
writes `rnrs-<target>.Cargo.lock` in the app root; commit it. Add `.rnrs/` to the
app's `.gitignore`. CI builds should use `rnrs build --locked`, `RNRS_LOCKED=1` or Gradle
`-Prnrs.locked=true` ([lock files](packaging.md#lock-files)).

### Web (Vite)

Write the app's module registry, then initialize it once before any module call:

```ts
import {initRnrs} from '@rnrs/runtime/web';
import * as modules from './.rnrs/web/rnrs.js';

initRnrs(modules).then(() => { /* call modules */ });
```

```sh
npx rnrs build --target web --app .    # Node only, unless rustNativeApp.sourceBuild lists modules
npx vite build
```

Modules with prebuilt Wasm binaries are imported from their packages. Modules listed in
`rustNativeApp.sourceBuild` are built into one bundle, which needs cargo, the wasm32 target and
the pinned wasm-bindgen CLI. Rerun `rnrs build` after installing or updating a module. `RNRS_WASM_BINDGEN` selects another
`wasm-bindgen` CLI. Modules run on the browser main thread; workers are not supported.

### Android

Use a React Native **0.88.0** app (`npx @react-native-community/cli@20.2.0 init App --version 0.88.0`).
Install the packages, then build as usual; the framework's Gradle task links the modules (and
builds those listed in `rustNativeApp.sourceBuild`):

```sh
cd android && ./gradlew assembleRelease
```

- **Nix SDK:** it has only build-tools 37.0.0. Add `--init-script "$REPO/scripts/consumer/nix-sdk.init.gradle"`, which sets library modules' `buildToolsVersion` without editing the app.
- **Tools outside the shell:** the Gradle task runs `node`, and `cargo` only for source builds. If they are not on Gradle's `PATH` (Android Studio started from the desktop), set `NODE_BINARY` or `-Prnrs.node=/absolute/path/to/node`, and `RNRS_CARGO` with the matching `RUSTC`. Relative paths are rejected.
- **ABIs:** select the architectures your app needs with `reactNativeArchitectures`; the integration maps `arm64-v8a`, `armeabi-v7a`, `x86` and `x86_64` to Rust targets. Your module packages must supply binaries for the selected targets (or support source builds).
- Android Studio sync warns that the module list is not generated yet; the first Gradle build writes it.

### iOS

Use a React Native 0.88.0 app, on a Mac. The module needs `ios` in its targets.

```sh
cd ios && RCT_USE_RN_DEP=1 RCT_USE_PREBUILT_RNCORE=1 pod install
```

`pod install` runs node to check and link the modules' prebuilt binaries. Then build with Xcode,
or `xcodebuild` from the same shell. Only for modules listed in `rustNativeApp.sourceBuild`, a pod
script phase builds them with cargo. If Xcode cannot find Node, set `NODE_BINARY` in `ios/.xcode.env.local`.
For source builds, also export the Cargo settings:

```sh
export NODE_BINARY=/absolute/path/to/node
export RNRS_CARGO="$HOME/.cargo/bin/cargo"   # or: export PATH="$HOME/.cargo/bin:$PATH"
export RUSTUP_TOOLCHAIN=1.90.0
```

`use_frameworks!` is not supported. See [iOS integration](ios.md).

### Cargo configuration

For source builds, put shared Cargo settings in `.cargo/config.toml` in the app or an ancestor
directory. `rnrs build` and `rnrs lock` run Cargo from the selected app, including when you
pass `--app` from elsewhere. `rnrs test` and `rnrs build-native` use the module package directory.
The generated bundle has its own Cargo workspace. Use the config file for dependency patches,
target rustflags and release profile overrides that should apply to that workspace.

```toml
[patch.crates-io]
bevy_render = { path = "vendor/bevy_render" }

[profile.release.package.my-engine]
incremental = true
```

### Expo

Use Expo SDK 58 with prebuild and a development or release build. Expo Go cannot load custom
native code. Set `ios.bundleIdentifier` in `app.json` for a real app.

## Tools

Rust tools are for module authors and explicit source builds only.

| Need | For |
| --- | --- |
| Node 24, npm | everything |
| rustup with Rust **1.90.0** | any Rust build (project toolchain) |
| target `wasm32-unknown-unknown`, `wasm-bindgen` CLI **0.2.129** | compiling web modules |
| JDK 17, Android SDK 37 (build-tools 37.0.0), NDK 27.1.12297006, CMake 3.22.1 | Android app builds |
| targets `aarch64-linux-android`, `armv7-linux-androideabi`, `i686-linux-android`, `x86_64-linux-android` | compiling Android modules |
| macOS, Xcode, CocoaPods | iOS app builds |
| targets `aarch64-apple-ios`, `aarch64-apple-ios-sim`, `x86_64-apple-ios`; `llvm-tools` component | compiling iOS modules |

Install the Rust toolchain and the targets you need (this needs the network):

```sh
rustup toolchain install 1.90.0 --profile minimal --target wasm32-unknown-unknown
#   Android: --target aarch64-linux-android      iOS: --target aarch64-apple-ios --target aarch64-apple-ios-sim
export RUSTUP_TOOLCHAIN=1.90.0      # Gradle/Xcode builds inherit it when started from this shell
```

rnrs installs nothing. If a Rust target is missing, `rnrs build` stops before compiling and prints
the `rustup target add` command; a missing web `wasm-bindgen` CLI is reported the same way.

### Nix shells

Optional, for framework development and module authors.

This repository's flake provides the system tools, but **not** Rust toolchains or targets:

| Shell | Host | Provides |
| --- | --- | --- |
| `nix develop "$REPO"` | x86_64 Linux | Node 24, rustup, JDK 17, Android SDK/NDK/CMake, adb |
| `nix develop "$REPO#web"` | x86_64 Linux | Node 24, rustup, wasm-bindgen, esbuild, Chromium |
| `nix develop "$REPO#host"` | x86_64 Linux | Node 24, rustup, clang, CMake: Rust and C++ tests without the Android SDK |
| `nix develop "$REPO#ios"` | macOS | Node 24, rustup, CocoaPods. Xcode comes from the system. |

- Set `REPO` to the absolute path of this checkout. Your module and apps live outside it, so `.` does not work.
- Run commands inside the shell, or pass them with `nix develop "$REPO#web" --command bash -c '…'`.
- Do not start a login shell (`bash -l`) inside it: your profile can reset `PATH` and hide the shell's `cargo`, `rustup` and `wasm-bindgen`.
- There is no Android or web shell on macOS, and no shell for aarch64 Linux. Without flakes enabled, run `nix --extra-experimental-features 'nix-command flakes' develop …`.

## Workspace and packages

Create modules and apps in their own directories, outside any other npm package, and write a
`package.json` before running `npm install`; otherwise npm installs into the nearest parent package.

| Package | Purpose |
| --- | --- |
| `@rnrs/cli` | The `rnrs` command. Scaffold with `npm exec --package=@rnrs/cli -- rnrs init`, then use `npx rnrs`. The unscoped npm package `rnrs` is unrelated. |
| `@rnrs/runtime` | Runtime, spec types, native integration and framework crates. Modules use it as a peer dependency; apps install it directly. |
| `@rnrs/surface` | Rendering surfaces; only renderer modules and their apps need it. |

`npx rnrs help` lists the commands.

### TypeScript

The tutorials type-check app code with `typescript@7.0.2`. TypeScript 7 ships no `tsserver`, so
editors need its native language-service extension. Write `react-native.config.js` rather than
`.ts`: the config loader calls `require('typescript').transpileModule`, which TypeScript 7 does not provide.

### Local framework packages

To try an unpublished framework checkout, build its package archives:

```sh
cd "$REPO"
npm ci --ignore-scripts
node scripts/pack.mjs
PACK="$REPO/.generated/pack"
```

Then, wherever a tutorial installs framework packages from the registry, install the matching
archives instead, all **in one `npm install` command** so npm does not look up a framework
dependency in the registry before its archive is installed:

```sh
npm install "$PACK/rnrs-runtime-0.4.1.tgz" "$PACK/rnrs-cli-0.4.1.tgz"   # add rnrs-surface-0.4.1.tgz for renderers
```

## Troubleshooting

| Symptom | Fix |
| --- | --- |
| `rnrs: the generator needs the TypeScript 6 compiler API` | Reinstall `@rnrs/cli` (apps and modules) or run `npm ci` (this repository). |
| `cargo`, `rustup` or `wasm-bindgen` not found inside the Nix shell | Use a non-login shell, then install the toolchain ([tools](#tools)). |
| `npm install` changed a parent directory's `package.json` | Write the package's own `package.json` first. |
| `rnrs init: nothing was written` | It lists the conflicting files and fields. Fix them by hand, or use an empty directory. |
| `does not match its spec for this rnrs version` | Rebuild and reinstall the module archive (`npm pack` regenerates). |
| `generated from different specs` at runtime | Wrapper and glue are out of sync: reinstall matching module packages and rebuild. |
| `rnrs-<target>.Cargo.lock is missing` or stale | Run `npx rnrs lock --target T` and commit the lock. |
| Web: error mentioning `initRnrs` | Wait for `initRnrs(modules)` before any module call. |
| `rnrs build --target web` refuses a module | The module lacks `web` in its targets. |
| `the Rust target … is not installed` | Run the printed `rustup target add …` in the shell that builds. |
| `cannot run cargo` | Install rustup and the toolchain, or set `RNRS_CARGO`. |
| `needs the wasm-bindgen CLI …` | Run the printed `cargo install wasm-bindgen-cli --version … --locked`, or use `nix develop "$REPO#web"`. |
