module(
    "rocksdb",
    version = "11.14.0.1",
    deps = {
        "bzip2": "buckmod/bzip2@1.0.8.1",
        "crc32c": "buckmod/crc32c@1.1.2.1",
        "liburing": "buckmod/liburing@2.16.0.2",
        "lz4": "buckmod/lz4@1.12.0.1",
        "snappy": "buckmod/snappy@1.3.1.1",
        "xxhash": "buckmod/xxhash@0.8.4.1",
        "zlib": "buckmod/zlib@1.4.0.1",
        "zstd": "buckmod/zstd@1.6.0.1",
    },
    dev_deps = {
        "cxx_rules": "buckmod/rules_cpp_toolchain@0.2.1",
        "gflags": "buckmod/gflags@2.3.1.1",
        "googletest": "buckmod/googletest@1.18.0.1",
    },
)
