"""The kotlin module extension: the pinned Kotlin compilers that rules_kmp's toolchains use."""

load("//kotlin:version.bzl", "KOTLIN_VERSION")
load("//repositories:kotlin.bzl", "kotlin_compiler_repository", "kotlin_native_repository", "kotlin_patched_sources_repository")

def _disabled_repository_impl(rctx):
    fail(rctx.attr.message)

_disabled_repository = repository_rule(
    implementation = _disabled_repository_impl,
    attrs = {"message": attr.string(mandatory = True)},
)

_APPLE_TARGETS_SOURCES = [
    "native/utils/src/org/jetbrains/kotlin/konan/target/Apple.kt",
    "native/utils/src/org/jetbrains/kotlin/konan/target/HostManager.kt",
    "native/utils/src/org/jetbrains/kotlin/konan/target/Platform.kt",
]

_CACHE_CLASS_FIELDS_SOURCES = [
    "kotlin-native/backend.native/compiler/ir/backend.native/src/org/jetbrains/kotlin/backend/konan/lower/CacheInfoBuilder.kt",
    "kotlin-native/backend.native/compiler/ir/backend.native/src/org/jetbrains/kotlin/backend/konan/serialization/CacheSerializationSupport.kt",
]

_DEFAULT_RELEASE = struct(
    version = KOTLIN_VERSION,
    compiler_sha256 = "eed3e0c994d7588d27f74e80c5623a97118006d78ed2c5bb756af97903815a27",
    macos_aarch64_sha256 = "70c5e9fd067b3f687ab9f176842b353972cbd675945cf2ed4a1f298c21112d19",
    linux_x86_64_sha256 = "1f45603592211f0bd5c23d31f9846625de4bc16a68c7c50011e2e1a82782c253",
    source_sha256 = {
        "native/utils/src/org/jetbrains/kotlin/konan/target/Apple.kt": "bb92a130baca891f43348625738e49891e752f36aacf805010e3308d4402693d",
        "native/utils/src/org/jetbrains/kotlin/konan/target/HostManager.kt": "5c70bf62fa03b3cb1428acc6810e27cba082b6f1f792ed05105095499e88d6b7",
        "native/utils/src/org/jetbrains/kotlin/konan/target/Platform.kt": "d7be35a14d6b394637f182d62d6b9b375589875116c9d4411996acf4714a5559",
        "kotlin-native/backend.native/compiler/ir/backend.native/src/org/jetbrains/kotlin/backend/konan/lower/CacheInfoBuilder.kt": "be38ad65ba00dac0eaca10dc417da84713d584e3f47aca3c32136491ad17704c",
        "kotlin-native/backend.native/compiler/ir/backend.native/src/org/jetbrains/kotlin/backend/konan/serialization/CacheSerializationSupport.kt": "9a8b0e8e36f67b93156adab2e6bacc586761a0e141b3f69281193a0c89879fe9",
    },
)

def _release(module_ctx):
    root_releases = []
    for module in module_ctx.modules:
        for release in module.tags.release:
            if not module.is_root:
                fail("kotlin.release() sets the Kotlin version of the whole build, so only the root module may use it, but module '%s' does." % module.name)
            root_releases.append(release)
    if not root_releases:
        return _DEFAULT_RELEASE
    if len(root_releases) > 1:
        fail("kotlin.release() is set %d times in the root module; set it once." % len(root_releases))
    release = root_releases[0]
    patched_sources = _APPLE_TARGETS_SOURCES + _CACHE_CLASS_FIELDS_SOURCES
    unknown_sources = [path for path in release.source_sha256 if path not in patched_sources]
    if unknown_sources:
        fail("kotlin.release() has sha256 values for sources that rules_kmp does not patch: %s. The sources it patches are: %s." % (unknown_sources, patched_sources))
    missing_sources = [path for path in patched_sources if path not in release.source_sha256]
    if missing_sources:
        fail("kotlin.release() has no sha256 value in source_sha256 for the sources that rules_kmp patches: %s." % missing_sources)
    return release

def _sources(release, paths):
    return {path: release.source_sha256[path] for path in paths}

