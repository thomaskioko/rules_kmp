"""Picks the Kotlin release of the build from the `kotlin.release` tags of the modules."""

APPLE_TARGETS_SOURCES = [
    "native/utils/src/org/jetbrains/kotlin/konan/target/Apple.kt",
    "native/utils/src/org/jetbrains/kotlin/konan/target/HostManager.kt",
    "native/utils/src/org/jetbrains/kotlin/konan/target/Platform.kt",
]

CACHE_CLASS_FIELDS_SOURCES = [
    "kotlin-native/backend.native/compiler/ir/backend.native/src/org/jetbrains/kotlin/backend/konan/lower/CacheInfoBuilder.kt",
    "kotlin-native/backend.native/compiler/ir/backend.native/src/org/jetbrains/kotlin/backend/konan/serialization/CacheSerializationSupport.kt",
]

LINUX_ARM64_VERSIONS = ["2.4.21"]

def select_release(modules):
    """Returns the release that the root module sets, or the error that stops the build.

    Args:
      modules: the modules that use the kotlin extension, as `module_ctx.modules` has them.

    Returns:
      A struct with `release`, the root module's `kotlin.release` tag, and `error`, a message; only one of them is set.
    """
    root_releases = []
    linux_arm64 = False
    for module in modules:
        if module.tags.linux_arm64:
            linux_arm64 = True
        for release in module.tags.release:
            if not module.is_root:
                return _error("kotlin.release() sets the Kotlin version of the whole build, so only the root module may use it, but module '%s' does." % module.name)
            root_releases.append(release)
    if not root_releases:
        return _error("The root module must set the Kotlin version: add kotlin.release() to the root MODULE.bazel.")
    if len(root_releases) > 1:
        return _error("kotlin.release() is set %d times in the root module; set it once." % len(root_releases))
    release = root_releases[0]
    patched_sources = APPLE_TARGETS_SOURCES + CACHE_CLASS_FIELDS_SOURCES
    unknown_sources = [path for path in release.source_sha256 if path not in patched_sources]
    if unknown_sources:
        return _error("kotlin.release() has sha256 values for sources that rules_kmp does not patch: %s. The sources it patches are: %s." % (unknown_sources, patched_sources))
    missing_sources = [path for path in patched_sources if path not in release.source_sha256]
    if missing_sources:
        return _error("kotlin.release() has no sha256 value in source_sha256 for the sources that rules_kmp patches: %s." % missing_sources)
    if linux_arm64 and release.version not in LINUX_ARM64_VERSIONS:
        return _error("kotlin.linux_arm64() needs a Linux arm64 build of Kotlin/Native, and none exists for Kotlin %s. Builds exist for: %s." % (release.version, LINUX_ARM64_VERSIONS))
    return struct(release = release, error = None)

def _error(message):
    return struct(release = None, error = message)
