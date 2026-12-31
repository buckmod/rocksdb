#!/usr/bin/env bash
set -euo pipefail
src=$1
out=$2
cp -R "$src/." "$out/"
chmod -R u+w "$out"
cd "$out"
sed -e 's/@GIT_TAG@/v11.14.0/g' -e 's/@GIT_MOD@/0/g' \
    -e 's/@[A-Z_]*@//g' util/build_version.cc.in > util/build_version.cc

# RocksDB uses its own frozen XXPH3 for persistent hashes. Only replace
# the separate, standard xxHash implementation.
printf '%s\n' '#define XXH_STATIC_LINKING_ONLY' '#include <xxhash.h>' > util/xxhash.h

# Keep RocksDB's combination algorithm. Google CRC32C handles CPU dispatch.
grep -q '^// The code for crc32c combine' util/crc32c.cc
cat > util/crc32c.cc <<'CPP'
#include "util/crc32c.h"
#include "util/math.h"
#include <array>
#include <crc32c/crc32c.h>
#include <utility>

namespace ROCKSDB_NAMESPACE::crc32c {
std::string IsFastCrc32Supported() {
  return "Google CRC32C runtime dispatch";
}

uint32_t Extend(uint32_t crc, const char* buf, size_t size) {
  return ::crc32c::Extend(crc, reinterpret_cast<const uint8_t*>(buf), size);
}

CPP
sed -n '/^\/\/ The code for crc32c combine/,$p' "$src/util/crc32c.cc" >> util/crc32c.cc
