"""Checks that the version of @kotlin_compiler reaches the toolchains: their compiler_version is the version of that repository."""

load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")
load("//kotlin/private:toolchain.bzl", "KotlinToolchainInfo")

def _toolchain_version_test_impl(ctx):
    env = analysistest.begin(ctx)
    toolchain = analysistest.target_under_test(env)[KotlinToolchainInfo]
    asserts.equals(env, ctx.attr.expected_version, toolchain.compiler_version)
    return analysistest.end(env)

toolchain_version_test = analysistest.make(
    _toolchain_version_test_impl,
    doc = "The compiler_version of the toolchain under test, which is the version of @kotlin_compiler, is `expected_version`.",
    attrs = {"expected_version": attr.string(mandatory = True)},
)
