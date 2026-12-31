# RocksDB for Buckmod

Build [RocksDB 11.14.0](https://github.com/facebook/rocksdb/tree/v11.14.0)
for Linux with the consuming project's C++20 toolchain. The public target
`rocksdb//:rocksdb` provides the C and C++ APIs. Buck2 downloads the upstream
source archive and verifies its SHA-256 digest.

## Use the library

Add RocksDB from the official Registry in a
[Buck2 C++ Starter](https://github.com/buckmod/buck2-cpp-starter) workspace.

```sh
./buckmod add buckmod/rocksdb@11.14.0.1 --yes
./buck2 mod check
./buck2 mod inspect rocksdb --bindings
```

For a local checkout at `vendor/rocksdb`, use
`./buckmod add buckmod/rocksdb --path vendor/rocksdb --yes` instead.

Include `<rocksdb/db.h>` for C++ or `<rocksdb/c.h>` for C. Both APIs require
the C++ runtime when linking.

```python
cxx_binary(
    name = "store",
    srcs = ["main.cc"],
    deps = ["rocksdb//:rocksdb"],
)
```

Use the same C++ standard library, ABI and assertion settings across the
workspace. The standalone test setup uses Clang with libc++ or GCC with
libstdc++. The project toolchain supplies compiler placeholders for the
liburing configuration step. The port uses RocksDB's POSIX implementation
with liburing support. It leaves the optional Folly coroutine implementation
disabled.

## Dependency selection

The root project can replace each binding with a compatible C++ target.
For example, `--bind buckmod.rocksdb//:zlib=root//vendor:system_zlib`
selects a target that provides the zlib headers and linker flags.
A replacement must implement the same API. A binding changes the provider
while retaining the corresponding feature in RocksDB.

| Binding | Default Registry dependency | Purpose |
| --- | --- | --- |
| `bzip2` | `buckmod/bzip2` | BZip2 blocks |
| `crc32c` | `buckmod/crc32c` | CRC32C with CPU dispatch |
| `liburing` | `buckmod/liburing` | Linux asynchronous I/O |
| `lz4` | `buckmod/lz4` | LZ4 and LZ4HC blocks |
| `snappy` | `buckmod/snappy` | Snappy blocks |
| `xxhash` | `buckmod/xxhash` | Standard xxHash functions |
| `zlib` | `buckmod/zlib` | DEFLATE blocks |
| `zstd` | `buckmod/zstd` | Zstandard blocks |

When distributing shared libraries, place the dependency DSOs beside
`librocksdb.so.11` so its `$ORIGIN` runpath can find them. The executable
also needs a loader path to that directory.

RocksDB stores hashes in persistent data structures. Its 64-bit hash uses
a frozen preview of XXH3 called XXPH3. [Source preparation](prepare.sh)
keeps this code and redirects the separate standard xxHash calls to the
Registry library. Google CRC32C implements incremental updates. RocksDB's
own code still combines checksums of independent buffers and masks stored
values.

## Run the tests

Install DotSlash, Python 3, GNU patch, binutils, LLD and the selected
compilers under `/usr`. The Clang setup needs libc++ and libc++abi.
GoogleTest and gflags are development dependencies. The test targets are
registered only when this checkout is the workspace root.

```sh
./buck2 mod check
for cc in clang gcc; do
    args=(-c cxx.compiler="$cc" -j 6 --keep-going)
    ./buck2 build '//:rocksdb[static-pic]' '//:rocksdb[shared]' "${args[@]}"
    ./buck2 test //tests: "${args[@]}" -- --timeout 1800
done
tests/consumer.sh clang gcc
```

[The selected upstream tests](tests/upstream.bzl) cover the C API, database
operations, WAL recovery, block formats, compression, checksums, caches,
iterators, compaction, optimistic transactions and range locking.
Each executable gets a private `TEST_TMPDIR`. The larger parameterized suites use GoogleTest shards.
For a short check, run `./buck2 test //tests:hash //tests:crc32c //tests:c_api`.

The upstream compression wrapper test expects the top-level index to be
rejected for insufficient compression. With zlib 1.4 a 24-byte index can
compress to exactly 21 bytes, which meets the default 7/8 threshold.
[A test fixture adjustment](tests/zlib-threshold.patch) requires a 3/4
ratio in this zlib case. This preserves the upstream checks of accepted,
rejected and bypassed blocks. The production compression policy is unchanged.

[The consumer test](tests/consumer.sh) creates an isolated project, builds
both static PIC and shared variants, and checks the paths selected by the
dynamic loader. It writes SSTs with six compression modes and four checksum
types, reopens them and verifies the stored values and checksums. Each
subsequent variant also reads its predecessor's database. Pass a single
compiler name to exercise just one toolchain.

## Update the port

Pin the new archive in `BUCK`, update the build metadata in `prepare.sh`
and review the source groups in the release's `src.mk`. Regenerate them with

```sh
src=$(./buck2 build //:source --show-full-simple-output)
python3 tools/sources.py "$src" > sources.bzl
```

Review the CRC32C combination code, the XXPH3 boundary and the compression
fixture against the new release. Update the SONAME and consumer checks when
the ABI changes. Set the four-part package version in `MODULE.bzl` and run
`./buckmod sync` before verifying the new lock and running the tests.
