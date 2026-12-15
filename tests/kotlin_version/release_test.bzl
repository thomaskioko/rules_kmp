"""Tests of the choice of the Kotlin release from the `kotlin.release` tags of the modules."""

load("@bazel_skylib//lib:unittest.bzl", "asserts", "unittest")
load("//kotlin/private:release.bzl", "APPLE_TARGETS_SOURCES", "CACHE_CLASS_FIELDS_SOURCES", "select_release")

_SOURCE_SHA256 = {path: "0" * 64 for path in APPLE_TARGETS_SOURCES + CACHE_CLASS_FIELDS_SOURCES}

def _release(version, source_sha256 = _SOURCE_SHA256):
    return struct(
        version = version,
        compiler_sha256 = "1" * 64,
        macos_aarch64_sha256 = "2" * 64,
        linux_x86_64_sha256 = "3" * 64,
        source_sha256 = source_sha256,
    )

def _module(releases = [], is_root = True, linux_arm64 = False, name = "app"):
    return struct(
        name = name,
        is_root = is_root,
        tags = struct(release = releases, linux_arm64 = [struct()] if linux_arm64 else []),
    )

def _root_tag_sets_the_release_impl(ctx):
    env = unittest.begin(ctx)
    selection = select_release([_module([_release("9.9.9")]), _module(name = "rules_kmp", is_root = False)])
    asserts.equals(env, "9.9.9", selection.release.version)
    asserts.equals(env, None, selection.error)
    return unittest.end(env)

_root_tag_sets_the_release_test = unittest.make(_root_tag_sets_the_release_impl)

def _no_tag_fails_impl(ctx):
    env = unittest.begin(ctx)
    selection = select_release([_module(), _module(name = "rules_kmp", is_root = False)])
    asserts.equals(env, None, selection.release)
    asserts.true(env, "add kotlin.release() to the root MODULE.bazel" in selection.error, selection.error)
    return unittest.end(env)

_no_tag_fails_test = unittest.make(_no_tag_fails_impl)

def _non_root_tag_fails_impl(ctx):
    env = unittest.begin(ctx)
    selection = select_release([_module([_release("9.9.9")]), _module([_release("9.9.8")], is_root = False, name = "library")])
    asserts.equals(env, None, selection.release)
    asserts.true(env, "only the root module may use it, but module 'library' does" in selection.error, selection.error)
    return unittest.end(env)

_non_root_tag_fails_test = unittest.make(_non_root_tag_fails_impl)

def _two_root_tags_fail_impl(ctx):
    env = unittest.begin(ctx)
    selection = select_release([_module([_release("9.9.9"), _release("9.9.8")])])
    asserts.equals(env, None, selection.release)
    asserts.true(env, "is set 2 times in the root module" in selection.error, selection.error)
    return unittest.end(env)

_two_root_tags_fail_test = unittest.make(_two_root_tags_fail_impl)

def _unknown_source_fails_impl(ctx):
    env = unittest.begin(ctx)
    source_sha256 = dict(_SOURCE_SHA256)
    source_sha256["native/utils/Apple.kt"] = "0" * 64
    selection = select_release([_module([_release("9.9.9", source_sha256)])])
    asserts.equals(env, None, selection.release)
    asserts.true(env, "does not patch: [\"native/utils/Apple.kt\"]" in selection.error, selection.error)
    return unittest.end(env)

_unknown_source_fails_test = unittest.make(_unknown_source_fails_impl)

def _missing_source_fails_impl(ctx):
    env = unittest.begin(ctx)
    source_sha256 = dict(_SOURCE_SHA256)
    source_sha256.pop(APPLE_TARGETS_SOURCES[0])
    selection = select_release([_module([_release("9.9.9", source_sha256)])])
    asserts.equals(env, None, selection.release)
    asserts.true(env, "no sha256 value in source_sha256" in selection.error and APPLE_TARGETS_SOURCES[0] in selection.error, selection.error)
    return unittest.end(env)

_missing_source_fails_test = unittest.make(_missing_source_fails_impl)

def _linux_arm64_without_a_build_fails_impl(ctx):
    env = unittest.begin(ctx)
    selection = select_release([_module([_release("9.9.9")], linux_arm64 = True)])
    asserts.equals(env, None, selection.release)
    asserts.true(env, "none exists for Kotlin 9.9.9" in selection.error, selection.error)
    return unittest.end(env)

_linux_arm64_without_a_build_fails_test = unittest.make(_linux_arm64_without_a_build_fails_impl)

def _linux_arm64_with_a_build_passes_impl(ctx):
    env = unittest.begin(ctx)
    selection = select_release([_module([_release("2.4.21")], linux_arm64 = True)])
    asserts.equals(env, "2.4.21", selection.release.version)
    asserts.equals(env, None, selection.error)
    return unittest.end(env)

_linux_arm64_with_a_build_passes_test = unittest.make(_linux_arm64_with_a_build_passes_impl)

def release_test_suite(name):
    unittest.suite(
        name,
        _root_tag_sets_the_release_test,
        _no_tag_fails_test,
        _non_root_tag_fails_test,
        _two_root_tags_fail_test,
        _unknown_source_fails_test,
        _missing_source_fails_test,
        _linux_arm64_without_a_build_fails_test,
        _linux_arm64_with_a_build_passes_test,
    )
