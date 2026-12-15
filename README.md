# rules_kmp

Bazel rules for Kotlin Multiplatform. A `kmp_library` builds a module's common and platform
source sets for the JVM, Android, Apple platforms (Kotlin/Native) and JS/Wasm, and runs its tests
on each platform.

**Status: early.** The rules come from the Bazel build of a large Kotlin Multiplatform monorepo,
where they build every module, but they have seen little use outside it. Expect breaking changes.

## What's in it

- `kmp_library`: a multiplatform module laid out as in Gradle (`src/<sourceSet>/kotlin`), with
  Kotlin's default source set hierarchy and tests per platform.
- `kmp_jvm_module`, `kmp_jvm_library`, `kmp_jvm_test`: plain Kotlin/JVM.
- `kmp_native_framework`, `kmp_cinterop`, `kmp_native_test`: Kotlin/Native for iOS and macOS,
  with Apple frameworks, C and Objective-C interop, and tests on the host or an iOS simulator.
- `kmp_compiler_plugin`, `kmp_ksp`: compiler plugins and KSP, per platform and for the common
  platform as Gradle's metadata compilation runs it.
- `kmp_android_aar`, `maven_pom`: a module's Android target as the AAR the Android Gradle plugin
  publishes, and a POM listing the Maven coordinates of its dependencies.
- A Maven extension that pins third-party libraries for each platform. `bazel run @maven//:pin`
  resolves the declared artifacts with Gradle, which picks the right variant of each library for
  each platform (klibs for Kotlin/Native, AARs for Android), and writes a lock file;
  `bazel run @maven//:pin_check` fails when the lock was pinned from other declarations. Code
  compiles against the library versions it runs with. Gradle resolves each module's compile
  classpath on its own and can compile against lower versions: `maven.compile_version` records
  them for compilations with `maven_compile_versions = True`, which mirror a Gradle build. A
  validation action fails the build of any other compilation that sees a library at another
  version than it runs with. The lock adds the deployment module of every Quarkus extension a JVM
  platform resolves, for the rules that package Quarkus applications.

## Kotlin version

Each build uses exactly one Kotlin version. The root module must set it, with the checksums of the
files it downloads, in a `kotlin.release` tag; the build fails without one:

```starlark
kotlin = use_extension("@rules_kmp//kotlin:extensions.bzl", "kotlin")
kotlin.release(
    version = "2.5.0",
    compiler_sha256 = "...",
    macos_aarch64_sha256 = "...",
    linux_x86_64_sha256 = "...",
    source_sha256 = {"native/utils/src/org/jetbrains/kotlin/konan/target/Apple.kt": "..."},
)
```

`source_sha256` has the checksum of each Kotlin source file that rules_kmp patches, five files
listed in `kotlin/private/release.bzl`; the extension fails and names the files that are missing or
unknown. Only the root module may set the tag, and only once. The tests of this repository use
the tag in its own `MODULE.bazel`, a dev dependency, which sets 2.5.0.

The LLVM, libffi and Linux arm64 values stay in rules_kmp. A Kotlin release that needs other ones,
or other patches, needs a commit here.

## Requirements

- Bazel 9.
- macOS with Xcode for the Apple targets.
- An Android SDK for the Android targets.

## Getting started

rules_kmp is not on the Bazel Central Registry yet. Depend on a commit, and set the
[Kotlin release](#kotlin-version) in the same `MODULE.bazel`:

```starlark
bazel_dep(name = "rules_kmp")
git_override(
    module_name = "rules_kmp",
    remote = "https://github.com/thomaskioko/rules_kmp.git",
    commit = "<commit>",
)
```

[`examples/basic`](examples/basic) is a complete workspace: a library for the JVM, Android, iOS
and macOS that uses kotlinx-coroutines and kotlinx-serialization, with its tests. Its README has
the commands.

## License

Apache License 2.0. See [LICENSE](LICENSE) and [NOTICE](NOTICE).
