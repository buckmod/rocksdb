#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
cleanup() {
    (cd "$work" && ./buck2 kill) >/dev/null 2>&1 || true
    rm -rf "$work"
}
trap cleanup EXIT
mkdir -p "$work/vendor/rocksdb"
tar --exclude=.git --exclude=buck-out --exclude=.buckconfig.local -cf - . |
    tar -xf - -C "$work/vendor/rocksdb"
cp -r buck2 .buckconfig .buckconfig.d compilers.bzl toolchains tests/consumer.cc "$work/"
cd "$work"
cat > MODULE.bzl <<'MODULE'
module(
    "consumer",
    deps = {"dep": local("vendor/rocksdb", package = "buckmod/rocksdb")},
    dev_deps = {"cxx_rules": "buckmod/rules_cpp_toolchain@0.2.1"},
)
MODULE
cat > BUCK <<'BUCK'
[
    cxx_binary(
        name = style,
        srcs = ["consumer.cc"],
        deps = ["dep//:rocksdb"],
        link_style = style,
    )
    for style in ["static_pic", "shared"]
]
BUCK
./buck2 mod resolve
./buck2 mod check
./buck2 mod inspect dep --targets | grep -Fx 'dep//:rocksdb'
./buck2 mod graph > graph
if grep -E 'buckmod/(googletest|gflags)@' graph; then
    echo "Test-only dependencies leaked into the consumer" >&2
    exit 1
fi
./buck2 targets dep//tests: > test-targets
test ! -s test-targets

unset LD_LIBRARY_PATH
if [[ $# == 0 ]]; then set -- clang gcc; fi
previous=
for cc in "$@"; do
    args=(-j "${JOBS:-8}" -c "cxx.compiler=$cc")
    ./buck2 build //:static_pic //:shared "${args[@]}" --keep-going
    for style in static_pic shared; do
        exe=$(./buck2 build "//:$style" "${args[@]}" --show-full-simple-output)
        ldd "$exe" > "$style.ldd"
        db="$work/$cc-$style"
        mkdir "$db"
        "$exe" write "$db"
        if [[ -n $previous ]]; then "$exe" read "$previous"; fi
        previous=$db
        echo "Verified $cc $style"
    done
    for soname in librocksdb.so.11 libbz2.so.1.0 libcrc32c.so.1 liburing.so.2 liblz4.so.1 \
                  libsnappy.so.1 libxxhash.so.0 libz.so.1 libzstd.so.1; do
        resolved=$(awk -v name="$soname" '$1 == name {print $3}' shared.ldd)
        if [[ $resolved != "$work/buck-out/"* ]] || grep -Fq "$soname " static_pic.ldd; then
            echo "Unexpected linkage for $soname" >&2
            cat static_pic.ldd shared.ldd >&2
            exit 1
        fi
    done
done
