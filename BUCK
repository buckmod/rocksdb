load(":sources.bzl", "LIBRARY", "TEST_SUPPORT")
load("//tests:upstream.bzl", "SUITES")

http_archive(
    name = "source",
    urls = ["https://codeload.github.com/facebook/rocksdb/tar.gz/refs/tags/v11.14.0"],
    sha256 = "a3a87c445afaa04f4ba3b3d748c2034f1d63a70ae21bcd02c072f7b30e79f5ae",
    strip_prefix = "rocksdb-11.14.0",
    type = "tar.gz",
)

genrule(
    name = "tree",
    srcs = ["prepare.sh"],
    cmd = """bash "$SRCDIR/prepare.sh" "$(location :source)" "$OUT" """,
    outs = {
        "headers": ["include"],
        "lib": LIBRARY,
        "support": TEST_SUPPORT,
    } | {"test_" + name: [path] for name, path in SUITES.items()},
    visibility = ["//tests:"],
)

prebuilt_cxx_library(
    name = "headers",
    header_only = True,
    header_dirs = [":tree[headers]"],
)

prebuilt_cxx_library(
    name = "internal",
    header_only = True,
    header_dirs = [":tree"],
    visibility = ["//tests:"],
)

bindings = {
    "bzip2": "bzip2//:bzip2",
    "crc32c": "crc32c//:crc32c",
    "liburing": "liburing//:uring",
    "lz4": "lz4//:lz4",
    "snappy": "snappy//:snappy",
    "xxhash": "xxhash//:xxhash",
    "zlib": "zlib//:zlib",
    "zstd": "zstd//:zstd",
}

[bindable_alias(name = key, actual = value) for key, value in bindings.items()]

cxx_library(
    name = "config",
    exported_preprocessor_flags = [
        "-DOS_LINUX",
        "-DROCKSDB_PLATFORM_POSIX",
        "-DROCKSDB_LIB_IO_POSIX",
        "-DROCKSDB_NO_DYNAMIC_EXTENSION",
        "-DROCKSDB_FALLOCATE_PRESENT",
        "-DROCKSDB_RANGESYNC_PRESENT",
        "-DROCKSDB_MALLOC_USABLE_SIZE",
        "-DROCKSDB_SCHED_GETCPU_PRESENT",
        "-DROCKSDB_AUXV_GETAUXVAL_PRESENT",
        "-DROCKSDB_IOURING_PRESENT",
        "-DSNAPPY",
        "-DZLIB",
        "-DBZIP2",
        "-DLZ4",
        "-DZSTD",
    ],
    exported_deps = [":internal"],
    visibility = ["//tests:"],
)

cxx_library(
    name = "rocksdb",
    srcs = [":tree[lib]"],
    deps = [":config"],
    # GNU ld needs the indirect DSOs on the link line before Buck2 stages them.
    exported_deps = [":headers"] + [":" + name for name in bindings],
    linker_flags = ["-Wl,--as-needed", "-Wl,-rpath,$ORIGIN", "-Wl,-z,defs"],
    exported_linker_flags = ["-pthread", "-ldl"],
    soname = "librocksdb.so.11",
    visibility = ["PUBLIC"],
)
