#include <rocksdb/convenience.h>
#include <rocksdb/db.h>
#include <rocksdb/table.h>
#include <rocksdb/utilities/transaction_db.h>
#include <rocksdb/version.h>

#include <algorithm>
#include <iostream>
#include <memory>
#include <string>
#include <string_view>

namespace {
using namespace rocksdb;

bool check(const Status& status) {
  if (status.ok()) return true;
  std::cerr << status.ToString() << '\n';
  return false;
}

bool exercise(const std::string& path, CompressionType codec,
              ChecksumType checksum, bool write) {
  Options options;
  options.create_if_missing = write;
  options.error_if_exists = write;
  options.compression = codec;
  BlockBasedTableOptions table;
  table.checksum = checksum;
  options.table_factory.reset(NewBlockBasedTableFactory(table));

  std::unique_ptr<DB> db;
  const std::string payload(2048, 'x');
  if (write) {
    if (!check(DB::Open(options, path, &db))) return false;
    WriteBatch batch;
    for (int i = 0; i < 64; ++i) {
      auto key = std::to_string(i);
      if (!check(batch.Put(key, payload + key))) return false;
    }
    if (!check(db->Write(WriteOptions{}, &batch)) ||
        !check(db->Flush(FlushOptions{})) || !check(db->Close())) return false;
    db.reset();
  }
  if (!check(DB::OpenForReadOnly(options, path, &db)) ||
      !check(db->VerifyChecksum())) return false;
  TablePropertiesCollection tables;
  if (!check(db->GetPropertiesOfAllTables(&tables)) || tables.size() != 1 ||
      tables.begin()->second->data_size >= 64 * payload.size()) return false;
  for (int i = 0; i < 64; ++i) {
    auto key = std::to_string(i);
    std::string value;
    if (!check(db->Get(ReadOptions{}, key, &value)) || value != payload + key)
      return false;
  }
  return check(db->Close());
}
}  // namespace

int main(int argc, char** argv) {
  if (argc != 3 || GetRocksVersionAsString() != "11.14.0") return 1;
  std::unique_ptr<RangeLockManagerHandle> manager(NewRangeLockManager(nullptr));
  if (!manager) return 4;
  const auto& supported = GetSupportedCompressions();
  for (auto codec : {kSnappyCompression, kZlibCompression, kBZip2Compression,
                     kLZ4Compression, kLZ4HCCompression, kZSTD}) {
    if (std::find(supported.begin(), supported.end(), codec) == supported.end())
      return 2;
    for (auto checksum : {kCRC32c, kxxHash, kxxHash64, kXXH3}) {
      std::string path = std::string(argv[2]) + "/" + std::to_string(codec) +
                         "-" + std::to_string(checksum);
      if (!exercise(path, codec, checksum, std::string_view(argv[1]) == "write")) {
        std::cerr << "SST verification failed for " << path << '\n';
        return 3;
      }
    }
  }
}