def _kotlin_impl(module_ctx):
    release = _release(module_ctx)
    version = release.version
    kotlin_compiler_repository(
        name = "kotlin_compiler",
        urls = ["https://github.com/JetBrains/kotlin/releases/download/v{v}/kotlin-compiler-{v}.zip".format(v = version)],
        sha256 = release.compiler_sha256,
        version = version,
    )
    kotlin_native_repository(
        name = "kotlin_native_macos_aarch64",
        version = version,
        dist_urls = [
            "https://repo1.maven.org/maven2/org/jetbrains/kotlin/kotlin-native-prebuilt/{v}/kotlin-native-prebuilt-{v}-macos-aarch64.tar.gz".format(v = version),
            "https://github.com/JetBrains/kotlin/releases/download/v{v}/kotlin-native-prebuilt-macos-aarch64-{v}.tar.gz".format(v = version),
        ],
        dist_sha256 = release.macos_aarch64_sha256,
        dist_strip_prefix = "kotlin-native-prebuilt-macos-aarch64-{v}".format(v = version),
        # The compiler fetches these into ~/.konan on first use. They are listed in
        # konan/konan.properties of the distribution (llvm.macos_arm64.user, libffiDir.macos_arm64).
        dependencies = {
            "llvm-21-aarch64-macos-essentials-97": [
                "https://download.jetbrains.com/kotlin/native/resources/llvm/21-aarch64-macos/llvm-21-aarch64-macos-essentials-97.tar.gz",
                "62fd78f090353aa7b2c6601ad6f95bd7a0b0558b18f86978043cc878321b408a",
            ],
            "libffi-3.3-1-macos-arm64": [
                "https://download.jetbrains.com/kotlin/native/libffi-3.3-1-macos-arm64.tar.gz",
                "8ca0102ad5b626e8b1699f311ab098354a90154ea3e44951f28ebdd256862ba9",
            ],
        },
        apple_toolchain_llvm = "llvm-21-aarch64-macos-essentials-97",
    )

    # Compiles Apple klibs on Linux, and with the patched classes below builds their static caches.
    # cinterop and linking need Xcode and stay on macOS.
    kotlin_native_repository(
        name = "kotlin_native_linux_x86_64",
        version = version,
        dist_urls = [
            "https://repo1.maven.org/maven2/org/jetbrains/kotlin/kotlin-native-prebuilt/{v}/kotlin-native-prebuilt-{v}-linux-x86_64.tar.gz".format(v = version),
            "https://github.com/JetBrains/kotlin/releases/download/v{v}/kotlin-native-prebuilt-linux-x86_64-{v}.tar.gz".format(v = version),
        ],
        dist_sha256 = release.linux_x86_64_sha256,
        dist_strip_prefix = "kotlin-native-prebuilt-linux-x86_64-{v}".format(v = version),
        # konan/konan.properties: llvm.linux_x64.user, libffiDir.linux_x64.
        dependencies = {
            "llvm-21-x86_64-linux-essentials-116": [
                "https://download.jetbrains.com/kotlin/native/resources/llvm/21-x86_64-linux/llvm-21-x86_64-linux-essentials-116.tar.gz",
                "0b1f290214dd7ec20e2506210967e0ebd735cdefc3a3b4485bbccb439fa78e5b",
            ],
            "libffi-3.2.1-2-linux-x86-64": [
                "https://download.jetbrains.com/kotlin/native/libffi-3.2.1-2-linux-x86-64.tar.gz",
                "9d817bbca098a2fa0f1d5a8b9e57674c30d100bb4c6aeceff18d8acc5b9f382c",
            ],
        },
        apple_dist_urls = [
            "https://repo1.maven.org/maven2/org/jetbrains/kotlin/kotlin-native-prebuilt/{v}/kotlin-native-prebuilt-{v}-macos-aarch64.tar.gz".format(v = version),
            "https://github.com/JetBrains/kotlin/releases/download/v{v}/kotlin-native-prebuilt-macos-aarch64-{v}.tar.gz".format(v = version),
        ],
        apple_dist_sha256 = release.macos_aarch64_sha256,
        apple_dist_strip_prefix = "kotlin-native-prebuilt-macos-aarch64-{v}".format(v = version),
        apple_toolchain_llvm = "llvm-21-x86_64-linux-essentials-116",
    )

    # JetBrains publishes no Linux arm64 distribution. This one is built from the same release tag,
    # with JetBrains' standard library; a Kotlin bump needs a new release of it.
    if any([mod.tags.linux_arm64 for mod in module_ctx.modules]):
        arm64_release = "https://github.com/voize-gmbh/kotlin/releases/download/v{v}-linux-arm64/".format(v = version)
        kotlin_native_repository(
            name = "kotlin_native_linux_aarch64",
            version = version,
            dist_urls = [arm64_release + "kotlin-native-prebuilt-linux-aarch64-{v}.tar.gz".format(v = version)],
            dist_sha256 = "e7dfc692c1e0b1d0ad9ada67031a67b0544974ba77220445c21efc7949281ea3",
            dist_strip_prefix = "kotlin-native-prebuilt-linux-aarch64-{v}".format(v = version),
            # JetBrains hosts no LLVM or libffi for this host either; they come with the release.
            dependencies = {
                "llvm-21-aarch64-linux-essentials-1": [
                    arm64_release + "llvm-21-aarch64-linux-essentials-1.tar.gz",
                    "35e9a2566bf7cb44de427669d010117e98148ca5ea1a4ffef291218581d376a9",
                ],
                "libffi-3.4.6-1-linux-aarch64": [
                    arm64_release + "libffi-3.4.6-1-linux-aarch64.tar.gz",
                    "ad212a7541b98ed2a4ebb3b510f4cdebf2919b8b0cc9dd5a321558a5f4282b13",
                ],
            },
            apple_dist_urls = [
                "https://repo1.maven.org/maven2/org/jetbrains/kotlin/kotlin-native-prebuilt/{v}/kotlin-native-prebuilt-{v}-macos-aarch64.tar.gz".format(v = version),
                "https://github.com/JetBrains/kotlin/releases/download/v{v}/kotlin-native-prebuilt-macos-aarch64-{v}.tar.gz".format(v = version),
            ],
            apple_dist_sha256 = release.macos_aarch64_sha256,
            apple_dist_strip_prefix = "kotlin-native-prebuilt-macos-aarch64-{v}".format(v = version),
            apple_toolchain_llvm = "llvm-21-aarch64-linux-essentials-1",
        )
    else:
        _disabled_repository(
            name = "kotlin_native_linux_aarch64",
            message = "Static caches on Linux arm64 need Kotlin/Native for that host: add kotlin.linux_arm64() to MODULE.bazel.",
        )

    # The compiler enables Apple targets on macOS only; the patch also enables them on other hosts
    # when told where an Apple toolchain is. Its classes go ahead of the compiler jar.
    kotlin_patched_sources_repository(
        name = "kotlin_native_apple_targets_patch",
        version = version,
        files = _sources(release, _APPLE_TARGETS_SOURCES),
        patches = [Label("//repositories/patches:kotlin_native_apple_targets_on_linux.patch")],
    )

    # The same classes for the Linux arm64 distribution, whose HostManager also knows that host.
    kotlin_patched_sources_repository(
        name = "kotlin_native_apple_targets_patch_linux_arm64",
        version = version,
        files = _sources(release, _APPLE_TARGETS_SOURCES),
        patches = [
            Label("//repositories/patches:kotlin_native_apple_targets_on_linux.patch"),
            Label("//repositories/patches:kotlin_native_linux_arm64_host.patch"),
        ],
    )

    # Building the cache of a module with large classes took quadratic time. Its classes go ahead of
    # the compiler jar where caches are built.
    kotlin_patched_sources_repository(
        name = "kotlin_native_cache_class_fields_patch",
        version = version,
        files = _sources(release, _CACHE_CLASS_FIELDS_SOURCES),
        patches = [Label("//repositories/patches:kotlin_native_cache_class_fields_once.patch")],
    )
    return module_ctx.extension_metadata(reproducible = True)

