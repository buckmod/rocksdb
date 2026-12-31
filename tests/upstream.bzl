"""Upstream test executables selected from src.mk."""

SUITES = {
    "blob_file_builder": "db/blob/blob_file_builder_test.cc",
    "blob_file_reader": "db/blob/blob_file_reader_test.cc",
    "block": "table/block_based/block_test.cc",
    "bloom": "util/bloom_test.cc",
    "c_api": "db/c_test.c",
    "cache": "cache/cache_test.cc",
    "coding": "util/coding_test.cc",
    "compaction_iterator": "db/compaction/compaction_iterator_test.cc",
    "compaction_job_stats": "db/compaction/compaction_job_stats_test.cc",
    "compressed_secondary_cache": "cache/compressed_secondary_cache_test.cc",
    "compression": "util/compression_test.cc",
    "crc32c": "util/crc32c_test.cc",
    "data_block_hash_index": "table/block_based/data_block_hash_index_test.cc",
    "db_basic": "db/db_basic_test.cc",
    "db_blob_basic": "db/blob/db_blob_basic_test.cc",
    "db_block_cache": "db/db_block_cache_test.cc",
    "db_bloom_filter": "db/db_bloom_filter_test.cc",
    "db_flush": "db/db_flush_test.cc",
    "db_iter": "db/db_iter_test.cc",
    "db_kv_checksum": "db/db_kv_checksum_test.cc",
    "db_wal": "db/db_wal_test.cc",
    "dbformat": "db/dbformat_test.cc",
    "full_filter_block": "table/block_based/full_filter_block_test.cc",
    "hash": "util/hash_test.cc",
    "heap": "util/heap_test.cc",
    "histogram": "monitoring/histogram_test.cc",
    "log": "db/log_test.cc",
    "lru_cache": "cache/lru_cache_test.cc",
    "memtable_list": "db/memtable_list_test.cc",
    "mock_env": "env/mock_env_test.cc",
    "optimistic_transaction": "utilities/transactions/optimistic_transaction_test.cc",
    "options": "options/options_test.cc",
    "random": "util/random_test.cc",
    "random_access_file_reader": "file/random_access_file_reader_test.cc",
    "range_locking": "utilities/transactions/lock/range/range_locking_test.cc",
    "range_tombstone_fragmenter": "db/range_tombstone_fragmenter_test.cc",
    "slice": "util/slice_test.cc",
    "slice_transform": "util/slice_transform_test.cc",
    "sst_file_reader": "table/sst_file_reader_test.cc",
    "statistics": "monitoring/statistics_test.cc",
    "stringappend": "utilities/merge_operators/string_append/stringappend_test.cc",
    "version_edit": "db/version_edit_test.cc",
    "write_batch": "db/write_batch_test.cc",
    "write_batch_with_index": "utilities/write_batch_with_index/write_batch_with_index_test.cc",
    "write_buffer_manager": "memtable/write_buffer_manager_test.cc",
    "write_controller": "db/write_controller_test.cc",
}

# Partition large parameter matrices across independent DB directories.
_SHARDS = {"block": 8, "db_bloom_filter": 4, "db_kv_checksum": 8, "db_wal": 8}

def register_tests():
    native.genrule(
        name = "compression_source",
        srcs = ["zlib-threshold.patch"],
        cmd = """patch --fuzz=0 -s -o - "$(location //:tree[test_compression])" < "$SRCDIR/zlib-threshold.patch" > "$OUT" """,
        out = "compression_test.cc",
    )
    native.cxx_library(
        name = "support",
        srcs = ["//:tree[support]"],
        exported_preprocessor_flags = ["-DGFLAGS=1"],
        exported_deps = [
            "//:config",
            "//:rocksdb",
            "gflags//:gflags",
            "googletest//:gmock",
        ],
        preferred_linkage = "static",
    )
    for name in SUITES:
        native.cxx_binary(
            name = name + "_bin",
            srcs = [":compression_source" if name == "compression" else "//:tree[test_" + name + "]"],
            deps = ["//:rocksdb", "//:internal"] if name == "c_api" else [":support"],
            link_style = "static_pic",
        )
        count = _SHARDS.get(name, 1)
        for index in range(count):
            native.sh_test(
                name = name if count == 1 else "{}_{}".format(name, index),
                test = "run.sh",
                args = ["$(location :" + name + "_bin)"],
                env = {
                    "GTEST_SHARD_INDEX": str(index),
                    "GTEST_TOTAL_SHARDS": str(count),
                } if count > 1 else {},
            )