kotlin = module_extension(
    implementation = _kotlin_impl,
    tag_classes = {
        "release": tag_class(
            doc = """Sets the Kotlin version, and the sha256 of the files it downloads, from the root module. Only the
root module may use it, and only once; without it the version of `kotlin/version.bzl` and its checksums
apply.

`compiler_sha256` is the checksum of `kotlin-compiler-<version>.zip`, `macos_aarch64_sha256` and
`linux_x86_64_sha256` those of the `kotlin-native-prebuilt` archives of that host, and `source_sha256`
the checksum of each Kotlin source file that rules_kmp patches, by its path in the Kotlin repository.
The extension fails when `source_sha256` has a path that it does not patch, or lacks one that it does.

LLVM, libffi and the Linux arm64 distribution stay in the extension. A Kotlin release that needs other
Kotlin/Native dependencies, or other patches for the sources above, needs a commit in rules_kmp.""",
            attrs = {
                "version": attr.string(mandatory = True, doc = "The Kotlin version, for example 2.5.0."),
                "compiler_sha256": attr.string(mandatory = True),
                "macos_aarch64_sha256": attr.string(mandatory = True),
                "linux_x86_64_sha256": attr.string(mandatory = True),
                "source_sha256": attr.string_dict(mandatory = True),
            },
        ),
        "linux_arm64": tag_class(
            doc = """Fetches a Linux arm64 build of Kotlin/Native (JetBrains publishes none), released on
github.com/voize-gmbh/kotlin, so that static caches can build on Linux arm64 executors.""",
        ),
    },
)
