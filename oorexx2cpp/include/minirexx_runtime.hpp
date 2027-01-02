#ifndef MINIREXX_RUNTIME_HPP
#define MINIREXX_RUNTIME_HPP
// Tiny standalone execution support for the intentionally restricted rx2cpp proof.
// Copyright (c) 2026. SPDX-License-Identifier: MIT
// NOT the ooRexx runtime, nor an implementation of the complete Rexx semantics.
#include <pthread.h>
#include <cstdio>
#include <unistd.h>
#include <boost/multiprecision/cpp_int.hpp>
#include <algorithm>
#include <array>
#include <thread>
#include <cctype>
#include <cerrno>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <iomanip>
#include <sstream>
#include <cstdint>
#include <string_view>
#include <iostream>
#include <functional>
#include <limits>
#include <memory>
#include <optional>
#include <atomic>
#include <mutex>
#include <stdexcept>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <utility>
#include <vector>
#include <deque>
#include <random>

namespace rx {
// s == "literal" without strlen at run time: the literal's length is known, so a different length is one comparison
// (selector and built-in name tests run on every message and every built-in call).
template <std::size_t N> inline bool eqLit(const std::string &s, const char (&lit)[N]) {
    return s.size() == N - 1 && std::memcmp(s.data(), lit, N - 1) == 0;
}
// Does upper-casing s (std::toupper, byte by byte) need to look at it at all? Not when it has no lower-case ASCII
// letter and no byte >= 128 (the only bytes a locale might map): the names the generated code passes are upper case.
inline bool mayNeedUpper(const std::string &s) {
    for (const unsigned char c : s) if ((c >= 'a' && c <= 'z') || c >= 128) return true;
    return false;
}
// The interpreter implements operators as messages to the LEFT operand.
// All ooRexx instances inherit .Object's comparison methods. The native
// prototype mirrors its identity-based defaults here, while keeping each
// operator an independently overridable virtual message. The prototype
// does not yet compile ::class or method declarations.
struct ObjectDispatch;
struct StemObject;
struct EnvObject;
struct NativeRefBase;
// ooRexx strings are immutable objects passed by reference. RxStr gives Value the same cost model: a string longer
// than the inline limit lives in one shared buffer, so copying a Value (BIF argument, assignment, PARSE source,
// message argument) copies a pointer, not the bytes. A writer that finds the buffer shared takes its own copy first.
// Short strings stay inline (no allocation), as std::string's small-string storage did before.
// Interpreter memory pressure. Compiled strings live outside the interpreter's heap, so a compiled loop that churns
// large strings would never let the interpreter collect garbage (weak references, UNINIT): each string above the
// inline limit is counted, and every pressureLimit bytes the interpreter is asked to collect (see the object bridge).
// A collection marks and sweeps everything alive, so the limit grows with the process (its memory now, over what it had
// at the first count), as the interpreter's own heap does: the collections stay a fixed share of the work. With a fixed
// 8 MB, a program appending to a 4 MB string collected at every second append (the compiler itself: 9 of 10 minutes).
inline void (*&collectHook())() { static void (*hook)() = nullptr; return hook; }
inline std::size_t residentBytes() {   // (0: not known)
#if defined(__linux__)
    std::size_t total = 0, resident = 0;
    if (std::FILE *f = std::fopen("/proc/self/statm", "r")) {
        if (std::fscanf(f, "%zu %zu", &total, &resident) != 2) resident = 0;
        std::fclose(f);
    }
    return resident * static_cast<std::size_t>(sysconf(_SC_PAGESIZE));
#else
    return 0;
#endif
}
inline void notePressure(std::size_t bytes) {
    static constexpr std::size_t leastLimit = std::size_t(8) << 20;
    static thread_local std::size_t pending = 0, pressureLimit = leastLimit, atStart = 0;
    if (!collectHook()) return;
    if (atStart == 0) atStart = residentBytes() + 1;
    pending += bytes;
    if (pending < pressureLimit) return;
    pending = 0;
    collectHook()();
    const std::size_t now = residentBytes();
    pressureLimit = leastLimit + (now > atStart ? now - atStart : 0);
}
// The numeric form of a string, kept with it as RexxString keeps its NumberString (RexxString::numberString): parsed
// once, then every arithmetic operation, comparison and whole-number conversion on the same value (a variable, an array
// item, a copy of either) uses it instead of reading the characters again. Only short plain numbers are kept (what
// rx_rexx_number.hpp's smallDecimal / smallInteger accept: at most 20 characters, at most 18 significant digits, no
// blanks or exponent); any other string is marked as not one. Arithmetic results are classified when they are made
// (Value::number), so a result stored in a variable or a collection already carries it.
// meta: 0 not known yet; else bit 0 known, bit 1 a short plain decimal (coef, exponent), bit 2 a plain whole number as
// smallInteger reads it (value coef), bits 8..15 the exponent + 128. Atomic so a string shared between threads (a
// constant, a value in a shared object) can be classified by either: coef is written before meta (release).
// The other direction, as NumberString makes its string only when asked (NumberString::stringValue): an arithmetic
// result is made as its numeric form only (pending, bit 3) and its characters are written the first time anything reads
// them (str(), and everything built on it). Only results whose characters the parse above gives back exactly: fixed
// notation, exponent <= 0 (a whole number's trailing zeros are digits of coef), at most 18 digits and 20 characters.
// Bit 4: another thread is writing the characters.
struct NumCache {
    static constexpr std::uint32_t known = 1, decimal = 2, integer = 4, pending = 8, busy = 16;
    static constexpr std::uint32_t notNumber = 32;   // the characters are no Rexx number at all (tryParseRexxDecimal)
    // a whole number whose characters are exactly coef's digits (as arithmetic writes them: no leading zero, no sign
    // but '-', not -0): copying the number is copying the characters
    static constexpr std::uint32_t canonical = 64;
    std::atomic<std::int64_t> coef{0};
    std::atomic<std::uint32_t> meta{0};
    NumCache() = default;
    NumCache(const NumCache &o) noexcept { copyFrom(o); }
    NumCache &operator=(const NumCache &o) noexcept { if (this != &o) copyFrom(o); return *this; }
    void copyFrom(const NumCache &o) noexcept {
        const std::uint32_t m = o.meta.load(std::memory_order_acquire);
        coef.store(o.coef.load(std::memory_order_relaxed), std::memory_order_relaxed);
        meta.store(m, std::memory_order_relaxed);
    }
    void reset() noexcept { meta.store(0, std::memory_order_relaxed); }
};
// A string of compiled code: its characters and their numeric form (NumCache). Up to 22 characters are kept in the
// object itself; a longer string lives in one shared, reference-counted buffer, so copying a Value (an argument, an
// assignment, a PARSE source) copies a pointer, never the characters. A writer that finds the buffer shared takes its
// own copy first. 24 bytes of characters / buffer pointer and the 16-byte numeric form: a copy is a few word moves
// (the 32-byte std::string this replaced had to be constructed on every copy). Readers get a std::string_view (view(),
// or the implicit conversion); str() makes a std::string (a copy) for an interface that needs one.
class RxStr {
    struct Block { std::atomic<long> refs{1}; std::string s; };
    static constexpr unsigned char heapTag = 0xFF;
    static constexpr std::size_t inlineCap = 22;    // characters kept in place (a NUL after them)
    // in_[23]: the inline length (0..22), or heapTag (the first 8 bytes hold the buffer's address). mutable: a pending
    // number's characters are written into a const string when first read (materialize).
    alignas(8) mutable char in_[24];
    bool onHeap() const { return static_cast<unsigned char>(in_[23]) == heapTag; }
    Block *block() const { Block *b; std::memcpy(&b, in_, sizeof b); return b; }
    void release() noexcept {
        if (onHeap()) { Block *b = block(); if (b->refs.fetch_sub(1, std::memory_order_acq_rel) == 1) delete b; }
    }
    void setEmpty() noexcept { in_[0] = 0; in_[23] = 0; }
    void setInline(const char *p, std::size_t n) noexcept { std::memcpy(in_, p, n); in_[n] = 0; in_[23] = static_cast<char>(n); }
    void setHeap(std::string &&s) {
        notePressure(s.capacity());
        Block *b = new Block; b->s = std::move(s);
        std::memcpy(in_, &b, sizeof b); in_[23] = static_cast<char>(heapTag);
    }
    void put(std::string &&v) {   // (empty before: released by the caller)
        if (v.size() <= inlineCap) setInline(v.data(), v.size()); else setHeap(std::move(v));
    }
    void putCopy(const char *p, std::size_t n) {
        if (n <= inlineCap) setInline(p, n); else setHeap(std::string(p, n));
    }
    // (the characters as they are now; a pending number has none until materialize writes them)
    std::string_view raw() const noexcept {
        if (onHeap()) return std::string_view(block()->s);
        return std::string_view(in_, static_cast<unsigned char>(in_[23]));
    }
    void copyChars(const RxStr &o) noexcept {   // (empty before)
        std::memcpy(in_, o.in_, sizeof in_);
        if (onHeap()) block()->refs.fetch_add(1, std::memory_order_relaxed);
    }
public:
    static constexpr std::size_t inlineLimit = inlineCap;
    using size_type = std::string::size_type;
    static constexpr size_type npos = std::string::npos;
    RxStr() noexcept { setEmpty(); }
    ~RxStr() { release(); }
    // A pending number is copied as its numeric form (its characters may be being written by another thread).
    RxStr(const RxStr &o) noexcept { setEmpty(); copyFrom(o); }
    RxStr &operator=(const RxStr &o) noexcept { if (this != &o) { release(); setEmpty(); copyFrom(o); } return *this; }
    // A moved-from string is empty: its numeric form goes with the characters.
    RxStr(RxStr &&o) noexcept : num_(o.num_) { std::memcpy(in_, o.in_, sizeof in_); o.setEmpty(); o.num_.reset(); }
    RxStr &operator=(RxStr &&o) noexcept {
        if (this != &o) {
            release();
            std::memcpy(in_, o.in_, sizeof in_); o.setEmpty();
            num_ = o.num_; o.num_.reset();
        }
        return *this;
    }
    RxStr(const std::string &v) { setEmpty(); putCopy(v.data(), v.size()); }
    RxStr(std::string &&v) { setEmpty(); put(std::move(v)); }
    RxStr(const char *v) { setEmpty(); putCopy(v, std::strlen(v)); }
    explicit RxStr(std::string_view v) { setEmpty(); putCopy(v.data(), v.size()); }
    RxStr &operator=(const std::string &v) { release(); setEmpty(); num_.reset(); putCopy(v.data(), v.size()); return *this; }
    RxStr &operator=(std::string &&v) { release(); setEmpty(); num_.reset(); put(std::move(v)); return *this; }
    RxStr &operator=(const char *v) { release(); setEmpty(); num_.reset(); putCopy(v, std::strlen(v)); return *this; }
    // The characters (a pending number's written first).
    __attribute__((always_inline)) std::string_view view() const {
        if (__builtin_expect(num_.meta.load(std::memory_order_acquire) & NumCache::pending, 0)) materialize();
        return raw();
    }
    operator std::string_view() const { return view(); }
    std::string str() const { const std::string_view v = view(); return std::string(v.data(), v.size()); }
    // The characters as a const std::string& for an interface that takes one: a long string's shared buffer is one (no
    // copy); a short one is copied into scratch, which must outlive the reference.
    const std::string &stringRef(std::string &scratch) const {
        const std::string_view v = view();
        if (onHeap()) return block()->s;
        scratch.assign(v.data(), v.size());
        return scratch;
    }
    __attribute__((always_inline)) void setPendingNumber(std::int64_t coef, std::uint32_t meta) {   // meta: the classification, exponent included
        release(); setEmpty();
        if (meta & NumCache::integer) meta |= NumCache::canonical;   // (written as plainNumber writes it)
        num_.coef.store(coef, std::memory_order_relaxed);
        num_.meta.store(meta | NumCache::pending, std::memory_order_release);
    }
    // The characters of a short plain number: digits of |coef|, a '.' before the last -exp of them (exp <= 0).
    static std::string plainNumber(std::int64_t coef, int exp) {
        char out[48]; const int k = plainNumberChars(coef, exp, out);
        return std::string(out, static_cast<std::size_t>(k));
    }
    static int plainNumberChars(std::int64_t coef, int exp, char *out) {
        char d[24]; int n = 0;
        std::uint64_t u = coef < 0 ? 0 - static_cast<std::uint64_t>(coef) : static_cast<std::uint64_t>(coef);
        do { d[n++] = static_cast<char>('0' + u % 10); u /= 10; } while (u);
        int k = 0;
        if (coef < 0) out[k++] = '-';
        const int point = n + exp;   // digits before the '.'
        if (exp == 0) { while (n) out[k++] = d[--n]; }
        else if (point <= 0) { out[k++] = '0'; out[k++] = '.'; for (int i = 0; i < -point; ++i) out[k++] = '0'; while (n) out[k++] = d[--n]; }
        else { for (int i = 0; i < point; ++i) out[k++] = d[--n]; out[k++] = '.'; while (n) out[k++] = d[--n]; }
        return k;
    }
    // The numeric form (rx_rexx_number.hpp numMeta fills it); const: it is a cache of the characters.
    NumCache &numCache() const { return num_; }
    // Write access: the characters as a std::string, unshared, then put back (the numeric form is dropped).
    template <typename F> RxStr &edit(F &&f) {
        const std::string_view v = view();
        // (a buffer nobody else holds is changed where it is: appending to a long string copies nothing)
        if (onHeap() && block()->refs.load(std::memory_order_acquire) == 1) {
            num_.reset(); f(block()->s);
            if (block()->s.size() <= inlineCap) { std::string s = std::move(block()->s); release(); setEmpty(); put(std::move(s)); }
            return *this;
        }
        std::string s(v.data(), v.size());
        f(s);
        release(); setEmpty(); num_.reset(); put(std::move(s));
        return *this;
    }
    bool sameBuffer(const RxStr &o) const { return onHeap() && o.onHeap() && block() == o.block(); }
    bool shared() const { return onHeap() && block()->refs.load(std::memory_order_relaxed) > 1; }
    size_type size() const { return view().size(); }
    size_type length() const { return view().size(); }
    bool empty() const { return view().empty(); }
    const char *data() const { return view().data(); }
    // (NUL-terminated: an inline string keeps a NUL after its characters, a buffer is a std::string)
    const char *c_str() const { (void)view(); return onHeap() ? block()->s.c_str() : in_; }
    char operator[](size_type i) const { return view()[i]; }
    char front() const { return view().front(); }
    char back() const { return view().back(); }
    std::string_view::const_iterator begin() const { return view().begin(); }
    std::string_view::const_iterator end() const { return view().end(); }
    std::string substr(size_type pos = 0, size_type n = npos) const {
        const std::string_view v = view();
        if (pos > v.size()) throw std::out_of_range("RxStr::substr");
        const std::string_view s = v.substr(pos, n);
        return std::string(s.data(), s.size());
    }
    template <class... A> size_type find(A &&...a) const { return view().find(std::forward<A>(a)...); }
    template <class... A> size_type rfind(A &&...a) const { return view().rfind(std::forward<A>(a)...); }
    template <class... A> size_type find_first_of(A &&...a) const { return view().find_first_of(std::forward<A>(a)...); }
    template <class... A> size_type find_last_of(A &&...a) const { return view().find_last_of(std::forward<A>(a)...); }
    template <class... A> size_type find_first_not_of(A &&...a) const { return view().find_first_not_of(std::forward<A>(a)...); }
    template <class... A> size_type find_last_not_of(A &&...a) const { return view().find_last_not_of(std::forward<A>(a)...); }
    template <class... A> int compare(A &&...a) const { return view().compare(std::forward<A>(a)...); }
    template <class... A> RxStr &assign(A &&...a) { std::string t; t.assign(std::forward<A>(a)...); return *this = std::move(t); }
    template <class... A> RxStr &append(A &&...a) { return edit([&](std::string &s) { s.append(std::forward<A>(a)...); }); }
    template <class... A> RxStr &insert(A &&...a) { return edit([&](std::string &s) { s.insert(std::forward<A>(a)...); }); }
    RxStr &operator+=(std::string_view t) { return edit([&](std::string &s) { s.append(t.data(), t.size()); }); }
    RxStr &operator+=(char c) { return edit([&](std::string &s) { s.push_back(c); }); }
    void push_back(char c) { *this += c; }
    void clear() { release(); setEmpty(); num_.reset(); }
    void reserve(size_type) {}
    void resize(size_type n, char c = '\0') { edit([&](std::string &s) { s.resize(n, c); }); }
private:
    void copyFrom(const RxStr &o) noexcept {   // (empty before)
        const std::uint32_t m = o.num_.meta.load(std::memory_order_acquire);
        if (m & NumCache::pending) {
            num_.coef.store(o.num_.coef.load(std::memory_order_relaxed), std::memory_order_relaxed);
            num_.meta.store(m & ~NumCache::busy, std::memory_order_relaxed);
            // (written by now after all: its characters are there to copy, the pending bit stays off)
            if (o.num_.meta.load(std::memory_order_acquire) & NumCache::pending) return;
        }
        copyChars(o);
        num_.copyFrom(o.num_);
    }
    // Writes a pending number's characters (once; a second thread waits for the first). A short number: inline.
    __attribute__((noinline, cold)) void materialize() const {
        std::uint32_t m = num_.meta.load(std::memory_order_acquire);
        while (m & NumCache::pending) {
            if (!(m & NumCache::busy) &&
                num_.meta.compare_exchange_weak(m, m | NumCache::busy, std::memory_order_acquire)) {
                char out[48];
                const int k = plainNumberChars(num_.coef.load(std::memory_order_relaxed), static_cast<int>((m >> 8) & 0xff) - 128, out);
                RxStr *self = const_cast<RxStr *>(this);
                self->putCopy(out, static_cast<std::size_t>(k));
                num_.meta.store(m & ~(NumCache::pending | NumCache::busy), std::memory_order_release);
                return;
            }
            m = num_.meta.load(std::memory_order_acquire);
        }
    }
    mutable NumCache num_;
};
// Classifies a string's numeric form now (rx_rexx_number.hpp): used for arithmetic results.
inline std::uint32_t numClassify(const RxStr &s);
inline bool operator==(const RxStr &a, const RxStr &b) {
    const std::string_view x = a.view(), y = b.view();
    return x.size() == y.size() && (x.data() == y.data() || x == y);
}
inline bool operator==(const RxStr &a, const std::string &b) { return a.view() == std::string_view(b); }
inline bool operator==(const std::string &a, const RxStr &b) { return std::string_view(a) == b.view(); }
inline bool operator==(const RxStr &a, const char *b) { return a.view() == std::string_view(b); }
inline bool operator!=(const RxStr &a, const RxStr &b) { return !(a == b); }
inline bool operator!=(const RxStr &a, const std::string &b) { return a.view() != std::string_view(b); }
inline bool operator!=(const std::string &a, const RxStr &b) { return std::string_view(a) != b.view(); }
inline bool operator!=(const RxStr &a, const char *b) { return a.view() != std::string_view(b); }
inline bool operator<(const RxStr &a, const RxStr &b) { return a.view() < b.view(); }
inline bool operator>(const RxStr &a, const RxStr &b) { return a.view() > b.view(); }
inline bool operator<=(const RxStr &a, const RxStr &b) { return a.view() <= b.view(); }
inline bool operator>=(const RxStr &a, const RxStr &b) { return a.view() >= b.view(); }
inline std::string operator+(const RxStr &a, const std::string &b) { std::string r = a.str(); r += b; return r; }
inline std::string operator+(const std::string &a, const RxStr &b) { std::string r = a; r += b.view(); return r; }
inline std::string operator+(const RxStr &a, const char *b) { std::string r = a.str(); r += b; return r; }
inline std::string operator+(const char *a, const RxStr &b) { std::string r = a; r += b.view(); return r; }
inline std::string operator+(const RxStr &a, char b) { std::string r = a.str(); r += b; return r; }
inline std::string operator+(const RxStr &a, const RxStr &b) { std::string r = a.str(); r += b.view(); return r; }
inline std::ostream &operator<<(std::ostream &o, const RxStr &a) { return o << a.view(); }
struct Value {
    RxStr bytes;
    std::shared_ptr<ObjectDispatch> object;
    explicit Value(std::string v) : bytes(std::move(v)) {}
    explicit Value(std::string_view v) : bytes(v) {}
    // A pending number (rx_rexx_number.hpp pendingNumber): no characters yet.
    struct PendingTag {};
    Value(PendingTag, std::int64_t coef, std::uint32_t meta) { bytes.setPendingNumber(coef, meta); }
    explicit Value(std::shared_ptr<ObjectDispatch> target) : object(std::move(target)) {
        if (!object) throw std::invalid_argument("null ooRexx object");
    }
    static Value string(const std::string &s) { return Value(s); }
    // (a temporary - substr, to_string, a concatenation - moves into the value instead of being copied)
    static Value string(std::string &&s) { return Value(std::move(s)); }
    static Value string(const char *s) { return Value(std::string(s)); }
    static Value string(std::string_view s) { return Value(std::string(s)); }
    static Value number(const std::string &s) { Value v(s); numClassify(v.bytes); return v; }
    static Value number(std::string &&s) { Value v(std::move(s)); numClassify(v.bytes); return v; }
    static Value fromObject(std::shared_ptr<ObjectDispatch> target) {
        return Value(std::move(target));
    }
    bool isObject() const { return static_cast<bool>(object); }
    Value(const Value &) = default;
    Value(Value &&) noexcept = default;
    Value &operator=(const Value &) = default;
    Value &operator=(Value &&o) noexcept {
        if (this != &o) { bytes = std::move(o.bytes); if (object || o.object) object = std::move(o.object); }
        return *this;
    }
};
// No result is different from returning .nil or any other object.
using MessageResult = std::optional<Value>;
// Thrown when an object has no such method (ooRexx error 97.1); any other failure keeps its own type.
struct NoMethod : std::runtime_error {
    using std::runtime_error::runtime_error;
    std::shared_ptr<ObjectDispatch> conditionObject;   // the interpreter's condition object, when it raised the error (97.1)
    std::vector<Value> substitutions;                  // its ADDITIONAL values
};
// The key a compiled class's dispatch switches on (RxHybridCppEmitter dispatch): the name's length, first character and
// fourth (or last) character. Names of one class rarely share it; one comparison then confirms the name.
inline std::uint32_t selectorKey(const std::string &s) {
    const std::size_t n = s.size();
    if (n == 0) return 0;
    return static_cast<std::uint32_t>(n & 0xFFFF) | static_cast<std::uint32_t>(static_cast<unsigned char>(s[0])) << 16 |
           static_cast<std::uint32_t>(static_cast<unsigned char>(s[n >= 4 ? 3 : n - 1])) << 24;
}
struct ObjectDispatch {
    virtual MessageResult sendMessage(const std::string &selector,
                                      const std::vector<Value> &args) {
        if (args.size() == 1 &&
            (rx::eqLit(selector, "=") || rx::eqLit(selector, "\\=") || rx::eqLit(selector, "==") || rx::eqLit(selector, "\\==") ||
             rx::eqLit(selector, "<>") || rx::eqLit(selector, "><") || rx::eqLit(selector, "<") || rx::eqLit(selector, ">") ||
             rx::eqLit(selector, "<=") || rx::eqLit(selector, ">=")))
            return sendBinary(selector, args.front());
        throw NoMethod("unhandled object message: " + selector);
    }
    virtual ~ObjectDispatch() = default;
    // Cycle collection (the native library's collector, native_package_template.cpp.in collectCycles): the values a
    // container holds, and dropping them all (a container found unreachable: its references are what keep a cycle).
    virtual void gcValues(const std::function<void(const Value &)> &) const {}
    virtual void gcClear() {}
    // Whether the collector follows this object's values (a native container or a compiled object's reference), and,
    // for a compiled object's reference (NativeInstanceRef), its instance state: answered without a dynamic_cast.
    virtual bool gcFollowed() const { return false; }
    virtual void *gcRefState() const { return nullptr; }
    // The collector's bookkeeping: the number of the collection that last met this object, and its node there.
    mutable std::uint64_t gcMark = 0;
    mutable std::uint32_t gcIndex = 0;
    // True when the object has no MAKESTRING method (a Stem): its string value comes from STRING, with NOSTRING.
    virtual bool noMakeString() const { return false; }
    // True for an object of a class that is not built in (RexxInternalObject::isBaseClass false): its string value is
    // asked for with REQUEST('STRING'), which the class may override, then STRING (RexxInternalObject::requestString).
    virtual bool requestsString() const { return false; }
    // RexxInternalObject::isBaseClass false: an object of a class that is not built in. Compiled class instances, which
    // answer MAKESTRING directly, say so here (requestString's STRING answer check, r13624).
    virtual bool notBaseClass() const { return requestsString(); }
    // How requestString asks an instance of a compiled class (RexxObject::requestRexx: MAKESTRING only when the object has
    // it, so UNKNOWN never answers it): by MAKESTRING or REQUEST as the other answers here say, by REQUEST('STRING'), or
    // by STRING at once (neither REQUEST nor MAKESTRING defined).
    enum class StringBy { Rules, Request, String };
    virtual StringBy stringBy() const { return StringBy::Rules; }
    virtual bool isNilObject() const { return false; }
    // The compiled stem object behind this (rx_compound_symbols.hpp), without a dynamic_cast.
    virtual StemObject *asStem() { return nullptr; }
    // The interpreter object (EnvObject) or the reference to a native object (NativeRefBase) behind this
    // (rx_object_bridge.hpp), without a dynamic_cast: rx::envOf / rx::nativeRefOf.
    virtual EnvObject *asEnv() { return nullptr; }
    virtual NativeRefBase *asNativeRef() { return nullptr; }
    // receiver[index] and receiver[index] = value with one index, done without the message when the object answers them
    // itself exactly as its [] / []= methods would (a native Array): false = send the message. indexAt sets slot to
    // the item, or to nullptr for .nil; indexPut takes the value only when it returns true.
    virtual bool indexAt(const Value &, const Value *&) { return false; }
    virtual bool indexPut(Value &, const Value &) { return false; }
    // .Object defines =, ==, \=, \==, <>, >< using object identity.
    // Each is a distinct overridable method, not a synthesized negation.
    // More specialised classes (e.g. .String) provide their own comparators.
    virtual Value sendBinary(const std::string &selector, const Value &rhs) {
        const bool same = rhs.isObject() && rhs.object.get() == this;
        if (rx::eqLit(selector, "=") || rx::eqLit(selector, "==")) return Value::string(same ? "1" : "0");
        if (rx::eqLit(selector, "\\=") || rx::eqLit(selector, "\\==") || rx::eqLit(selector, "<>") || rx::eqLit(selector, "><"))
            return Value::string(same ? "0" : "1");
        throw std::runtime_error("unhandled binary operator message: " + selector);
    }
    virtual Value sendUnary(const std::string &selector) {
        throw std::runtime_error("unhandled unary operator message: " + selector);
    }
    virtual std::string display() const {
        throw std::runtime_error("object has no display conversion");
    }
};
inline EnvObject *envOf(ObjectDispatch *o) { return o ? o->asEnv() : nullptr; }
inline NativeRefBase *nativeRefOf(ObjectDispatch *o) { return o ? o->asNativeRef() : nullptr; }
// ooRexx .NIL is one live singleton object, not a C++ null result.
// Unimplemented .Object messages must reject rather than approximate.
// With a host interpreter (library mode) any other .NIL message goes to the interpreter's own .NIL (CLASS, ISNIL, ...).
using NilMessageFallback = MessageResult (*)(const std::string &, const std::vector<Value> &);
inline NilMessageFallback &nilMessageFallback() { static NilMessageFallback f = nullptr; return f; }
struct NilObject final : ObjectDispatch {
    std::string display() const override { return "The NIL object"; }
    bool isNilObject() const override { return true; }
    MessageResult sendMessage(const std::string &selector,
                              const std::vector<Value> &args) override {
        std::string canonical = selector;
        std::transform(canonical.begin(), canonical.end(), canonical.begin(),
                       [](unsigned char c) { return static_cast<char>(std::toupper(c)); });
        if (rx::eqLit(canonical, "STRING") && args.empty()) return Value::string(display());
        // .nil is an instance of .Object: Object's ISNIL (RexxObject::isNilRexx: this == TheNilObject)
        if (rx::eqLit(canonical, "ISNIL") && args.empty()) return Value::string("1");
        if (nilMessageFallback()) return nilMessageFallback()(canonical, args);
        return ObjectDispatch::sendMessage(canonical, args);
    }
    // Object's concatenation operators (||, blank, abuttal) use the string value.
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        if (rx::eqLit(selector, "||") || rx::eqLit(selector, "") || rx::eqLit(selector, " ")) {
            const std::string right = rhs.isObject() ? rhs.object->display() : rhs.bytes.str();
            return Value::string(display() + (rx::eqLit(selector, " ") ? " " : "") + right);
        }
        // Object's comparisons are identity (RexxObject::equal / strictEqual / notEqual): .nil is equal only to .nil
        // itself (this singleton, or the interpreter's .NIL wrapped: isNilObject); a string or any other object is not
        const bool positive = rx::eqLit(selector, "==") || rx::eqLit(selector, "=");
        if (positive || rx::eqLit(selector, "\\==") || rx::eqLit(selector, "\\=") || rx::eqLit(selector, "<>") || rx::eqLit(selector, "><")) {
            const bool same = rhs.isObject() && rhs.object->isNilObject();
            return Value::string(same == positive ? "1" : "0");
        }
        return ObjectDispatch::sendBinary(selector, rhs);
    }
};
// A method or routine that ends without a result (bare RETURN, end of the code, FORWARD to a method that returned
// nothing) returns noResult(): the flag tells the entry point to hand the interpreter no result, as interpreted
// (RESULT dropped; an expression using it raises the interpreter's own error). Read and cleared right after the call.
inline bool &noResultPending();   // (in the thread's ThreadState, below)
inline Value noResult();
inline Value nil() {
    static const std::shared_ptr<ObjectDispatch> singleton = std::make_shared<NilObject>();
    return Value::fromObject(singleton);
}
inline Value noResult() { noResultPending() = true; return Value::string(std::string()); }
// Per-activation state of the built-ins, as RexxActivation keeps it.
//   Stream table (LINEIN, CHAROUT, STREAM, ...): qualified name -> stream object. Every method activation has its own,
//   made on first use; internal routines and compiled package routines called from compiled code share their caller's.
//   A routine called by the interpreter starts one of its own (the interpreted caller's is not reachable from here).
//   RANDOM seed: every method and routine activation has its own (internal routines use their caller's), started from
//   the thread's seed source as Activity::getRandomSeed does.
struct MethodTraps;
// NOTREADY raised by a stream built-in in an activation that traps it (SIGNAL ON NOTREADY / ANY): the interpreter's
// condition object (an EnvObject) travels to the trap.
// (Also NOSTRING / LOSTDIGITS under SIGNAL ON ANY: name says which.)
struct NotReadyCondition : std::runtime_error {
    std::shared_ptr<ObjectDispatch> conditionObject;
    std::string name;
    explicit NotReadyCondition(std::shared_ptr<ObjectDispatch> o, std::string n = "NOTREADY")
        : std::runtime_error(n), conditionObject(std::move(o)), name(std::move(n)) {}
};
// A message send to an interpreter object while the running compiled activation traps conditions the interpreter
// raises (see rx_object_bridge.hpp trappedSend); nullopt: send it the ordinary way.
inline void (*&noMethodHook())(void *, const std::string &, const std::vector<Value> &, const std::string &) {
    static void (*hook)(void *, const std::string &, const std::vector<Value> &, const std::string &) = nullptr; return hook;
}
inline std::optional<std::optional<Value>> (*&trappedSendHook())(void *, const std::string &, const std::vector<Value> &) {
    static std::optional<std::optional<Value>> (*hook)(void *, const std::string &, const std::vector<Value> &) = nullptr;
    return hook;
}
// How compiled code is about to call a compiled package routine (SUBROUTINE / FUNCTION), for its PARSE SOURCE.
// A thread's activation state in one thread-local object: one lookup (a call into the TLS resolver, in a shared library)
// where an activation saves and sets several of them.
struct ActivationScope;
struct CodeFrame;
struct ThreadState {
    CodeFrame *frames = nullptr;   // the running compiled code, innermost first (tracebacks)
    std::string pendingCallType;
    std::string trace = "N", address = "sh", alternate = "sh";
    // The trace indentation the running level began with (RexxActivation's settings.traceIndent): 0 in a method,
    // routine or program; an internal routine starts one deeper than the clause that called it; SIGNAL sets it to 0.
    // A clause's own depth in its blocks is known at translation; the two give the indentation of a traced command.
    int traceIndent = 0;
    ActivationScope *scope = nullptr;
    // SIGNAL ON NOVALUE (or ANY) of the running activation: reading an unset variable raises NOVALUE while *novalueArmed.
    const bool *novalueArmed = nullptr;
    // SIGNAL ON LOSTDIGITS (or ANY) of the running activation: an arithmetic operand longer than DIGITS raises LOSTDIGITS.
    const bool *lostDigitsArmed = nullptr;
    // The compiled method running on this thread, as SELF sends see it (compiled_registry.hpp detail::currentSender), and
    // its native instance (the native library's currentState); whether it returned no value (noResultPending). Kept here
    // with the rest so that a method call reaches all of them through one thread-local lookup.
    void *currentSender = nullptr;
    void *currentState = nullptr;
    bool noResultPending = false;
    bool askingString = false;    // MAKESTRING is asked for by the runtime (requestString), not by the program: no NOMETHOD
    bool pendingDirectMethod = false;   // compiled code calls a compiled method directly (ActivationScope::directCall)
    // Argument vectors of native method calls (native_package_template.cpp.in PooledArgs), kept empty for reuse.
    std::vector<std::vector<std::optional<Value>>> argPool;
};
// (reached through a plain pointer: a thread_local with a constructor is checked for its initialisation at every use, a
// second thread-local lookup; the pointer needs none, and the state is made once per thread)
__attribute__((noinline)) inline ThreadState *makeThreadState() {
    static thread_local std::unique_ptr<ThreadState> owner;   // (frees it when the thread ends)
    owner = std::make_unique<ThreadState>();
    return owner.get();
}
inline ThreadState &threadState() {
    static thread_local ThreadState *t = nullptr;
    if (__builtin_expect(t == nullptr, 0)) t = makeThreadState();
    return *t;
}
// ---- Tracebacks (RexxActivation::getTraceBack, PackageClass::traceBack) ----
// A clause of a compiled body: its line, its depth in the body's blocks and its source text. Each body has a table of
// them, and a frame that says which one runs; an entry from the interpreter is a frame with the entry's name.
// The table's element -1 says whose body it is, for STACKFRAMES: line 1 for a class method, depth a BodyKind, text its name,
// a NUL and a method's class.
struct ClauseInfo { unsigned line; int depth; const char *text; };
enum BodyKind { BodyMethod = 1, BodyRoutine = 2, BodyProgram = 3, BodyCompile = 4 };   // (BodyCompile: an INTERPRET string's own error)
// A loop whose INTERPRETs run in the interpreter with the loop round them (rx::rollLoop): the entries of its clauses in
// the body's table, DO to END. A static of the generated code.
struct RolledClauses { unsigned first, last; };
struct CodeFrame {
    ThreadState &ts;
    CodeFrame *up;
    const ClauseInfo *table;
    const char *entry;
    unsigned at = 0;
    int bias = 0;   // what the ends of loops took off the indentation (endLoop unindents once more after a second pass)
    int base = 0;   // ThreadState::traceIndent of this level while it calls another
    bool forwards = false;   // a FORWARD's message is running (it is sent by SENDWITH, which the interpreter's FORWARD is not)
    const RolledClauses *rolled = nullptr;   // such a loop is running there now,
    int rolledShift = 0;                     // how much deeper the helper's blocks put its DO,
    std::size_t *rolledLine = nullptr;       // and the body's line variable (SIGL), when it has one
    const char *label = nullptr;             // an internal routine's level: its label
    const std::vector<std::optional<Value>> *args = nullptr;   // the level's arguments
    void *self;                              // the method's instance (ThreadState::currentState)
    std::shared_ptr<ObjectDispatch> *context = nullptr;        // its .CONTEXT, once the program has it as a value (rx::liveContext)
    explicit CodeFrame(const ClauseInfo *t, const char *e = nullptr) : CodeFrame(threadState(), t, e) {}
    CodeFrame(ThreadState &state, const ClauseInfo *t, const char *e = nullptr) : ts(state), up(ts.frames), table(t), entry(e), self(state.currentState) {
        if (e && up) up->base = ts.traceIndent;
        ts.frames = this;
    }
    ~CodeFrame() { ts.frames = up; if (__builtin_expect(context != nullptr, 0)) contextEnds(this); }
    static void contextEnds(CodeFrame *f);
    CodeFrame(const CodeFrame &) = delete;
    CodeFrame &operator=(const CodeFrame &) = delete;
    // a loop of block depth `depth` ended by its own test: saved is the indentation it began with
    void loopEnd(int saved, bool again, int depth) {
        bias = saved;
        if (again && ts.traceIndent + bias + depth > 0) --bias;
    }
};
inline int traceBias() { CodeFrame *f = threadState().frames; return f ? f->bias : 0; }
struct TraceFrame {
    const ClauseInfo *clause; int indent; const char *entry; bool forwards = false; const RolledClauses *rolled = nullptr;
    const ClauseInfo *table = nullptr; int rolledShift = 0;
    const char *label = nullptr;
    std::shared_ptr<const std::vector<std::optional<Value>>> args = nullptr;   // (none: no arguments)
    std::shared_ptr<void> self = nullptr;
};
// The owner of a method's instance (CodeFrame::self), so that a frame kept for later can still name its SELF.
inline Value (*&instanceValueHook())(const std::shared_ptr<void> &) { static Value (*h)(const std::shared_ptr<void> &) = nullptr; return h; }
// Where a compiled body stands in its source (.CONTEXT~EXECUTABLE~SOURCE): lines from 1, offsets from 0; line 0:
// nothing. One for each body, changed by the taking of its lines, as the interpreter's code object changes its own.
struct BodyLocation { std::size_t line, offset, endLine, endOffset; };
// Set by a library that has the source: key as "M CLASS NAME", "C CLASS NAME" (class method) or "R  NAME" (routine),
// upper case.
using BodySourceHook = bool (*)(const std::string &, const std::vector<std::string> *&, BodyLocation *&);
inline BodySourceHook &bodySourceHook() {
    static BodySourceHook h = nullptr;
    return h;
}
// ProgramSource::extractSourceLines, step for step: a location that ends at offset 0 (an empty last line, its length)
// steps back a line first, and keeps that step, so the next taking can give one line fewer.
inline std::vector<std::string> bodySourceLines(const std::vector<std::string> &file, BodyLocation &at) {
    std::vector<std::string> out;
    if (at.line == 0 || at.line > file.size()) return out;
    auto length = [&](std::size_t n) { return n >= 1 && n <= file.size() ? file[n - 1].size() : std::size_t(0); };
    auto part = [&](std::size_t n, std::size_t from, std::size_t to) {   // getStringLine (to 0: the end of the line)
        const std::size_t len = length(n);
        if (len == 0) return std::string();
        from = std::min(from, len);
        to = to == 0 ? len : std::min(to, len);
        if (to < from) to = len;
        return file[n - 1].substr(from, to - from);
    };
    if (at.endOffset == 0 && at.endLine > 0) { --at.endLine; at.endOffset = length(at.endLine); }
    if (at.line == at.endLine) { out.push_back(part(at.line, at.offset, at.endOffset)); return out; }
    out.push_back(part(at.line, at.offset, 0));
    for (std::size_t n = at.line + 1; n < at.endLine; ++n) out.push_back(part(n, 0, 0));
    out.push_back(part(at.endLine, 0, at.endOffset));
    return out;
}
inline std::shared_ptr<void> (*&instanceOwnerHook())(void *) { static std::shared_ptr<void> (*h)(void *) = nullptr; return h; }
struct ActivationScope;
struct TraceFrames : std::vector<TraceFrame> { const ActivationScope *scope = nullptr; };   // (scope: the activation it was taken in)
inline const ActivationScope *notForwarded(const ActivationScope *a);
inline std::shared_ptr<TraceFrames> liveFrames() {
    ThreadState &t = threadState();
    if (!t.frames) return nullptr;
    auto out = std::make_shared<TraceFrames>();
    out->scope = notForwarded(t.scope);
    int base = t.traceIndent;
    for (CodeFrame *f = t.frames; f; f = f->up) {
        if (f->entry) out->push_back({nullptr, 0, f->entry, false});
        else {
            out->push_back({&f->table[f->at], base + f->bias + f->table[f->at].depth, nullptr, f->forwards, f->rolled, f->table, f->rolledShift, f->label, nullptr, nullptr});
            TraceFrame &kept = out->back();
            if (f->args && !f->args->empty()) kept.args = std::make_shared<const std::vector<std::optional<Value>>>(*f->args);
            if (f->self && !f->label && f->table[-1].depth == BodyMethod && instanceOwnerHook()) kept.self = instanceOwnerHook()(f->self);
        }
        if (f->up) base = f->up->base;
    }
    return out;
}
struct AskingString {
    ThreadState &t = threadState();
    AskingString() { t.askingString = true; }
    ~AskingString() { t.askingString = false; }
};
inline bool &noResultPending() { return threadState().noResultPending; }
inline std::string &pendingCallType() { return threadState().pendingCallType; }
// The clock of an activation (RexxActivation::getTime / getElapsed): one time stamp per clause, read at the first
// TIME / DATE of the clause; the elapsed-time origin of TIME('E') / TIME('R'). Microseconds since 0001-01-01.
struct ClauseClock {
    bool valid = false;
    std::int64_t utc = 0, local = 0, offset = 0;
    std::int64_t elapsed = 0;
    bool elapsedReset = false;
};
inline std::string &traceSetting();
inline std::string &addressEnvironment();
inline std::string &alternateEnvironment();
// Raises the LOSTDIGITS condition for an operand (set by the object bridge: the condition object is the interpreter's).
inline void (*&lostDigitsHook())(const Value &) { static void (*hook)(const Value &) = nullptr; return hook; }
struct ActivationScope {
    enum Kind { Method, Routine };
    // TRACE is a setting of the activation: a new one starts at N, the caller's comes back; so is ADDRESS: a new
    // activation starts in the default environment. Kept (allocated) only when the caller has others (most do not).
    struct SavedSettings { std::string trace, address, alternate; };
    std::unique_ptr<SavedSettings> savedSettings;
    ThreadState &ts;                // (the thread's state, found once: the destructor gives it back without a lookup)
    const bool *savedNovalue;       // SIGNAL ON NOVALUE: a new activation starts without it
    const bool *savedLostDigits;    // and SIGNAL ON LOSTDIGITS
    ClauseClock clockState;
    Kind kind;
    MethodTraps *traps = nullptr;   // the SIGNAL ON state of the running activation (method body or internal routine)
    // ::OPTIONS condition SYNTAX of the package of the running code (PackageSetting): the conditions raised as a SYNTAX
    // error instead (98.970-98.974, 98.986) unless a running CATCH clause takes them; a trap the activation sets for
    // one turns it off there (MethodTraps::syntaxOff). Set by packageSyntax, just after the scope is made.
    enum SyntaxOption : unsigned char { ERROR_SYNTAX = 1, FAILURE_SYNTAX = 2, LOSTDIGITS_SYNTAX = 4, NOSTRING_SYNTAX = 8,
                                        NOTREADY_SYNTAX = 16, NOVALUE_SYNTAX = 32 };
    unsigned char conditionSyntax = 0;
    // the line of the innermost FINALLY clause running in this activation or an internal routine of it (0: none). An EXIT
    // or RAISE ... EXIT of an internal routine called there is 98.953 where it runs (RexxActivation::findFinallyExit,
    // FINALLY_SCOPE_BODY: up to the top-level call, which a new ActivationScope is). Set by FinallyClause::run.
    std::size_t finallyRunning = 0;
    static const bool &alwaysArmed() { static const bool on = true; return on; }
    // (NOVALUE and LOSTDIGITS are detected only while armed: the option arms them, MethodTraps::syncNovalue keeps them so)
    void packageSyntax(unsigned char bits) {
        conditionSyntax = bits;
        if (bits & NOVALUE_SYNTAX) ts.novalueArmed = &alwaysArmed();
        if (bits & LOSTDIGITS_SYNTAX) ts.lostDigitsArmed = &alwaysArmed();
    }
    std::optional<int> returnStatus;   // .RS: 0 / 1 (ERROR) / -1 (FAILURE) after a command, none before
    std::string callType;           // a routine's: SUBROUTINE / FUNCTION, '' when the interpreter called it
    // The caller is compiled code that called this method or routine directly: its activation is `saved` (a RAISE asks
    // whether it traps the condition: rx::raiseBecomesError). Not so when the interpreter called it.
    bool directCall = false;
    bool forwarding = false;        // a FORWARD ends this activation: its caller's traps are asked (RexxActivation isForwarded)
    bool programMain = false;       // a compiled program's main code (RX2CPP_MAIN): its launcher traps nothing
    std::unique_ptr<std::unordered_map<std::string, Value>> table;
    bool seeded = false;
    std::uint64_t seed = 0;
    // The security manager of the activation (RexxActivation settings.securityManager: its code's package's when the
    // activation starts): set by the object bridge (securityHook), the interpreter's SecurityManager wrapper or null.
    void *security = nullptr;
    static void *(*&securityHook())() { static void *(*hook)() = nullptr; return hook; }
    ActivationScope *saved;
    int savedTraceIndent = 0;   // the caller's trace indentation, given back
    static ActivationScope *&current() { return threadState().scope; }
    explicit ActivationScope(Kind k = Method) : ActivationScope(k, threadState()) {}
    // TRACE N and ADDRESS sh / sh, the settings a new activation starts with. Most callers run with them, so they are
    // saved (and given back) only when the caller has others: `savedSettings`.
    static bool defaultSettings(const ThreadState &t) {
        return t.trace.size() == 1 && t.trace[0] == 'N' && t.address.size() == 2 && t.address[0] == 's' &&
               t.address[1] == 'h' && t.alternate.size() == 2 && t.alternate[0] == 's' && t.alternate[1] == 'h';
    }
    static void startSettings(ThreadState &t) { t.trace.assign(1, 'N'); t.address.assign("sh", 2); t.alternate.assign("sh", 2); }
    ActivationScope(Kind k, ThreadState &t) : ts(t), kind(k), saved(t.scope), savedTraceIndent(std::exchange(t.traceIndent, 0)) {
        if (t.frames) t.frames->base = savedTraceIndent;
        if (securityHook()) security = securityHook()();
        if (!t.pendingCallType.empty()) callType = std::exchange(t.pendingCallType, std::string());
        directCall = !callType.empty() || std::exchange(t.pendingDirectMethod, false);
        t.scope = this;
        savedNovalue = std::exchange(t.novalueArmed, nullptr);
        savedLostDigits = std::exchange(t.lostDigitsArmed, nullptr);
        if (!defaultSettings(t)) {
            savedSettings.reset(new SavedSettings{std::move(t.trace), std::move(t.address), std::move(t.alternate)});
            startSettings(t);
        }
    }
    // A new clause begins (compiled before every statement that calls TIME or DATE): the next one reads the clock again.
    static void clauseBoundary() { if (ActivationScope *s = current()) s->clockState.valid = false; else outsideClock().valid = false; }
    static ClauseClock &outsideClock() { static thread_local ClauseClock c; return c; }
    static ClauseClock &clock() { ActivationScope *s = current(); return s ? s->clockState : outsideClock(); }
    // PARSE SOURCE call type of the running package routine.
    static std::string routineCallType() {
        ActivationScope *s = current();
        if (!s || s->kind != Routine || s->callType.empty())
            throw std::runtime_error("PARSE SOURCE: the call type of a compiled routine called by the interpreter is not known");
        return s->callType;
    }
    ~ActivationScope() {
        ThreadState &t = ts;
        t.scope = saved; t.novalueArmed = savedNovalue; t.lostDigitsArmed = savedLostDigits;
        t.traceIndent = savedTraceIndent;
        if (savedSettings) { t.trace = std::move(savedSettings->trace); t.address = std::move(savedSettings->address); t.alternate = std::move(savedSettings->alternate); }
        else if (!defaultSettings(t)) startSettings(t);
    }
    ActivationScope(const ActivationScope &) = delete;
    ActivationScope &operator=(const ActivationScope &) = delete;
    static std::unordered_map<std::string, Value> &streams() {
        static thread_local std::unordered_map<std::string, Value> outside;   // no compiled activation on this thread
        ActivationScope *s = current();
        while (s && s->kind == Routine && s->saved) s = s->saved;
        if (!s) return outside;
        if (!s->table) s->table = std::make_unique<std::unordered_map<std::string, Value>>();
        return *s->table;
    }
    // Activity::generateRandomNumberSeed / getRandomSeed: a per-thread source, a new value for each activation.
    static std::uint64_t activitySeed() {
        static thread_local std::uint64_t source = [] {
            std::random_device device;
            std::uint64_t v = 0;
            for (int i = 0; i < 4; ++i) v = v << 16 ^ device();
            return v;
        }();
        static thread_local std::mt19937 rng{std::random_device{}()};
        source = source << 16 ^ (rng() & 0x7fffffff);
        return source;
    }
    static std::uint64_t &randomSeed() {
        static thread_local bool outsideSeeded = false;
        static thread_local std::uint64_t outsideSeed = 0;
        ActivationScope *s = current();
        if (!s) {
            if (!outsideSeeded) { outsideSeed = activitySeed(); outsideSeeded = true; }
            return outsideSeed;
        }
        if (!s->seeded) { s->seed = activitySeed(); s->seeded = true; }
        return s->seed;
    }
};
// The activation an error raised now is in: a method that ended with FORWARD is not there any more, the message is its caller's.
inline const ActivationScope *notForwarded(const ActivationScope *a) {
    while (a && a->forwarding && a->directCall && a->saved) a = a->saved;
    return a;
}
// FORWARD, while its message runs. ends: without CONTINUE, the activation is no longer there for its conditions.
struct Forwarding {
    ActivationScope *scope;
    CodeFrame *frame = threadState().frames;
    const int exceptions = std::uncaught_exceptions();
    explicit Forwarding(bool ends = true) : scope(ends ? ActivationScope::current() : nullptr) {
        if (scope) scope->forwarding = true;
        if (frame) frame->forwards = true;
    }
    // (left by an error: it stays so, and the activation's own traps, CATCH and FINALLY clauses do not see the error)
    ~Forwarding() {
        if (scope && std::uncaught_exceptions() == exceptions) scope->forwarding = false;
        if (frame) frame->forwards = false;
    }
    Forwarding(const Forwarding &) = delete;
    Forwarding &operator=(const Forwarding &) = delete;
};
using StreamScope = ActivationScope;
// An internal routine call works on a copy of its caller's clock (RexxActivation settings are copied for INTERNALCALL):
// TIME('R') there does not reset the caller's elapsed time; the caller's clause time stamp is kept.
// An internal routine call: the routine runs with a copy of the caller's settings - the clause clock, TRACE and the
// ADDRESS environments - and the caller's come back when it returns (RexxActivation INTERNALCALL settings copy).
struct InternalCallClock {
    ClauseClock saved;
    std::string savedTrace, savedAddress, savedAlternate;
    int savedIndent;
    // site: the block depth of the calling clause (the routine's trace indentation is the caller's at that clause + 1)
    explicit InternalCallClock(int site = 0) : InternalCallClock(threadState(), site) {}
    InternalCallClock(ThreadState &t, int site) : saved(ActivationScope::clock()), savedTrace(t.trace), savedAddress(t.address),
                                                 savedAlternate(t.alternate), savedIndent(t.traceIndent) {
        ActivationScope::clock().valid = false;
        if (t.frames) { t.frames->base = savedIndent; t.traceIndent += t.frames->bias; }
        t.traceIndent += site + 1;
    }
    // (the routine is back: a 44.1 of its call is an error of the calling clause, with that clause's indentation)
    void back() { threadState().traceIndent = savedIndent; }
    ~InternalCallClock() {
        ThreadState &t = threadState();
        t.traceIndent = savedIndent;
        ActivationScope::clock() = saved;
        t.trace = std::move(savedTrace); t.address = std::move(savedAddress); t.alternate = std::move(savedAlternate);
    }
    InternalCallClock(const InternalCallClock &) = delete;
    InternalCallClock &operator=(const InternalCallClock &) = delete;
};
/* Small native .ARRAY subset. Index operations use ooRexx message selectors
   [] and []= (value FIRST, index SECOND); no C++ indexing semantics leak in.
   Uninitialised elements and multidimensional arrays are unsupported. */
struct ArrayObject final : ObjectDispatch {
    std::unordered_map<std::size_t, Value> elements;
    std::size_t last = 0;
    static std::size_t index(const Value &v) {
        if (v.isObject() || v.bytes.empty() ||
            v.bytes.find_first_not_of("0123456789") != std::string::npos)
            throw std::runtime_error("array index must be positive whole number");
        std::size_t n = 0;
        for (char c : v.bytes) {
            std::size_t d = static_cast<std::size_t>(c - '0');
            if (n > (std::numeric_limits<std::size_t>::max() - d) / 10)
                throw std::runtime_error("array index overflow");
            n = n * 10 + d;
        }
        if (n == 0) throw std::runtime_error("array index must be positive");
        return n;
    }
    MessageResult sendMessage(const std::string &selector,
                              const std::vector<Value> &args) override {
        if (rx::eqLit(selector, "[]") && args.size() == 1) {
            const auto at = elements.find(index(args[0]));
            if (at == elements.end()) throw std::runtime_error("undefined array element is not yet supported");
            return at->second;
        }
        if (rx::eqLit(selector, "[]=") && args.size() == 2) {
            auto at = index(args[1]);
            elements.insert_or_assign(at, args[0]);
            if (at > last) last = at;
            return std::nullopt;
        }
        if (rx::eqLit(selector, "APPEND") && args.size() == 1) {
            if (last == std::numeric_limits<std::size_t>::max())
                throw std::runtime_error("array index overflow");
            elements.insert_or_assign(++last, args[0]);
            return Value::string(std::to_string(last));
        }
        if (rx::eqLit(selector, "MAKESTRING") && args.size() <= 2) {
            const std::string format = args.empty() ? std::string("L") : args[0].bytes.str();
            const std::string separator = args.size() == 2 ? args[1].bytes.str() : std::string(" ");
            if (format != "L")
                throw std::runtime_error("only .Array~makeString('L') is implemented");
            std::string result;
            for (std::size_t i = 1; i <= last; ++i) {
                const auto item = elements.find(i);
                if (item == elements.end())
                    throw std::runtime_error("sparse Array~makeString unsupported");
                if (item->second.isObject())
                    throw std::runtime_error("object Array~makeString conversion unsupported");
                if (i > 1) result += separator;
                result += item->second.bytes;
            }
            return Value::string(result);
        }
        return ObjectDispatch::sendMessage(selector, args);
    }
};
struct ArrayClass final : ObjectDispatch {
    MessageResult sendMessage(const std::string &selector,
                              const std::vector<Value> &args) override {
        if (rx::eqLit(selector, "NEW") && args.empty())
            return Value::fromObject(std::make_shared<ArrayObject>());
        if (rx::eqLit(selector, "OF")) {
            auto array = std::make_shared<ArrayObject>();
            for (const auto &arg : args) array->sendMessage("APPEND", {arg});
            return Value::fromObject(array);
        }
        throw std::runtime_error("unsupported .ARRAY class constructor");
    }
};
// When the hosted interpreter is linked, collections are the interpreter's own (they cross freely into hosted code);
// otherwise the native subset.
using HostedClassLookup = Value (*)(const std::string &);
inline HostedClassLookup &hostedClassLookup() { static HostedClassLookup f = nullptr; return f; }
inline Value arrayClass() {
    if (hostedClassLookup()) return hostedClassLookup()("ARRAY");
    static const Value native = Value::fromObject(std::make_shared<ArrayClass>());
    return native;
}
// LOOP value OVER .Array iterates in index order; sparse/other collections
// fail closed until their own ITERATOR semantics are implemented.
// A native collection that can hand DO ... OVER its items directly (nullopt: ask it for MAKEARRAY as usual).
struct ItemSnapshot {
    virtual std::optional<std::vector<Value>> snapshotItems() = 0;
    virtual ~ItemSnapshot() = default;
};
inline std::vector<Value> arrayItems(const Value &collection) {
    if (!collection.isObject()) throw std::runtime_error("LOOP OVER requires a collection object");
    if (auto *snapshot = dynamic_cast<ItemSnapshot *>(collection.object.get()))
        if (auto items = snapshot->snapshotItems()) return std::move(*items);
    auto array = std::dynamic_pointer_cast<ArrayObject>(collection.object);
    if (!array) {
        // Any other collection (interpreter objects included): DO ... OVER iterates its MAKEARRAY, as ooRexx does.
        MessageResult made = collection.object->sendMessage("MAKEARRAY", {});
        if (!made || !made->isObject()) throw std::runtime_error("LOOP OVER: MAKEARRAY did not return an array");
        if (auto native = std::dynamic_pointer_cast<ArrayObject>(made->object)) return arrayItems(*made);
        MessageResult count = made->object->sendMessage("ITEMS", {});
        if (!count || count->isObject()) throw std::runtime_error("LOOP OVER: ITEMS did not return a number");
        std::vector<Value> items;
        const std::int64_t n = std::stoll(count->bytes.str());
        for (std::int64_t i = 1; i <= n; ++i) {
            MessageResult item = made->object->sendMessage("[]", {Value::string(std::to_string(i))});
            items.push_back(item ? *item : nil());
        }
        return items;
    }
    std::vector<Value> items;
    for (std::size_t i = 1; i <= array->last; ++i) {
        const auto it = array->elements.find(i);
        if (it == array->elements.end()) throw std::runtime_error("LOOP OVER sparse Array unsupported");
        items.push_back(it->second);
    }
    return items;
}
// An activation owns one variable pool; PROCEDURE creates a fresh pool with
// explicit live aliases to the caller's pool. The alias owner is resolved at
// every access (including recursive calls), never copied back on RETURN.
// Numeric settings belong to the calling activation. The language compiler
// currently supports only defaults; fields permit future NUMERIC instructions
// to mutate the right scope without a BIF-specific static snapshot.
struct ActivationNumeric {
    std::size_t digits = 9;
    std::size_t fuzz = 0;
    bool engineering = false;
};
// The NUMERIC settings of the innermost running compiled method on this thread (null outside one). Messages that go to the
// interpreter (String methods such as C2D) run under the caller's settings, so the bridge reads them from here.
inline thread_local const ActivationNumeric *currentNumeric = nullptr;
struct NumericScope {
    const ActivationNumeric *previous;
    explicit NumericScope(const ActivationNumeric &n) : previous(currentNumeric) { currentNumeric = &n; }
    ~NumericScope() { currentNumeric = previous; }
};
// The names a method EXPOSEs. A method has a handful, written as string literals: they are kept as pointers (no allocation per call);
// names that are not literals go to an overflow vector.
// The EXPOSE list of a method or a PROCEDURE EXPOSE, made once (a static of the compiled code): a new activation
// points at it, with nothing to copy. Each simple name has a key (length, first and fourth character: selectorKey),
// compared before the characters; stems ("S.", which expose every compound symbol under them) are kept apart.
struct ExposeTable {
    struct Entry { const char *name; std::uint32_t len; std::uint32_t key; };
    std::vector<Entry> names, stems;
    static std::uint32_t keyOf(const char *t, std::size_t len) {
        return static_cast<std::uint32_t>(len & 0xffff) | static_cast<std::uint32_t>(len ? static_cast<unsigned char>(t[0]) : 0) << 16 |
               static_cast<std::uint32_t>(len ? static_cast<unsigned char>(t[len >= 4 ? 3 : len - 1]) : 0) << 24;
    }
    explicit ExposeTable(std::initializer_list<const char *> list) {
        for (const char *n : list) {
            const std::size_t len = std::strlen(n);
            (len > 0 && n[len - 1] == '.' ? stems : names).push_back(Entry{n, static_cast<std::uint32_t>(len), keyOf(n, len)});
        }
    }
    bool empty() const { return names.empty() && stems.empty(); }
    bool contains(const char *text, std::size_t len) const {
        const std::uint32_t key = keyOf(text, len);
        for (const Entry &e : names) if (e.key == key && std::memcmp(e.name, text, len) == 0) return true;
        for (const Entry &e : stems) if (len >= e.len && std::memcmp(text, e.name, e.len) == 0) return true;   // the stem, or a compound under it
        return false;
    }
};
struct ExposedNames {
    static constexpr unsigned inlineMax = 6;
    const char *lit[inlineMax]; std::size_t litLen[inlineMax]; unsigned n = 0;
    std::vector<std::string> extra;
    const ExposeTable *table = nullptr;
    bool empty() const { return n == 0 && extra.empty() && (!table || table->empty()); }
    void add(const char *name) {
        if (n < inlineMax) { lit[n] = name; litLen[n] = std::strlen(name); ++n; } else extra.emplace_back(name);
    }
    void add(const std::string &name) { extra.push_back(name); }
    // every name, the table's and the added ones
    template <typename F> bool any(F &&test) const {
        if (table) {
            for (const auto &e : table->names) if (test(e.name, std::size_t(e.len))) return true;
            for (const auto &e : table->stems) if (test(e.name, std::size_t(e.len))) return true;
        }
        return anyAdded(test);
    }
    template <typename F> bool anyAdded(F &&test) const {
        for (unsigned i = 0; i < n; i++) if (test(lit[i], litLen[i])) return true;
        for (const auto &e : extra) if (test(e.c_str(), e.size())) return true;
        return false;
    }
};
// Every variable pool has a process-unique id, never copied: a compiled variable slot (VarSlot) remembers which pool it
// resolved against, so a pool freed and reallocated at the same address can never satisfy a stale slot.
inline std::atomic<std::uint64_t> &variablePoolCounter() { static std::atomic<std::uint64_t> c{1}; return c; }
struct PoolId {
    std::uint64_t value = variablePoolCounter().fetch_add(1, std::memory_order_relaxed);
    PoolId() = default;
    PoolId(const PoolId &) : PoolId() {}
    PoolId &operator=(const PoolId &) { value = variablePoolCounter().fetch_add(1, std::memory_order_relaxed); return *this; }
};
// Bumped by every erase of a simple variable from any pool (DROP, INTERPRET sync): a slot holding a pointer to a map
// node is valid only while the generation it saw is current. Insertions and rehash keep node addresses, so they need no bump.
inline std::atomic<std::uint64_t> &variableEraseGeneration() { static std::atomic<std::uint64_t> g{1}; return g; }
inline void variablesErased() { variableEraseGeneration().fetch_add(1, std::memory_order_release); }
// The simple variable names of one compiled body, in its slot order (RxHybridMethod~useLocalSlots): a static of the
// generated code. A name is found by its key (length, first and fourth character: Tom Dyer's key) in a small
// open-addressed table, then compared.
struct FrameNames {
    std::vector<const char *> names;
    std::vector<std::uint32_t> lens, keys;
    std::vector<int> table;   // slot numbers by key, -1 empty
    std::size_t mask = 0;
    // Kept by Frame: which slots one ExposeTable exposes (bit k: slot k), for the first table a frame of this body saw
    // with no names added to it. Written once: exposedBits before exposedFor (release); read after exposedFor (acquire).
    mutable std::atomic<const void *> exposedFor{nullptr};
    mutable std::uint64_t exposedBits = 0;
    // With them, when every exposed slot's owner was the pool just outside (one level, as a method's object variables):
    // that pool's FrameNames and each exposed slot's number in it (-1: the owner keeps the name by name). Null: none.
    mutable const FrameNames *exposedOwner = nullptr;
    mutable std::vector<std::int32_t> exposedSlot;
    void keepExposed(const void *exposeTable, std::uint64_t bits, const FrameNames *owner, std::vector<std::int32_t> &&slots) const {
        static const char busy = 0;
        const void *none = nullptr;
        if (exposedFor.compare_exchange_strong(none, &busy, std::memory_order_acq_rel)) {
            exposedBits = bits;
            exposedOwner = owner;
            exposedSlot = std::move(slots);
            exposedFor.store(exposeTable, std::memory_order_release);
        }
    }
    static std::uint32_t keyOf(const char *t, std::size_t len) {
        return static_cast<std::uint32_t>(len & 0xffff) | static_cast<std::uint32_t>(len ? static_cast<unsigned char>(t[0]) : 0) << 16 |
               static_cast<std::uint32_t>(len ? static_cast<unsigned char>(t[len >= 4 ? 3 : len - 1]) : 0) << 24;
    }
    static std::size_t spread(std::uint32_t key) { return static_cast<std::size_t>((key * 0x9E3779B1u) >> 7); }
    FrameNames() = default;
    FrameNames(std::initializer_list<const char *> list) {
        for (const char *n : list) {
            const std::size_t len = std::strlen(n);
            names.push_back(n); lens.push_back(static_cast<std::uint32_t>(len)); keys.push_back(keyOf(n, len));
        }
        std::size_t size = 8;
        while (size < names.size() * 2) size *= 2;
        table.assign(size, -1);
        mask = size - 1;
        for (std::size_t k = 0; k < names.size(); ++k) {
            std::size_t i = spread(keys[k]) & mask;
            while (table[i] >= 0) i = (i + 1) & mask;
            table[i] = static_cast<int>(k);
        }
    }
    int find(const char *t, std::size_t len) const {
        if (names.empty()) return -1;
        const std::uint32_t key = keyOf(t, len);
        for (std::size_t i = spread(key) & mask; table[i] >= 0; i = (i + 1) & mask) {
            const int k = table[i];
            if (keys[k] == key && std::memcmp(names[k], t, len) == 0) return k;
        }
        return -1;
    }
};
struct Variables : std::unordered_map<std::string, Value> {
    PoolId poolId;
    ActivationNumeric numeric;
    Variables *outer = nullptr;
    ExposedNames exposed;
    // The activation's frame (rx::Frame): the simple variables of the compiled body, by slot number, kept in place of
    // map entries. frame[k] is the storage of slot k's variable (its own, or the owner's for a PROCEDURE EXPOSE name),
    // or null when it is kept by name (a stem, an EXPOSEd name). frameOwn: this pool's own storage.
    std::optional<Value> **frame = nullptr;
    std::optional<Value> *frameOwn = nullptr;
    std::size_t frameSize = 0;
    const FrameNames *frameNames = nullptr;
    Variables() = default;
    // (a copy has no frame: the frame belongs to the activation; its variables are copied by name)
    Variables(const Variables &o) : std::unordered_map<std::string, Value>(o), poolId(o.poolId), numeric(o.numeric),
                                    outer(o.outer), exposed(o.exposed) { copyFrameOf(o); }
    Variables &operator=(const Variables &o) {
        if (this != &o) {
            std::unordered_map<std::string, Value>::operator=(o);
            poolId = o.poolId; numeric = o.numeric; outer = o.outer; exposed = o.exposed;
            frame = nullptr; frameOwn = nullptr; frameSize = 0; frameNames = nullptr;
            copyFrameOf(o);
        }
        return *this;
    }
    void copyFrameOf(const Variables &o) {
        if (!o.frame || !o.frameNames) return;
        for (std::size_t k = 0; k < o.frameSize && k < o.frameNames->names.size(); ++k)
            if (o.frame[k] == o.frameOwn + k && *o.frame[k])
                insert_or_assign(std::string(o.frameNames->names[k], o.frameNames->lens[k]), **o.frame[k]);
    }
    Variables(Variables &caller, std::vector<std::string> names) : numeric(caller.numeric), outer(&caller) {
        for (auto &n : names) exposed.add(n);
    }
    Variables(Variables &caller, std::initializer_list<const char *> names) : numeric(caller.numeric), outer(&caller) {
        for (const char *n : names) exposed.add(n);
    }
    Variables(Variables &caller, const ExposeTable &table) : numeric(caller.numeric), outer(&caller) { exposed.table = &table; }
    bool isExposed(const std::string &name) const { return isExposed(name.data(), name.size()); }
    bool isExposed(const char *text, std::size_t len) const {
        if (exposed.table && exposed.table->contains(text, len)) return true;
        return exposed.anyAdded([&](const char *e, std::size_t elen) {
            if (elen == len && std::memcmp(e, text, len) == 0) return true;
            // a stem exposed as "STEM." exposes every compound symbol under it
            return elen > 0 && e[elen - 1] == '.' && len > elen && std::memcmp(text, e, elen) == 0;
        });
    }
};
// Standalone native class subset. Each object owns a variable scope, while
// each compiled method gets a fresh activation that aliases EXPOSEd fields.
// Methods remain first-class message selectors; no interpreter is embedded.
struct NativeClass;
struct NativeInstance final : ObjectDispatch {
    std::shared_ptr<NativeClass> definingClass;
    Variables fields;
    explicit NativeInstance(std::shared_ptr<NativeClass> cls) : definingClass(std::move(cls)) {}
    bool notBaseClass() const override { return true; }
    MessageResult sendMessage(const std::string &selector,
                              const std::vector<Value> &args) override;
};
struct NativeClass final : ObjectDispatch, std::enable_shared_from_this<NativeClass> {
    using Method = std::function<MessageResult(NativeInstance &, const std::vector<Value> &)>;
    std::unordered_map<std::string, Method> methods;
    std::unordered_set<std::string> attributes;
    MessageResult sendMessage(const std::string &selector,
                              const std::vector<Value> &args) override {
        if (rx::eqLit(selector, "NEW")) {
            auto instance = std::make_shared<NativeInstance>(shared_from_this());
            auto found = methods.find("INIT");
            if (found != methods.end()) found->second(*instance, args);
            else if (!args.empty()) throw std::runtime_error("class without INIT rejects NEW arguments");
            return Value::fromObject(instance);
        }
        return ObjectDispatch::sendMessage(selector, args);
    }
};
inline MessageResult NativeInstance::sendMessage(const std::string &selector,
                                                  const std::vector<Value> &args) {
    // This strict native subset declares only unquoted ooRexx method names.
    // Their selectors are case-insensitive, including quoted send spellings.
    std::string canonical = selector;
    std::transform(canonical.begin(), canonical.end(), canonical.begin(),
                   [](unsigned char c) { return static_cast<char>(std::toupper(c)); });
    const auto method = definingClass->methods.find(canonical);
    if (method != definingClass->methods.end()) return method->second(*this, args);
    if (definingClass->attributes.count(canonical) && args.empty()) {
        const auto found = fields.find(canonical);
        return found == fields.end() ? Value::string(canonical) : found->second;
    }
    if (canonical.size() > 1 && canonical.back() == '=' && args.size() == 1) {
        const std::string field = canonical.substr(0, canonical.size() - 1);
        if (definingClass->attributes.count(field)) {
            fields.insert_or_assign(field, args.front());
            return std::nullopt;
        }
    }
    return ObjectDispatch::sendMessage(selector, args);
}
// Internal routine invocations always receive the CURRENT caller scope.
// Nested calls without PROCEDURE share it; PROCEDURE creates an isolated
// variable pool, potentially exposing bindings back to the caller.
using RoutineRegistry = std::unordered_map<std::string,
    std::function<MessageResult(Variables &, const std::vector<Value>&)>>;
inline MessageResult invokeInternal(Variables &vars, RoutineRegistry &registry,
                                   const std::string &name, const std::vector<Value> &args) {
    auto found = registry.find(name);
    if (found == registry.end()) throw std::runtime_error("unknown internal routine: " + name);
    return found->second(vars, args);
}
inline Value internalRoutineValue(Variables &vars, RoutineRegistry &registry,
                                  const std::string &name, const std::vector<Value> &args) {
    auto returned = invokeInternal(vars, registry, name, args);
    if (!returned) throw std::runtime_error("internal routine did not return a value: " + name);
    return *returned;
}

inline std::string trim(std::string_view s) {
    auto blank = [](unsigned char c) { return c == ' ' || c == '\t'; };  // the interpreter's whitespace: blank, tab
    std::size_t b = 0, e = s.size();
    while (b < e && blank(static_cast<unsigned char>(s[b]))) ++b;
    while (e > b && blank(static_cast<unsigned char>(s[e - 1]))) --e;
    return std::string(s.substr(b, e - b));
}
// Integer literals and whole-number arithmetic are checked signed 64-bit.
// Division uses an initial nine-significant-digit decimal subset; not a
// complete implementation of NUMERIC DIGITS, FUZZ, FORM, or decimal contexts.
inline bool tryInteger(const Value &v, std::int64_t &out) {
    if (v.isObject()) return false;
    const std::string s = trim(v.bytes);
    if (s.empty()) return false;
    std::size_t i = 0;
    bool minus = false;
    if (s[0] == '+' || s[0] == '-') { minus = s[0] == '-'; ++i; while (i < s.size() && (s[i] == ' ' || s[i] == '\t')) ++i; }
    if (i == s.size()) return false;
    std::uint64_t mag = 0;
    const std::uint64_t limit = minus ? (std::uint64_t(1) << 63)
                                       : std::uint64_t(std::numeric_limits<std::int64_t>::max());
    for (; i < s.size(); ++i) {
        unsigned char c = static_cast<unsigned char>(s[i]);
        if (c < '0' || c > '9') return false;
        std::uint64_t d = c - '0';
        if (mag > (limit - d) / 10) return false;
        mag = mag * 10 + d;
    }
    if (minus && mag == (std::uint64_t(1) << 63)) out = std::numeric_limits<std::int64_t>::min();
    else out = minus ? -static_cast<std::int64_t>(mag) : static_cast<std::int64_t>(mag);
    return true;
}
inline std::int64_t integer(const Value &v) {
    std::int64_t out;
    if (!tryInteger(v, out)) throw std::runtime_error("non-integer or out-of-range value");
    return out;
}
inline Value pendingNumber(std::int64_t coef, int exp);   // (rx_rexx_number.hpp)
inline Value fromInteger(std::int64_t x) { return pendingNumber(x, 0); }   // (its characters: std::to_string(x))
// The current pool can redirect named variables and whole stems through
// exposure chains. All symbol accesses must pass this boundary.
inline Variables &variableOwner(Variables &vars, const std::string &name) {
    if (vars.outer && vars.isExposed(name)) return variableOwner(*vars.outer, name);
    return vars;
}
inline const Variables &variableOwner(const Variables &vars, const std::string &name) {
    if (vars.outer && vars.isExposed(name)) return variableOwner(*vars.outer, name);
    return vars;
}
// The frame storage of a simple variable of this pool (its own or, for a PROCEDURE EXPOSE name, the owner's), or null
// when the pool keeps it by name.
inline std::optional<Value> *frameEntry(const Variables &pool, const char *name, std::size_t len) {
    if (!pool.frame) return nullptr;
    const int k = pool.frameNames->find(name, len);
    return (k >= 0 && static_cast<std::size_t>(k) < pool.frameSize) ? pool.frame[k] : nullptr;
}
inline std::optional<Value> *frameEntry(const Variables &pool, const std::string &name) { return frameEntry(pool, name.data(), name.size()); }
inline const Value *lookup(const Variables &vars, const std::string &name) {
    const Variables &owner = variableOwner(vars, name);
    if (std::optional<Value> *f = frameEntry(owner, name)) return *f ? &**f : nullptr;
    auto found = owner.find(name);
    return found == owner.end() ? nullptr : &found->second;
}
// Every variable of this pool itself (not the exposed ones of another pool): (name, value), its frame's included.
template <typename F> void forEachVariable(const Variables &vars, F &&each) {
    for (const auto &kv : vars) each(kv.first, kv.second);
    if (!vars.frame) return;
    for (std::size_t k = 0; k < vars.frameSize && k < vars.frameNames->names.size(); ++k)
        if (vars.frame[k] == vars.frameOwn + k && *vars.frame[k])
            each(std::string(vars.frameNames->names[k], vars.frameNames->lens[k]), **vars.frame[k]);
}
// TRACE / ADDRESS state (per thread). A compiled program has no trace output: settings that stay quiet are accepted,
// settings that would print trace lines are refused loudly instead of silently ignored.
inline std::string &traceSetting() { return threadState().trace; }
// SIGNAL (the instruction or a trap) ends every block of the level and sets its trace indentation to 0
// (RexxActivation::signalTo).
inline void traceIndentReset() { ThreadState &t = threadState(); t.traceIndent = 0; if (t.frames) t.frames->bias = 0; }
// A command clause as TRACE shows it when the command fails: its line, its text as written (ProgramSource::extract) and
// its depth in the blocks of its code. Made at translation (HybridCommand, StmtAddress).
struct CommandTrace {
    std::size_t line;
    const char *text;
    int depth;
};
inline std::string &addressEnvironment() { return threadState().address; }
[[noreturn]] inline void raiseTraceDebug();
inline std::string traceSet(const Value &v) {
    const std::string old = traceSetting();
    std::string t = v.bytes.str();
    {   // a numeric TRACE (a debug skip count) is valid only in interactive debugging (RexxActivation::debugSkip): 24.901
        std::size_t b = t.find_first_not_of(' '), e = t.find_last_not_of(' ');
        if (b != std::string::npos) {
            std::string n = t.substr(b, e - b + 1);
            if (!n.empty() && (n[0] == '+' || n[0] == '-')) n.erase(0, 1);
            if (!n.empty() && n.find_first_not_of("0123456789") == std::string::npos)
                raiseTraceDebug();
        }
    }
    std::size_t i = 0;
    bool debug = false;
    while (i < t.size() && (t[i] == '?' || t[i] == ' ' || (t[i] >= '0' && t[i] <= '9'))) { if (t[i] == '?') debug = !debug; ++i; }
    if (i >= t.size()) { traceSetting() = "N"; return old; }
    const char c = static_cast<char>(std::toupper(static_cast<unsigned char>(t[i])));
    // A, C, L and R are traced by compiled code itself (traceClause, traceResult); I (the intermediate results) and
    // interactive debugging ('?') are not yet
    if (c == 'A' || c == 'C' || c == 'L' || c == 'R') {
        if (debug) throw std::runtime_error(std::string("TRACE setting '?") + c + "' (interactive debugging) is not supported in compiled programs");
    }
    else if (c != 'O' && c != 'N' && c != 'F' && c != 'E')
        throw std::runtime_error(std::string("TRACE setting '") + c + "' would produce trace output; not supported in compiled programs");
    traceSetting() = std::string(1, c);
    return old;
}
// The TRACE setting's flags (TraceSetting: traceAllFlags, traceResultsFlags...): A and R trace every clause (*-*), R the
// results (>>>, >K>), A, R and L the labels, C, A and R the commands.
inline char traceLetter() { const std::string &t = traceSetting(); return t.empty() ? 'N' : t.back(); }
inline bool tracingAll() { const char c = traceLetter(); return c == 'A' || c == 'R' || c == 'I'; }
inline bool tracingResults() { const char c = traceLetter(); return c == 'R' || c == 'I'; }
inline bool tracingLabels() { const char c = traceLetter(); return c == 'A' || c == 'R' || c == 'I' || c == 'L'; }
inline bool tracingCommands() { const char c = traceLetter(); return c == 'A' || c == 'R' || c == 'I' || c == 'C'; }
// A trace line goes to the .TRACEOUTPUT monitor as a TraceObject (the object bridge: Activity::traceOutput); its
// characters as RexxString::stringTrace leaves them (a control character other than tab, CR and LF is a '?').
inline void (*&traceLineHook())(const std::string &) { static void (*hook)(const std::string &) = nullptr; return hook; }
inline void traceOutput(std::string line) {
    for (char &ch : line) { const unsigned char u = static_cast<unsigned char>(ch); if (u < ' ' && u != '\t' && u != '\r' && u != '\n') ch = '?'; }
    if (void (*h)(const std::string &) = traceLineHook()) h(line);
    else std::fprintf(stderr, "%s\n", line.c_str());
}
// A traced value's characters (RexxObject::stringValue: an object's OBJECTNAME, as the object bridge gives it).
inline std::string (*&traceStringHook())(const Value &) { static std::string (*hook)(const Value &) = nullptr; return hook; }
inline std::string traceString(const Value &v) {
    if (v.isObject()) if (std::string (*h)(const Value &) = traceStringHook()) return h(v);
    return v.bytes.str();
}
// A clause as PackageClass::traceBack formats it: its line number in 6 columns (more digits: the last 6, the first of
// them a '?'), the prefix, the indentation (2 a level, at most 20 levels) and its source text.
inline std::string traceLineNumber(std::size_t line) {
    std::string number = std::to_string(line);
    if (number.size() > 6) { number.erase(0, number.size() - 6); number[0] = '?'; }
    return std::string(6 - number.size(), ' ') + number;
}
inline void traceClauseLine(const CommandTrace &c) {
    const int indent = std::min(20, std::max(0, threadState().traceIndent + traceBias() + c.depth));
    traceOutput(traceLineNumber(c.line) + " *-* " + std::string(static_cast<std::size_t>(indent) * 2, ' ') + c.text);
}
// RexxActivation::traceInstruction (TRACE A, R): the clause about to run; traceLabel (A, R, L): a label reached.
inline void traceClause(const CommandTrace &c) { if (tracingAll()) traceClauseLine(c); }
inline void traceLabel(const CommandTrace &c) { if (tracingLabels()) traceClauseLine(c); }
// traceCommand (C, A, R): a command clause, before its command is evaluated (its value: rx::interpreterCommand).
inline void traceCommand(const CommandTrace &c) { if (tracingCommands()) traceClauseLine(c); }
// RexxActivation::traceValue: a result, at the clause's indentation (depth: the clause's in its code), not capped.
inline void traceValueLine(const Value &v, int depth, const char *prefix = ">>>") {
    const int indent = std::max(0, threadState().traceIndent + traceBias() + depth);
    traceOutput(std::string("       ") + prefix + "   " + std::string(static_cast<std::size_t>(indent) * 2, ' ') + '"' + traceString(v) + '"');
}
inline void traceResult(const Value &v, int depth) { if (tracingResults()) traceValueLine(v, depth); }
// RexxActivation::traceTaggedValue for traceKeywordResult: >K>   "TO" => "10"
inline void traceKeywordResult(const char *keyword, const Value &v, int depth) {
    if (!tracingResults()) return;
    const int indent = std::max(0, threadState().traceIndent + traceBias() + depth);
    traceOutput(std::string("       >K>   ") + std::string(static_cast<std::size_t>(indent) * 2, ' ') + '"' + keyword + "\" => \"" + traceString(v) + '"');
}
// The trace indentation of a body that can trace (rx2cpp: its clauses are compiled with depth 0) follows the
// interpreter's settings.traceIndent step by step: indent / unindent (not below 0) / unindentTwice (only above 1, as
// RexxActivation does: THEN and ELSE indent twice, their END unindents twice), and a block's own indentation
// (DoBlock::getIndent) set back when it ends; a loop that ends by its own test after a second pass is one less
// (RexxInstructionBaseLoop::endLoop: popBlockInstruction, then unindent).
inline void traceIndent() { ++threadState().traceIndent; }
inline void traceUnindent() { int &a = threadState().traceIndent; if (a > 0) --a; }
inline void traceUnindentTwice() { int &a = threadState().traceIndent; if (a > 1) a -= 2; }
inline int traceIndentNow() { return threadState().traceIndent; }
inline void traceIndentSet(int a) { threadState().traceIndent = a; }
inline void traceLoopEnd(int saved, bool again) { traceIndentSet(saved); if (again) traceUnindent(); }
// An instruction whose results compiled code does not trace yet, run while TRACE R is in effect: refused.
inline void traceNotYet(const char *keyword) {
    if (tracingResults()) throw std::runtime_error(std::string(keyword) + " while TRACE R is in effect is not supported in compiled programs");
}
// The same, for a value used where it is traced: the value itself.
inline Value tracedResult(Value v, int depth) { traceResult(v, depth); return v; }
// CALL's result (RexxInstructionCall): RESULT, when the call set it (it drops RESULT otherwise).
inline const Value *lookup(const Variables &vars, const std::string &name);
inline void traceCallResult(const Variables &vars, int depth) {
    if (!tracingResults()) return;
    if (const Value *r = lookup(vars, "RESULT")) traceValueLine(*r, depth);
}
inline Value tracedKeyword(const char *keyword, Value v, int depth) { traceKeywordResult(keyword, v, depth); return v; }
// The result of a condition list (RexxExpressionLogical: .true / .false), as IF and WHEN (>>>) or WHILE and UNTIL (>K>)
// trace it.
inline bool tracedTruth(bool b, int depth) { if (tracingResults()) traceValueLine(Value::string(b ? "1" : "0"), depth); return b; }
inline bool tracedKeywordTruth(const char *keyword, bool b, int depth) { traceKeywordResult(keyword, Value::string(b ? "1" : "0"), depth); return b; }
// ADDRESS env (no command) makes env current and the previous one the alternate; a bare ADDRESS swaps them.
inline std::string &alternateEnvironment() { return threadState().alternate; }
inline Value requestString(const Value &v);
[[noreturn]] inline void raiseAddressName(const std::string &name);
inline std::string addressSet(const Value &in) {
    const Value v = in.isObject() ? requestString(in) : in;
    // SystemInterpreter::validateAddressName (Unix): at most 250 characters, else 29.1
    if (v.bytes.size() > 250) raiseAddressName(v.bytes.str());
    const std::string old = addressEnvironment();
    alternateEnvironment() = old;
    addressEnvironment() = v.bytes;
    return old;
}
inline void addressToggle() { std::swap(addressEnvironment(), alternateEnvironment()); }
// SIGNAL ON NOVALUE: while a TrapState has the trap armed, reading an unset variable raises NOVALUE.
struct NoValueCondition : std::runtime_error {
    std::string variable;
    explicit NoValueCondition(std::string name) : std::runtime_error("NOVALUE: " + name), variable(std::move(name)) {}
};
// An unset variable read while NOVALUE is armed: the hook (the object bridge) raises SYNTAX 98.986 for ::OPTIONS NOVALUE
// SYNTAX (RexxActivation::handleNovalueEvent); otherwise the NOVALUE condition.
inline void (*&noValueHook())(const std::string &) { static void (*hook)(const std::string &) = nullptr; return hook; }
[[noreturn]] inline void raiseNoValue(const std::string &name) {
    if (void (*h)(const std::string &) = noValueHook()) h(name);
    throw NoValueCondition(name);
}
inline Value get(const Variables &vars, const std::string &name) {
    const Value *v = lookup(vars, name);
    if (v) return *v;
    if (const bool *armed = threadState().novalueArmed; armed && *armed) raiseNoValue(name);
    return Value::string(name);
}
// A ::ATTRIBUTE's getter: the object variable's value, or its name when it has none. The interpreter runs no Rexx code
// for one (AttributeGetterCode::run), so it has no activation of its own here either, and its caller's SIGNAL ON NOVALUE
// is not asked.
inline Value attributeValue(const Variables &fields, const std::string &name) {
    const Value *v = lookup(fields, name);
    return v ? *v : Value::string(name);
}
inline void set(Variables &vars, const std::string &name, Value value) {
    Variables &owner = variableOwner(vars, name);
    if (std::optional<Value> *f = frameEntry(owner, name)) { if (*f) **f = std::move(value); else f->emplace(std::move(value)); return; }
    owner.insert_or_assign(name, std::move(value));
}
// An EXPOSEd variable after a SELF send (the method may have changed the object variable): the object's value, or no
// value when it has none (never its name: an unset variable stays unset, VAR() 0, no NOVALUE).
inline void drop(Variables &vars, const std::string &name);
inline void refreshField(Variables &vars, const Variables &fields, const std::string &name) {
    if (const Value *v = lookup(fields, name)) { if (&variableOwner(vars, name) != &fields) set(vars, name, *v); }
    else if (&variableOwner(vars, name) != &fields) drop(vars, name);
}
inline void drop(Variables &vars, const std::string &name) {
    // Slots cache simple variables and stem variables ("S."): erasing a compound entry ("S.1") cannot invalidate one.
    const std::size_t dot = name.find('.');
    Variables &owner = variableOwner(vars, name);
    if (std::optional<Value> *f = frameEntry(owner, name)) { f->reset(); return; }   // (no slot caches a frame entry)
    if (owner.erase(name) && (dot == std::string::npos || dot + 1 == name.size())) variablesErased();
}
inline void resetStem(Variables &vars, const std::string &stem) {
    // Only compound entries (names containing '.') are erased here, and slots never cache those: no generation bump.
    auto &owner = variableOwner(vars, stem);
    for (auto it = owner.begin(); it != owner.end();) {
        if (it->first.size() > stem.size() &&
            it->first.compare(0, stem.size(), stem) == 0) it = owner.erase(it);
        else ++it;
    }
}
// A compiled access site for one simple (non-compound) variable name. The compiler gives each site its own thread-local
// cache: the map node is found once per (pool, erase generation) and then read/written directly. Every miss goes the
// ordinary name-keyed way (EXPOSE aliasing, NOVALUE), so semantics are those of get()/set().
struct VarSlot {
    std::uint64_t pool;
    std::uint64_t gen;
    Value *node;
    // A variable found in the pool's EXPOSE owner (an object variable kept by name: a stem): remembered by that owner, so
    // the next activation of the same method on the same object (another pool, the same EXPOSE list) finds it at once.
    const void *viaTable;
    __attribute__((always_inline)) Value *resolve(const Variables &vars) {
        if (node && gen == variableEraseGeneration().load(std::memory_order_acquire) &&
            (pool == vars.poolId.value || (viaTable && vars.outer && vars.outer->poolId.value == pool &&
                                           vars.exposed.table == viaTable && vars.exposed.n == 0 && vars.exposed.extra.empty())))
            return node;
        return nullptr;
    }
    void remember(const Variables &vars, std::uint64_t g, Value *p) { pool = vars.poolId.value; gen = g; node = p; viaTable = nullptr; }
    void remember(const Variables &vars, const Variables &owner, std::uint64_t g, Value *p) {
        // (by the owner when the name came from the pool's static EXPOSE list straight to its outer pool)
        if (&owner == vars.outer && vars.exposed.table && vars.exposed.n == 0 && vars.exposed.extra.empty()) {
            pool = owner.poolId.value; gen = g; node = p; viaTable = vars.exposed.table;
        }
        else remember(vars, g, p);
    }
    __attribute__((always_inline)) Value get(const Variables &vars, const char *name) {
        if (Value *p = resolve(vars)) return *p;
        return getSlow(vars, name);
    }
    __attribute__((noinline)) Value getSlow(const Variables &vars, const char *name) {
        const std::uint64_t g = variableEraseGeneration().load(std::memory_order_acquire);
        const std::string key(name);
        const Variables &owner = variableOwner(vars, key);
        if (std::optional<Value> *f = frameEntry(owner, key)) {
            if (*f) return **f;
            if (const bool *armed = threadState().novalueArmed; armed && *armed) raiseNoValue(name);
            return Value::string(name);
        }
        auto found = owner.find(key);
        if (found == owner.end()) {
            if (const bool *armed = threadState().novalueArmed; armed && *armed) raiseNoValue(name);
            return Value::string(name);
        }
        remember(vars, owner, g, const_cast<Value *>(&found->second));
        return found->second;
    }
    // The variable's value in place (nullptr when it has none): the caller reads it without a copy.
    __attribute__((always_inline)) const Value *find(const Variables &vars, const char *name) {
        if (Value *p = resolve(vars)) return p;
        return findSlow(vars, name);
    }
    __attribute__((noinline)) const Value *findSlow(const Variables &vars, const char *name) {
        const std::uint64_t g = variableEraseGeneration().load(std::memory_order_acquire);
        const std::string key(name);
        const Variables &owner = variableOwner(vars, key);
        if (std::optional<Value> *f = frameEntry(owner, key)) return *f ? &**f : nullptr;
        auto found = owner.find(key);
        if (found == owner.end()) return nullptr;
        remember(vars, owner, g, const_cast<Value *>(&found->second));
        return &found->second;
    }
    __attribute__((always_inline)) void set(Variables &vars, const char *name, Value value) {
        if (Value *p = resolve(vars)) { *p = std::move(value); return; }
        setSlow(vars, name, std::move(value));
    }
    __attribute__((noinline)) void setSlow(Variables &vars, const char *name, Value value) {
        const std::uint64_t g = variableEraseGeneration().load(std::memory_order_acquire);
        std::string key(name);
        Variables &owner = variableOwner(vars, key);
        if (std::optional<Value> *f = frameEntry(owner, key)) { if (*f) **f = std::move(value); else f->emplace(std::move(value)); return; }
        auto r = owner.insert_or_assign(std::move(key), std::move(value));
        remember(vars, owner, g, &r.first->second);
    }
};
// One slot per compiled access site and thread; the slot is zero-initialised (trivial), so no guard is needed.
#define RX_VGET(N) ([&]() -> ::rx::Value { static thread_local ::rx::VarSlot _rxSlot; return _rxSlot.get(vars, N); }())
// A variable's value by reference (message receivers); an unset variable yields its name (NOVALUE rules of get()).
#define RX_VREF(N) ([&]() -> const ::rx::Value & { static thread_local ::rx::VarSlot _rxSlot; if (const ::rx::Value *_rxP = _rxSlot.find(vars, N)) return *_rxP; static thread_local ::rx::Value _rxUnset = ::rx::Value::string(std::string()); _rxUnset = _rxSlot.get(vars, N); return _rxUnset; }())
// A compound symbol's tail variable: an unset one is its name, with no NOVALUE (only the compound's own value can raise it).
#define RX_VTAIL(N) ([&]() -> ::rx::Value { static thread_local ::rx::VarSlot _rxSlot; if (const ::rx::Value *_rxP = _rxSlot.find(vars, N)) return *_rxP; return ::rx::Value::string(N); }())
#define RX_VSET(N, ...) ([&]() { static thread_local ::rx::VarSlot _rxSlot; _rxSlot.set(vars, N, __VA_ARGS__); }())
// The same accesses through the activation's own slot table (rx::LocalSlots _rxL, one slot per variable name of the
// method body, numbered by the compiler: RxHybridMethod~useLocalSlots): no thread-local storage, and every access site
// of one name shares the slot. The slot is checked against the pool and erase generation as before, so semantics are
// those of get()/set() (EXPOSE, PROCEDURE pools, DROP).
// nr / nk: the native registers (RxNative.cls): nk[k] says nr[k] is the whole number the variable of slot k holds now
// (1; 2: and its characters are exactly that number's digits, NumCache canonical).
// An unset variable's value: its name, or the NOVALUE condition when it is trapped (get()).
__attribute__((noinline)) inline Value unsetVariable(const char *name) {
    if (const bool *armed = threadState().novalueArmed; armed && *armed) raiseNoValue(name);
    return Value::string(name);
}
template <std::size_t K> struct LocalSlots {
    VarSlot s[K]; std::int64_t nr[K]; std::uint8_t nk[K];
    static constexpr std::size_t size = K;
    // Slot k's variable in the pool's frame (rx::Frame), or null: then the slot finds it by name, as before.
    static __attribute__((always_inline)) std::optional<Value> *frameOf(std::size_t k, const Variables &vars) {
        return (vars.frame && k < vars.frameSize) ? vars.frame[k] : nullptr;
    }
    __attribute__((always_inline)) Value get(std::size_t k, const Variables &vars, const char *name) {
        if (std::optional<Value> *f = frameOf(k, vars)) return *f ? **f : unsetVariable(name);
        return s[k].get(vars, name);
    }
    __attribute__((always_inline)) const Value *find(std::size_t k, const Variables &vars, const char *name) {
        if (std::optional<Value> *f = frameOf(k, vars)) return *f ? &**f : nullptr;
        return s[k].find(vars, name);
    }
    __attribute__((always_inline)) Value *resolve(std::size_t k, const Variables &vars) {
        if (std::optional<Value> *f = frameOf(k, vars)) return *f ? &**f : nullptr;
        return s[k].resolve(vars);
    }
    __attribute__((always_inline)) void set(std::size_t k, Variables &vars, const char *name, Value value) {
        if (std::optional<Value> *f = frameOf(k, vars)) { if (*f) **f = std::move(value); else f->emplace(std::move(value)); return; }
        s[k].set(vars, name, std::move(value));
    }
    // An internal routine runs the same body with the same table: its pool (a PROCEDURE pool, gone when it returns)
    // replaces the caller's cached variables. The caller keeps its slots across the call (SlotsKept) when the table is
    // small enough to copy cheaply; a kept slot is still checked against the pool and the erase generation when used.
    static constexpr bool keepAcrossCalls = K <= 64;
};
// The frame of one activation (a method's pool, or a PROCEDURE pool of one of its internal routines): the body's simple
// variables kept by slot number instead of by name (no map node, no hashing, no string per first use). A stem's own
// variable ("S.") is in the frame too; its compound entries ("S.1") stay by name. An EXPOSEd name is its owner's frame
// entry when the owner has one (the object's FieldFrame, the caller's frame), else by name. Every by-name access (VALUE, VAR, SYMBOL, DROP, INTERPRET, PARSE, a PROCEDURE EXPOSE chain)
// finds a frame variable through the pool's FrameNames, so it is the same variable everywhere.
template <std::size_t K> struct Frame {
    static constexpr std::size_t inlineMax = 16;
    Variables &vars;
    std::optional<Value> inl[K <= inlineMax ? K : 1];
    std::unique_ptr<std::optional<Value>[]> big;
    std::optional<Value> *at[K];
    Frame(Variables &v, const FrameNames &names) : vars(v) {
        std::optional<Value> *own = inl;
        if (K > inlineMax) { big.reset(new std::optional<Value>[K]); own = big.get(); }
        const std::size_t count = std::min(K, names.names.size());
        for (std::size_t k = 0; k < K; ++k) at[k] = nullptr;
        // Which slots are EXPOSEd names depends only on the body's static ExposeTable when no name was added
        // (PROCEDURE EXPOSE (list) adds them): worked out on the first entry and kept in the FrameNames.
        const ExposedNames &ex = v.exposed;
        const bool keepable = v.outer && ex.n == 0 && ex.extra.empty() && count <= 64;
        bool known = keepable && !ex.table;   // (no table, nothing added: nothing exposed)
        std::uint64_t bits = 0, seen = 0;
        // (kept with the bits: each exposed slot's number in the owner's frame, when the owner is the pool just outside)
        const std::int32_t *ownerSlot = nullptr;
        if (keepable && ex.table && names.exposedFor.load(std::memory_order_acquire) == ex.table) {
            bits = names.exposedBits; known = true;
            const Variables *o = v.outer;
            if (names.exposedOwner && !o->outer && o->frame && o->frameNames == names.exposedOwner) ownerSlot = names.exposedSlot.data();
        }
        // (worked out on the first entry: one level while every exposed slot's owner is v.outer, with a frame)
        bool oneLevel = keepable && !known;
        const FrameNames *recordOwner = nullptr;
        std::vector<std::int32_t> slots;
        if (oneLevel) slots.assign(count, -1);
        for (std::size_t k = 0; k < count; ++k) {
            const char *name = names.names[k];
            const std::size_t len = names.lens[k];
            if (len == 0) continue;
            if (known ? ((bits >> k) & 1u) != 0 : (v.outer && v.isExposed(name, len))) {
                if (keepable) seen |= std::uint64_t{1} << k;
                if (ownerSlot) {
                    const std::int32_t s = ownerSlot[k];
                    at[k] = (s >= 0 && static_cast<std::size_t>(s) < v.outer->frameSize) ? v.outer->frame[s] : nullptr;
                    continue;
                }
                // the owner's (an EXPOSEd object variable is by name; a PROCEDURE EXPOSE name the caller's frame entry)
                const Variables *owner = v.outer;
                while (owner->outer && owner->isExposed(name, len)) owner = owner->outer;
                if (oneLevel) {
                    if (owner != v.outer || !owner->frame || (recordOwner && recordOwner != owner->frameNames)) oneLevel = false;
                    else { recordOwner = owner->frameNames; slots[k] = owner->frameNames->find(name, len); }
                }
                at[k] = frameEntry(*owner, name, len);
                continue;
            }
            at[k] = own + k;
        }
        if (keepable && !known) names.keepExposed(ex.table, seen, oneLevel ? recordOwner : nullptr, std::move(slots));
        // (variables set by name before the frame (the method's arguments): moved into it; no slot has cached them)
        for (auto it = v.begin(); it != v.end();) {
            const int k = names.find(it->first.data(), it->first.size());
            if (k >= 0 && static_cast<std::size_t>(k) < K && at[k] == own + k) { own[k].emplace(std::move(it->second)); it = v.erase(it); }
            else ++it;
        }
        v.frame = at; v.frameOwn = own; v.frameSize = K; v.frameNames = &names;
    }
    ~Frame() { vars.frame = nullptr; vars.frameOwn = nullptr; vars.frameSize = 0; vars.frameNames = nullptr; }
    Frame(const Frame &) = delete;
    Frame &operator=(const Frame &) = delete;
};
// A USE ARG name of a method body, set after its frame (RxHybridCppEmitter): slot k is the frame entry rx::set would
// find (its own, or the owner's for an EXPOSEd name); an EXPOSEd name its owner keeps by name goes through rx::set.
template <std::size_t K> inline void setArgument(Frame<K> &frame, std::size_t k, Variables &vars, const char *name, const Value &value) {
    if (std::optional<Value> *e = frame.at[k]) { if (*e) **e = value; else e->emplace(value); return; }
    set(vars, name, value);
}
// The object variables of a compiled class scope (its EXPOSEd simple names) kept in place, as a frame that lives as long as
// the object: a method's frame finds an EXPOSEd name there (Frame: the owner's frame entry), so it reads and writes the
// object variable directly (a stem: its stem variable; its compound entries stay by name). Names no method of the class
// EXPOSEs stay by name.
template <std::size_t N> struct FieldFrame {
    std::optional<Value> own[N];
    std::optional<Value> *at[N];
    FieldFrame(Variables &fields, const FrameNames &names) {
        for (std::size_t k = 0; k < N; ++k) {
            at[k] = (k >= names.names.size() || names.lens[k] == 0) ? nullptr : own + k;
        }
        fields.frame = at; fields.frameOwn = own; fields.frameSize = N; fields.frameNames = &names;
    }
    // (the values are taken out first, then released: a value's release may run code that looks at this object)
    void clear() {
        std::vector<Value> gone;
        for (auto &v : own) if (v) { gone.push_back(std::move(*v)); v.reset(); }
    }
    FieldFrame(const FieldFrame &) = delete;
    FieldFrame &operator=(const FieldFrame &) = delete;
};
template <std::size_t K, bool Keep = LocalSlots<K>::keepAcrossCalls> struct SlotsKept {
    LocalSlots<K> &table; VarSlot saved[K];
    explicit SlotsKept(LocalSlots<K> &t) : table(t) { std::memcpy(static_cast<void *>(saved), static_cast<const void *>(t.s), sizeof saved); }
    ~SlotsKept() { std::memcpy(static_cast<void *>(table.s), static_cast<const void *>(saved), sizeof saved); }
};
template <std::size_t K> struct SlotsKept<K, false> { explicit SlotsKept(LocalSlots<K> &) {} };
template <std::size_t K> inline SlotsKept<K> keepSlots(LocalSlots<K> &t) { return SlotsKept<K>(t); }
// A stem variable's own entry ("S."), or null: what compiled S.tail checks for its stem object (rx::stemGet1).
#define RX_VSTEM(N) ([&]() -> const ::rx::Value * { static thread_local ::rx::VarSlot _rxSlot; return _rxSlot.find(vars, N); }())
#define RX_VSTEMK(K, N) (_rxL.find(K, vars, N))
#define RX_VGETK(K, N) (_rxL.get(K, vars, N))
#define RX_VREFK(K, N) ([&]() -> const ::rx::Value & { if (const ::rx::Value *_rxP = _rxL.find(K, vars, N)) return *_rxP; static thread_local ::rx::Value _rxUnset = ::rx::Value::string(std::string()); _rxUnset = _rxL.get(K, vars, N); return _rxUnset; }())
#define RX_VTAILK(K, N) ([&]() -> const ::rx::Value & { if (const ::rx::Value *_rxP = _rxL.find(K, vars, N)) return *_rxP; static thread_local ::rx::Value _rxName = ::rx::Value::string(N); return _rxName; }())
#define RX_VSETK(K, N, ...) (_rxL.set(K, vars, N, __VA_ARGS__))

// USE ARG drops an omitted target instead of assigning the empty string;
// PARSE ARG deliberately has different missing-argument semantics.
inline void useArgument(Variables &vars, const std::vector<Value> &args,
                        const std::string &name, std::size_t index) {
    if (index >= args.size()) drop(vars, name);
    else set(vars, name, args[index]);
}
// SYNTAX conditions: RAISE SYNTAX / runtime errors, trapped by SIGNAL ON SYNTAX.
// ooRexx 5.3 quirk (verified): a plain RAISE SYNTAX (no RETURN option) raised inside an internal
// routine is NOT trapped by SIGNAL ON SYNTAX of any internal routine; only the program's top-level
// trap sees it. RAISE ... RETURN is trapped locally. Genuine runtime errors are trapped by the nearest trap.
struct SyntaxCondition : std::runtime_error {
    std::string code;
    bool skipInternalTraps;
    std::vector<Value> substitutions;   // RAISE SYNTAX ... ARRAY/ADDITIONAL values, kept for the interpreter's message
    std::shared_ptr<ObjectDispatch> conditionObject;   // the interpreter's condition object, when it raised the error
    bool ported = false;   // raised by a ported built-in with the interpreter's code and substitutions: not re-run there
    std::size_t line = 0;  // the line of the clause that raised it, when that is not where it is taken (a RAISE without
                           // RETURN in an internal routine: its POSITION is the RAISE's, trunk r13900, bug #2214)
    std::shared_ptr<TraceFrames> frames;   // the compiled code running when it was raised, for its TRACEBACK
    const void *leaving = nullptr;   // the top-level activation's MethodTraps it leaves untrapped (RAISE PROPAGATE below)
    bool propagated = false;   // RAISE PROPAGATE: its POSITION is the clause's that takes it (Activity::reraiseException)
    SyntaxCondition(std::string c, const std::string &text, bool skip)
        : std::runtime_error("Error " + c + ": " + text), code(std::move(c)), skipInternalTraps(skip), frames(liveFrames()) {}
};
// Activity::checkStackSpace: error 11.1 when the C stack is down to errorRecoveryStack bytes above its base
// (SysActivity::getStackBase: the thread's stack attributes, pthread_getattr_np), checked where the interpreter checks
// it: on each internal call (RexxInstructionCall::execute, RexxCode::call). Compiled code calls itself in C++, so
// without it a deep recursion overflowed the stack (SIGSEGV) where the interpreter raises 11.1. The depth at which
// it is raised differs: a compiled call level takes more C stack than an interpreted one.
inline char *stackLimit() {
#if defined(__GLIBC__)
    thread_local char *const limit = []() -> char * {
        pthread_attr_t attrs;
        if (pthread_getattr_np(pthread_self(), &attrs) != 0) return nullptr;
        void *base = nullptr;
        std::size_t size = 0;
        const int rc = pthread_attr_getstack(&attrs, &base, &size);
        pthread_attr_destroy(&attrs);
        if (rc != 0 || base == nullptr) return nullptr;
        constexpr std::size_t errorRecoveryStack = 1024 * (32 + (4 * sizeof(void *)));   // Activity.hpp
        return static_cast<char *>(base) + errorRecoveryStack;
    }();
    return limit;
#else
    return nullptr;
#endif
}
inline void checkStackSpace() {
    char probe;
    char *const limit = stackLimit();
    if (limit != nullptr && &probe < limit)
        throw SyntaxCondition("11.1", "Insufficient control stack space; cannot continue execution.", false);
}
[[noreturn]] inline void raiseAddressName(const std::string &name) {
    SyntaxCondition e("29.1", "Environment name exceeds 250 characters; found \"" + name + "\"", false);
    e.substitutions = {Value::string("250"), Value::string(name)};
    throw e;
}
[[noreturn]] inline void raiseTraceDebug() {
    throw SyntaxCondition("24.901", "Numeric TRACE requests are valid only from interactive debugging", false);
}
// SIGNAL label in compiled code: leaves every active loop of the activation, as Rexx does.
struct SignalJump { int target; std::size_t line; };
struct ProgramExit { int code; };
// EXIT inside an internal routine of a compiled method leaves the method (with its value, or no result).
struct MethodExit { std::optional<Value> value; };
// A flag set for a scope and given back after it (compiled internal calls: _rxExitByReturn).
struct FlagScope {
    bool &flag; bool saved;
    FlagScope(bool &f, bool v) : flag(f), saved(f) { f = v; }
    ~FlagScope() { flag = saved; }
    FlagScope(const FlagScope &) = delete;
    FlagScope &operator=(const FlagScope &) = delete;
};
// The interpreter's process status for an uncaught SYNTAX error is 256 minus the error number
// (98 -> 158, 42 -> 214, 93 -> 163).  Runtime errors that carry no "Error N" prefix keep status 2.
inline int uncaughtStatus(const std::string &what) {
    if (what.compare(0, 6, "Error ") == 0) {
        const int n = std::atoi(what.c_str() + 6);
        if (n > 0 && n < 100) return (256 - n) & 255;
    }
    return 2;
}           // EXIT executed inside an internal routine
// RAISE ... ADDITIONAL(value): an array's items, or a string's lines (the interpreter applies MAKEARRAY).
// (an array item left out, as the object bridge has it: rx::omittedArgument)
inline Value (*&omittedItemHook())() { static Value (*hook)() = nullptr; return hook; }
inline std::vector<Value> additionalItems(const Value &v) {
    std::vector<Value> out;
    if (v.isObject()) {
        // (RexxObject::requestArray; what has no array form, or one of several dimensions: 98.939)
        auto wrong = [] { return SyntaxCondition("98.939", "Additional information for SYNTAX errors must be a single-dimensional array of values.", false); };
        auto number = [](const MessageResult &n) { return n && !n->isObject() ? std::stol(n->bytes.str()) : 0L; };
        if (dynamic_cast<NilObject *>(v.object.get())) throw wrong();
        MessageResult items;
        MessageResult array = v.object->sendMessage("HASMETHOD", {Value::string("DIMENSION")});
        if (array && !array->isObject() && array->bytes == "1") items = v;   // (itself: MAKEARRAY of an array closes its gaps)
        else {
            try { items = v.object->sendMessage("MAKEARRAY", {}); }
            catch (const NoMethod &) { throw wrong(); }
        }
        if (!items || !items->isObject()) throw wrong();
        const long count = number(items->object->sendMessage("ITEMS", {}));
        if (number(items->object->sendMessage("DIMENSION", {})) > 1) throw wrong();
        const long last = number(items->object->sendMessage("SIZE", {}));
        for (long i = 1; i <= last; ++i) {
            const Value at = Value::string(std::to_string(i));
            if (count != last) {   // (an item left out: nothing to put in the message)
                MessageResult there = items->object->sendMessage("HASINDEX", {at});
                if (!there || there->isObject() || there->bytes != "1") { out.push_back(omittedItemHook() ? omittedItemHook()() : Value::string("")); continue; }
            }
            MessageResult item = items->object->sendMessage("[]", {at});
            out.push_back(item ? *item : Value::string(""));
        }
        return out;
    }
    const std::string_view s = v.bytes.view();
    std::size_t start = 0;
    while (start <= s.size()) {
        std::size_t nl = s.find('\n', start);
        std::string line(s.substr(start, nl == std::string::npos ? std::string::npos : nl - start));
        if (!line.empty() && line.back() == '\r') line.pop_back();
        if (nl == std::string::npos) { if (!line.empty() || out.empty()) out.push_back(Value::string(line)); break; }
        out.push_back(Value::string(line));
        start = nl + 1;
    }
    return out;
}
// RAISE of a condition other than SYNTAX: the activation ends and the condition is raised in its caller.
struct RaiseToCaller {
    std::string name;
    std::optional<Value> rc, description, additional, result;
    bool exitForm = false;    // RAISE without RETURN (EXIT): an internal routine's ends the method / routine (raiseExit)
    bool exitKeyword = false; // RAISE ... EXIT written (RaiseInstruction raise_exit): checked against a FINALLY clause
    bool delivered = false;   // reached the caller, which traps it (raisedInCaller)
    // an untrapped HALT / NOMETHOD that becomes its error (4.1, 97.1, 97.5) in the method, routine or program, once the
    // internal routines in between are left (RexxActivation::raiseExit with raiseBecomesError, trunk r13762)
    bool becomesError = false;
    std::shared_ptr<TraceFrames> frames = liveFrames();   // the compiled code running at the RAISE, for the TRACEBACK
    std::shared_ptr<ObjectDispatch> object;   // RAISE PROPAGATE: the condition object, the one that was being handled
};
// THROW of a condition other than SYNTAX (RFE #31, trunk r13547+), or one the interpreter threw: raised where it was
// thrown, it goes from caller to caller until a CATCH clause or a SIGNAL ON trap takes it, as a SYNTAX error does
// (Activity::throwCondition); CALL ON never takes it. Not a std::exception: nothing that turns those into errors stops
// it. object: the interpreter's condition object (THROWN .true); origin: the MethodTraps of the activation that threw
// it and of the code that called it, as far as it is an internal routine (levels: a block there takes it on the level
// of the THROW, RexxActivation::trap through catchAncestor; anything else sees PROPAGATED .true); none when it came
// from the interpreter, which keeps PROPAGATED itself.
struct ThrownCondition {
    std::string name;
    std::shared_ptr<ObjectDispatch> object;
    std::vector<const void *> levels;
};
// RAISE SYNTAX expr: Interpreter::messageNumber - major 1..99, minor 0..999 (else 33.904); the code is major.minor.
// exitForm (no RETURN): from an internal routine the error is raised in the method / routine / program (raiseExit),
// so only that level's trap sees it.
[[noreturn]] inline void raiseSyntaxCode(const Value &code, const std::vector<Value> &args, bool exitForm = false, std::size_t line = 0) {
    auto bad = []() { throw SyntaxCondition("33.904", "Incorrect expression result following SYNTAX keyword of RAISE instruction", false); };
    if (code.isObject()) bad();
    const std::string c = code.bytes.str();
    const std::size_t dot = c.find('.');
    auto whole = [](const std::string &t, long &out) {
        std::size_t i = 0, n = t.size();
        while (i < n && t[i] == ' ') ++i;
        while (n > i && t[n - 1] == ' ') --n;
        if (i == n || n - i > 9 || t.find_first_not_of("0123456789", i) < n) return false;
        out = std::stol(t.substr(i, n - i));
        return true;
    };
    long major = 0, minor = 0;
    if (!whole(c.substr(0, dot), major) || major < 1 || major >= 100) bad();
    if (dot != std::string::npos && (!whole(c.substr(dot + 1), minor) || minor < 0 || minor >= 1000)) bad();
    SyntaxCondition condition(std::to_string(major) + "." + std::to_string(minor), std::string(), exitForm);
    condition.substitutions = args;
    condition.line = line;
    throw condition;
}
[[noreturn]] inline void raiseSyntax(const std::string &code, const std::vector<Value> &args, bool localTrap) {
    std::string text;
    for (std::size_t i = 0; i < args.size(); ++i) { if (i) text += ' '; text += args[i].bytes; }
    SyntaxCondition condition(code, text, !localTrap);
    condition.substitutions = args;
    throw condition;
}
struct TrapState {
    bool syntaxOn = false;
    std::string syntaxLabel;
    bool novalueOn = false;
    std::string novalueLabel;
    TrapState() = default;
    TrapState(const TrapState &) = delete;
    TrapState &operator=(const TrapState &) = delete;
    ~TrapState() { ThreadState &t = threadState(); if (t.novalueArmed == &novalueOn) t.novalueArmed = nullptr; }
    void on(const std::string &condition, const std::string &label) {
        if (condition == "SYNTAX") { syntaxOn = true; syntaxLabel = label; }
        if (condition == "NOVALUE") { novalueOn = true; novalueLabel = label; threadState().novalueArmed = &novalueOn; }
    }
    void off(const std::string &condition) {
        if (condition == "SYNTAX") syntaxOn = false;
        if (condition == "NOVALUE") { novalueOn = false; ThreadState &t = threadState(); if (t.novalueArmed == &novalueOn) t.novalueArmed = nullptr; }
    }
    // Rexx disables the trap when it fires.
    bool take(std::string &label, const std::exception &error, bool topLevel) {
        if (dynamic_cast<const NoValueCondition *>(&error)) {
            if (!novalueOn) return false;
            novalueOn = false; { ThreadState &t = threadState(); if (t.novalueArmed == &novalueOn) t.novalueArmed = nullptr; }
            label = novalueLabel; return true;
        }
        if (!syntaxOn) return false;
        const auto *raised = dynamic_cast<const SyntaxCondition *>(&error);
        if (raised && raised->skipInternalTraps && !topLevel) return false;
        syntaxOn = false; label = syntaxLabel; return true;
    }
};
// A trapped SYNTAX condition sets RC to the error number (the part before the period), as the interpreter does.
inline void setSyntaxTrapRc(Variables &vars, const std::exception &error) {
    const auto *raised = dynamic_cast<const SyntaxCondition *>(&error);
    if (!raised) return;
    const std::string &c = raised->code;
    const std::size_t dot = c.find('.');
    if (dot == std::string::npos || dot == 0 || c.find_first_not_of("0123456789.") != std::string::npos) return;
    set(vars, "RC", Value::number(c.substr(0, dot)));
}
// USE STRICT ARG: exact argument-count contract (ooRexx 5.3 Error 40.3 / 40.4);
// optional arguments carry a constant default.
struct StrictArg { const char *name; bool required; const char *defaultValue; };
inline void useStrictArguments(Variables &vars, const std::vector<Value> &args,
                               const std::string &routine, std::initializer_list<StrictArg> spec) {
    std::size_t minimum = 0;
    for (const auto &a : spec) if (a.required) ++minimum;
    if (args.size() < minimum)
        throw std::runtime_error("Error 40.3: Not enough arguments in invocation of " + routine +
                                 "; minimum expected is " + std::to_string(minimum) + ".");
    if (args.size() > spec.size())
        throw std::runtime_error("Error 40.4: Too many arguments in invocation of " + routine +
                                 "; maximum expected is " + std::to_string(spec.size()) + ".");
    std::size_t i = 0;
    for (const auto &a : spec) {
        if (i < args.size()) set(vars, a.name, args[i]);
        else set(vars, a.name, Value::string(a.defaultValue));
        ++i;
    }
}
#include "rx_rexx_number.hpp"
#include "rx_compound_symbols.hpp"
#include "rx_parse_template.hpp"
#include "rx_parse_context.hpp"
inline Value add(const Value &a, const Value &b) {
    std::int64_t out;
    if (__builtin_add_overflow(integer(a), integer(b), &out)) throw std::runtime_error("integer overflow in +");
    return fromInteger(out);
}
inline Value sub(const Value &a, const Value &b) {
    std::int64_t out;
    if (__builtin_sub_overflow(integer(a), integer(b), &out)) throw std::runtime_error("integer overflow in -");
    return fromInteger(out);
}
inline Value mul(const Value &a, const Value &b) {
    std::int64_t out;
    if (__builtin_mul_overflow(integer(a), integer(b), &out)) throw std::runtime_error("integer overflow in *");
    return fromInteger(out);
}
// Strict decimal conversion for numeric result comparison and division.
// Never silently interpret a nonnumeric Rexx symbol as zero.
inline bool tryDecimal(const Value &v, long double &out) {
    if (v.isObject()) return false;
    const std::string s = trim(v.bytes);
    if (s.empty()) return false;
    bool seenDigit = false, seenDot = false, seenExp = false;
    std::size_t i = 0;
    if (s[i] == '+' || s[i] == '-') ++i;
    for (; i < s.size(); ++i) {
        char c = s[i];
        if (c >= '0' && c <= '9') { seenDigit = true; continue; }
        if (c == '.' && !seenDot && !seenExp) { seenDot = true; continue; }
        if ((c == 'e' || c == 'E') && !seenExp && seenDigit) {
            seenExp = true;
            if (i + 1 < s.size() && (s[i + 1] == '+' || s[i + 1] == '-')) ++i;
            if (i + 1 >= s.size() || s[i + 1] < '0' || s[i + 1] > '9') return false;
            continue;
        }
        return false;
    }
    if (!seenDigit) return false;
    errno = 0;
    char *end = nullptr;
    out = std::strtold(s.c_str(), &end);
    return errno != ERANGE && end && *end == '\0' && std::isfinite(out);
}
// This deliberately narrow division adapter rounds results to the default
// nine significant digits. ooRexx's full decimal arithmetic still requires
// an arbitrary-precision decimal backend and context propagation.
inline Value divide(const Value &a, const Value &b) {
    long double av, bv;
    if (!tryDecimal(a, av) || !tryDecimal(b, bv))
        throw std::runtime_error("division requires numeric operands");
    if (bv == 0.0L) throw SyntaxCondition("42.3", "Arithmetic overflow; divisor must not be zero", false);
    const long double quotient = av / bv;
    if (!std::isfinite(quotient)) throw std::runtime_error("division overflow");
    std::ostringstream out;
    out << std::setprecision(9) << quotient;
    return Value::number(out.str());
}
inline int exitCode(const Value &v) {
    const std::int64_t result = integer(v);
    if (result < std::numeric_limits<int>::min() || result > std::numeric_limits<int>::max())
        throw std::runtime_error("EXIT status outside native integer range");
    return static_cast<int>(result);
}
// A return from a top-level interpreted program may be a string value.
// The ooRexx CLI maps a non-numeric string return to process status zero.
// This does NOT model object-returning routine/method calls.
inline int programReturnCode(const Value &v) {
    std::int64_t code = 0;
    if (!tryInteger(v, code)) return 0;
    return exitCode(v);
}
inline Value neg(const Value &a) { return sub(fromInteger(0), a); }
inline Value pos(const Value &a) { return fromInteger(integer(a)); }
inline Value compare(const Value &a, const std::string &op, const Value &b) {
    // A built-in string cannot silently compare an unconverted object pointer.
    // Object-to-string coercion will be a separately implemented ruleset.
    if (a.isObject() || b.isObject())
        throw std::runtime_error("built-in/object comparison not implemented");
    if (op == "==") return fromInteger(a.bytes == b.bytes);
    if (op == "\\==") return fromInteger(a.bytes != b.bytes);
    std::int64_t ai, bi;
    long double ad, bd;
    int rel;
    if (tryInteger(a, ai) && tryInteger(b, bi)) rel = (ai > bi) - (ai < bi);
    else if (tryDecimal(a, ad) && tryDecimal(b, bd))
        rel = (ad > bd) - (ad < bd);
    else {
        // Non-strict: blanks/tabs stripped, then the shorter string padded with blanks (as the interpreter).
        std::string as = trim(a.bytes), bs = trim(b.bytes);
        if (as.size() < bs.size()) as.append(bs.size() - as.size(), ' ');
        else if (bs.size() < as.size()) bs.append(as.size() - bs.size(), ' ');
        rel = (as > bs) - (as < bs);
    }
    if (op == "=") return fromInteger(rel == 0);
    if (op == "\\=" || op == "<>" || op == "><") return fromInteger(rel != 0);
    if (op == "<") return fromInteger(rel < 0);
    if (op == "<=") return fromInteger(rel <= 0);
    if (op == ">") return fromInteger(rel > 0);
    if (op == ">=") return fromInteger(rel >= 0);
    throw std::runtime_error("compiler bug: unsupported comparison operator");
}
// Exact quoted operator selectors, e.g. x~'='(y), use the same virtual
// operator dispatch as infix expression syntax. The unquoted x~=(y) is not
// valid ooRexx syntax in the reference interpreter (selector must be named).
inline Value sendBinary(const Value &lhs, const std::string &selector, const Value &rhs);
// Standalone ooRexx message instructions set RESULT, or DROP it if the
// called method returns no value. In expressions, no result is an error.
// Cascade (~~) is always the receiver object, even for a no-result method.
// The caller's local variables own RESULT; no global interpreter state.
// With a host interpreter (library mode) a string message the native subset does not cover goes to the interpreter's own String class.
using StringMessageFallback = MessageResult (*)(const Value &, const std::string &, const std::vector<Value> &);
inline StringMessageFallback &stringMessageFallback() { static StringMessageFallback f = nullptr; return f; }
inline MessageResult sendStringBuiltin(const Value &receiver, const std::string &selector, const std::vector<Value> &args);
using StringMessageExtension = std::optional<MessageResult> (*)(const Value &, const std::string &, const std::vector<Value> &);
inline StringMessageExtension &stringBifExtension() { static StringMessageExtension f = nullptr; return f; }
inline StringMessageExtension &stringHostExtension() { static StringMessageExtension f = nullptr; return f; }
// ::REQUIRES "x" LIBRARY for a library that declares native classes: loaded by the hosted interpreter when it is linked.
using ClassLibraryLoader = bool (*)(const std::string &);
inline ClassLibraryLoader &classLibraryLoader() { static ClassLibraryLoader f = nullptr; return f; }
inline MessageResult sendMessage(const Value &receiver, const std::string &selector,
                                 const std::vector<Value> &args) {
    if (receiver.isObject()) return receiver.object->sendMessage(selector, args);
    // Library mode: the interpreter is the authority for String methods (native exact paths first, in the hook); no throw-and-retry.
    if (stringMessageFallback()) return stringMessageFallback()(receiver, selector, args);
    return sendStringBuiltin(receiver, selector, args);
}
inline MessageResult sendStringBuiltin(const Value &receiver, const std::string &selector,
                                       const std::vector<Value> &args) {
    const std::string_view s = receiver.bytes.view();
    if (args.size() == 1 &&
        (rx::eqLit(selector, "+") || rx::eqLit(selector, "-") || rx::eqLit(selector, "*") || rx::eqLit(selector, "/") ||
         rx::eqLit(selector, "=") || rx::eqLit(selector, "\\=") || rx::eqLit(selector, "==") || rx::eqLit(selector, "\\==") ||
         rx::eqLit(selector, "<>") || rx::eqLit(selector, "><") || rx::eqLit(selector, "<") || rx::eqLit(selector, ">") ||
         rx::eqLit(selector, "<=") || rx::eqLit(selector, ">=")))
        return sendBinary(receiver, selector, args.front());
    if (rx::eqLit(selector, "COPIES") && args.size() == 1) {
        const auto repetitions = integer(args[0]);
        if (repetitions < 0 || repetitions > 1000000 ||
            (!s.empty() && static_cast<std::size_t>(repetitions) > (1 << 24) / s.size()))
            throw std::runtime_error("COPIES count exceeds native limit");
        std::string out;
        out.reserve(s.size() * static_cast<std::size_t>(repetitions));
        for (std::int64_t i = 0; i < repetitions; ++i) out += s;
        return Value::string(out);
    }
    if (rx::eqLit(selector, "LENGTH") && args.empty()) return fromInteger(static_cast<std::int64_t>(s.size()));
    if (rx::eqLit(selector, "REVERSE") && args.empty())
        return Value::string(std::string(s.rbegin(), s.rend()));
    if ((rx::eqLit(selector, "UPPER") || rx::eqLit(selector, "LOWER")) && args.empty()) {
        std::string output(s);
        // Deliberately ASCII-only; locale-sensitive mappings are not yet qualified.
        for (char &ch : output) {
            unsigned char c = static_cast<unsigned char>(ch);
            if (rx::eqLit(selector, "UPPER") && c >= 'a' && c <= 'z') ch = static_cast<char>(c - 32);
            if (rx::eqLit(selector, "LOWER") && c >= 'A' && c <= 'Z') ch = static_cast<char>(c + 32);
        }
        return Value::string(output);
    }
    if (rx::eqLit(selector, "COPIES") && args.size() == 1) {
        auto n = integer(args[0]);
        if (n < 0 || (n > 0 && static_cast<std::uint64_t>(n) >
            std::numeric_limits<std::size_t>::max() / (s.empty() ? 1 : s.size())))
            throw std::runtime_error("COPIES argument outside supported range");
        std::string output;
        output.reserve(s.size() * static_cast<std::size_t>(n));
        for (std::int64_t i = 0; i < n; ++i) output += s;
        return Value::string(output);
    }
    if (rx::eqLit(selector, "SUBSTR") && (args.size() == 1 || args.size() == 2)) {
        auto start = integer(args[0]);
        if (start < 1) throw std::runtime_error("SUBSTR position must be positive");
        std::size_t offset = static_cast<std::uint64_t>(start) > s.size()
            ? s.size() : static_cast<std::size_t>(start - 1);
        if (args.size() == 1) return Value::string(s.substr(offset));
        auto count = integer(args[1]);
        if (count < 0) throw std::runtime_error("SUBSTR length must be nonnegative");
        // Basic in-range subset only; pad semantics are a future rule.
        if (static_cast<std::uint64_t>(count) > s.size() - offset)
            throw std::runtime_error("SUBSTR padding semantics not implemented");
        return Value::string(s.substr(offset, static_cast<std::size_t>(count)));
    }
    // String methods the native subset lacks: the BIF of the same name (when linked), then the hosted interpreter's
    // own String class (when linked). Each returns nullopt when it does not handle the message.
    if (stringBifExtension())
        if (auto r = stringBifExtension()(receiver, selector, args)) return std::move(*r);
    if (stringHostExtension())
        if (auto r = stringHostExtension()(receiver, selector, args)) return std::move(*r);
    throw std::runtime_error("unsupported string message: " + selector);
}
inline Value messageValue(const Value &receiver, const std::string &selector,
                          const std::vector<Value> &args, bool cascade) {
    MessageResult outcome = sendMessage(receiver, selector, args);
    if (cascade) return receiver;
    if (!outcome) {
        // Error 91.999 (Error_No_result_object_message), as the interpreter reports a message used for its value
        SyntaxCondition e("91.999", "Message \"" + selector + "\" did not return a result", false);
        e.substitutions.push_back(Value::string(selector));
        throw e;
    }
    return std::move(*outcome);
}
// A plain count: a whole number of at most 9 digits written as its digits alone, or kept in that numeric form.
inline bool plainCount(const Value &v, std::size_t &out) {
    if (v.isObject()) return false;
    // a whole number whose characters are exactly its coefficient's digits (an arithmetic result, kept as its numeric
    // form): the same test on the number, without writing the characters
    const NumCache &nc = v.bytes.numCache();
    constexpr std::uint32_t wholeCanonical = NumCache::known | NumCache::integer | NumCache::canonical;
    if ((nc.meta.load(std::memory_order_acquire) & wholeCanonical) == wholeCanonical) {
        const std::int64_t c = nc.coef.load(std::memory_order_relaxed);
        if (c < 0 || c > 999999999) return false;   // (a '-', or more than 9 digits)
        out = static_cast<std::size_t>(c);
        return true;
    }
    const std::string_view t = v.bytes.view();
    if (t.empty() || t.size() > 9) return false;
    std::size_t n = 0;
    for (const char ch : t) {
        if (ch < '0' || ch > '9') return false;
        n = n * 10 + static_cast<std::size_t>(ch - '0');
    }
    out = n;
    return true;
}
// x~SUBSTR(n[, length]) and x~LENGTH with the literal selector (rules/ExprMessage.cls): a string receiver with plain counts inside
// its length is answered here, as the standalone subset (sendStringBuiltin) and the library hook (hostStringBif, quickStringBif)
// both answer it; any other receiver or shape (an object, padding, a non-plain count) is the message, unchanged.
inline Value sendSubstr(const Value &receiver, const Value &position, const Value *length) {
    if (!receiver.isObject()) {
        const std::string_view s = receiver.bytes.view();
        std::size_t n = 0, len = 0;
        if (plainCount(position, n) && n >= 1 && n - 1 <= s.size()) {
            if (!length) return Value::string(std::string(s.substr(n - 1)));
            if (plainCount(*length, len) && len <= s.size() - (n - 1)) return Value::string(std::string(s.substr(n - 1, len)));
        }
    }
    static const std::string selector("SUBSTR");
    std::vector<Value> args;
    args.reserve(length ? 2 : 1);
    args.push_back(position);
    if (length) args.push_back(*length);
    return messageValue(receiver, selector, args, false);
}
inline Value sendLength(const Value &receiver) {
    if (!receiver.isObject()) return fromInteger(static_cast<std::int64_t>(receiver.bytes.view().size()));
    static const std::string selector("LENGTH");
    return messageValue(receiver, selector, std::vector<Value>(), false);
}
// x~CONTAINS(needle) and x~ISA(class) with the literal selector (rules/ExprMessage.cls), and string[i] (indexValue): with a
// host interpreter (library mode) a string receiver is answered here exactly as the library hook's own paths answer it
// (rx_bif_integration.hpp quickStringMethod: CONTAINS of a plain needle from the start, [] of a plain position, ISA of a
// class already asked about), without the hook's selector tests; any other receiver or shape, or standalone, is the message.
// "1" or "0" made as a number, its characters written when read (rx_rexx_number.hpp truthValue, as a comparison makes it)
inline Value truthOf(bool b) {
    return Value(Value::PendingTag{}, b ? 1 : 0, NumCache::known | NumCache::decimal | NumCache::integer | (128u << 8));
}
inline Value sendContains(const Value &receiver, const Value &needle) {
    if (!receiver.isObject() && !needle.isObject() && stringMessageFallback()) {
        const std::string_view s = receiver.bytes.view(), n = needle.bytes.view();
        if (s.empty() || n.empty() || n.size() > s.size()) return truthOf(false);
        return truthOf(std::search(s.begin(), s.end(), n.begin(), n.end()) != s.end());
    }
    static const std::string selector("CONTAINS");
    std::vector<Value> args;
    args.push_back(needle);
    return messageValue(receiver, selector, args, false);
}
// (set by the library hook: a string's ISA of a class object it has answered before; nullopt: not known yet)
inline std::optional<bool> (*&stringIsAKnown())(const Value &) { static std::optional<bool> (*f)(const Value &) = nullptr; return f; }
inline Value sendIsA(const Value &receiver, const Value &cls) {
    if (!receiver.isObject() && cls.isObject() && stringMessageFallback() && stringIsAKnown())
        if (const std::optional<bool> known = stringIsAKnown()(cls)) return truthOf(*known);
    static const std::string selector("ISA");
    std::vector<Value> args;
    args.push_back(cls);
    return messageValue(receiver, selector, args, false);
}
// receiver[index] (one index): the object's own answer when it has one (ObjectDispatch::indexAt), else the message.
inline Value indexValue(const Value &receiver, const Value &index) {
    const Value *slot = nullptr;
    if (receiver.isObject() && receiver.object->indexAt(index, slot)) return slot ? *slot : nil();
    // a string's [] of a plain position (library mode): its character, the null string past the end (String [])
    std::size_t n = 0;
    if (!receiver.isObject() && stringMessageFallback() && plainCount(index, n) && n >= 1) {
        const std::string_view s = receiver.bytes.view();
        return Value::string(n > s.size() ? std::string_view() : s.substr(n - 1, 1));
    }
    static const std::string selector("[]");
    std::vector<Value> args;
    args.push_back(index);
    return messageValue(receiver, selector, args, false);
}
// receiver[index] = value (one index): []=(value, index), the same way.
inline void indexAssign(const Value &receiver, Value value, const Value &index) {
    if (receiver.isObject() && receiver.object->indexPut(value, index)) return;
    static const std::string selector("[]=");
    std::vector<Value> args;
    args.reserve(2);
    args.push_back(std::move(value));
    args.push_back(index);
    (void)sendMessage(receiver, selector, args);
}
inline void messageInstruction(Variables &vars, const Value &receiver,
                               const std::string &selector, const std::vector<Value> &args,
                               bool cascade) {
    const MessageResult outcome = sendMessage(receiver, selector, args);
    if (cascade) { set(vars, "RESULT", receiver); return; }
    if (outcome) set(vars, "RESULT", *outcome);
    else drop(vars, "RESULT");
}
// Constrained native Rexx BIF adaptor.  This is deliberately not std::abs:
// it preserves Rexx Value objects and refuses numerics outside the qualified
// signed-64-bit subset.  Decimal/NUMERIC contexts require a separate backend.
inline MessageResult callBuiltin(const std::string &name, const std::vector<Value> &args) {
    if (args.size() != 1) throw std::runtime_error("built-in argument count invalid: " + name);
    if (eqLit(name, "ABS")) {
        const auto n = integer(args[0]);
        if (n == std::numeric_limits<std::int64_t>::min())
            throw std::runtime_error("ABS integer overflow: decimal arithmetic not implemented");
        const std::int64_t magnitude = n < 0 ? -n : n;
        // Under the default NUMERIC DIGITS 9 context, values beyond nine
        // significant integer digits may round or be formatted in exponent
        // form.  Refuse them until a real decimal-context backend exists.
        if (magnitude > 999999999)
            throw std::runtime_error("ABS exceeds supported NUMERIC DIGITS 9 integer subset");
        return fromInteger(magnitude);
    }
    if (eqLit(name, "LENGTH")) {
        if (args[0].isObject())
            throw std::runtime_error("LENGTH object argument requires interpreter dispatch");
        if (args[0].bytes.size() > static_cast<std::size_t>(std::numeric_limits<std::int64_t>::max()))
            throw std::runtime_error("LENGTH outside supported range");
        return fromInteger(static_cast<std::int64_t>(args[0].bytes.size()));
    }
    throw std::runtime_error("unsupported Rexx built-in: " + name);
}
// CALL sets RESULT in the current invocation frame.  An absent return
// drops it; an actual .nil or empty-string return would NOT be absence.
inline void callInstruction(Variables &vars, const std::string &name,
                            const std::vector<Value> &args) {
    MessageResult returned = callBuiltin(name, args);
    if (returned) set(vars, "RESULT", *returned);
    else drop(vars, "RESULT");
}
// A CALL instruction updates RESULT, while an expression-level routine call
// does not. This deliberately uses the current variables pool as specified
// for internal routines without PROCEDURE.
inline void callInternalInstruction(Variables &vars, RoutineRegistry &registry,
                                    const std::string &name, const std::vector<Value> &args) {
    auto result = invokeInternal(vars, registry, name, args);
    if (result) set(vars, "RESULT", *result);
    else drop(vars, "RESULT");
}
// Expression-level BIF dispatch never changes RESULT.
inline Value builtinValue(const std::string &name, const std::vector<Value> &args) {
    MessageResult returned = callBuiltin(name, args);
    if (!returned) throw std::runtime_error("function " + name + " returned no result");
    return *returned;
}
inline bool condition(const Value &v);
/* Rexx numeric context default is DIGITS 9. No general decimal context has
   been implemented here; do not mistake wide C++ integer division for Rexx %. */
inline Value logicalOr(const Value &lhs, const Value &rhs) {
    // Evaluate and validate BOTH operands, even if the left operand is true.
    const bool left = condition(lhs);
    const bool right = condition(rhs);
    return fromInteger(left || right ? 1 : 0);
}
// Operator dispatch on the selector bytes (switch on the first character), no string temporaries.
// ooRexx REQUEST('STRING'): an object used where a string is needed answers MAKESTRING, else its STRING method.
// RexxObject::requestString: MAKESTRING when the object has it; otherwise STRING, and the NOSTRING condition is raised
// in the running activation (trapped there, or ignored: noStringHook).
inline void (*&noStringHook())(const Value &text, const Value &object) { static void (*hook)(const Value &, const Value &) = nullptr; return hook; }
// An answer of STRING that is an Array or a MutableBuffer converts as it is (primitiveMakeString): the native library
// lane installs the test (rx::primitiveStringAnswer).
inline std::optional<Value> (*&primitiveStringAnswerHook())(const Value &answer) { static std::optional<Value> (*hook)(const Value &) = nullptr; return hook; }
// RexxInternalObject::requestString (trunk r13624, bug #1743): STRING's answer must have a string value; when it has
// none (no answer, .nil, a Directory, the object itself), the default STRING is used, which is OBJECTNAME's answer,
// and the default name when that has none either. The conversion always ends in a string and raises no error.
inline Value stringAnswerOrDefault(const MessageResult &answer, const Value &receiver) {
    if (answer && !answer->isObject()) return *answer;
    if (answer && !answer->object->isNilObject()) {
        if (primitiveStringAnswerHook())
            if (std::optional<Value> s = primitiveStringAnswerHook()(*answer)) return *s;
        // an object of a class that is not built in converts when REQUEST('STRING') does (one level: makeString)
        if (answer->object->notBaseClass()) {
            MessageResult m = answer->object->sendMessage("REQUEST", {Value::string("STRING")});
            if (m && !m->isObject()) return *m;
        }
    }
    MessageResult name = receiver.object->sendMessage("OBJECTNAME", {});
    if (name && !name->isObject()) return *name;
    MessageResult fallback = receiver.object->sendMessage("DEFAULTNAME", {});
    if (fallback && !fallback->isObject()) return *fallback;
    throw std::runtime_error("object has no string value");
}
inline Value requestString(const Value &v) {
    if (!v.isObject()) return v;
    MessageResult r;
    const ObjectDispatch::StringBy by = v.object->stringBy();
    bool viaString = v.object->noMakeString() || by == ObjectDispatch::StringBy::String;
    // REQUEST and MAKESTRING can be redefined: no answer, or an answer with no string value, did not convert (r13624)
    if (by == ObjectDispatch::StringBy::Request || v.object->requestsString()) {
        r = v.object->sendMessage("REQUEST", {Value::string("STRING")});
        if (!r || r->isObject()) { r = v.object->sendMessage("STRING", {}); viaString = true; }
    }
    else if (viaString) r = v.object->sendMessage("STRING", {});
    else {
        try { const AskingString asking; r = v.object->sendMessage("MAKESTRING", {}); }
        catch (const NoMethod &) { r = v.object->sendMessage("STRING", {}); viaString = true; }
        if (!viaString && (!r || r->isObject())) { r = v.object->sendMessage("STRING", {}); viaString = true; }
    }
    Value text = viaString ? stringAnswerOrDefault(r, v) : *r;
    if (viaString && noStringHook()) noStringHook()(text, v);
    return text;
}
inline Value sendBinaryOp(const Value &lhs, const char *sel, std::size_t n, const Value &rhs,
                          const ActivationNumeric &numeric) {
    // (the receiver held while its method runs: an operand may be a variable's value read in place, and the method
    // could assign that variable)
    if (lhs.isObject()) {
        const std::shared_ptr<ObjectDispatch> receiver = lhs.object;
        // (a stem's concatenations are Object's, which ask it for its string, with NOSTRING: RexxObject::concatRexx; its
        // other operators go to its default value)
        const bool concatenation = n == 0 || (n == 1 && sel[0] == ' ') || (n == 2 && sel[0] == '|' && sel[1] == '|');
        if (concatenation && receiver->asStem()) return sendBinaryOp(requestString(Value::fromObject(receiver)), sel, n, rhs, numeric);
        return receiver->sendBinary(std::string(sel, n), rhs);
    }
    // A string receiver with an object argument (s = obj, s || obj, 1 + obj): the String method requests the
    // argument's string value, as the interpreter's String class does.
    // A string compared with .nil: the String (and NumberString) comparison methods answer without asking .nil for a
    // string (StringClass.cpp CompareOperator, notEqual, primitiveIsEqual): false, and true for \= <> >< \==; no
    // MAKESTRING, no NOSTRING.
    if (rhs.isObject() && rhs.object->isNilObject() && n >= 1 && n <= 3) {
        const std::string op(sel, n);
        if (op == "\\=" || op == "<>" || op == "><" || op == "\\==") return Value::string("1");
        if (op == "=" || op == "==" || op == ">" || op == "<" || op == ">=" || op == "<=" || op == "\\<" || op == "\\>" ||
            op == ">>" || op == "<<" || op == ">>=" || op == "<<=" || op == "\\<<" || op == "\\>>")
            return Value::string("0");
    }
    if (rhs.isObject()) { const Value argument = rhs; return sendBinaryOp(lhs, sel, n, requestString(argument), numeric); }
    const char c0 = n ? sel[0] : '\0', c1 = n > 1 ? sel[1] : '\0';
    switch (c0) {
    case ' ':
        if (n == 1) {
            // Blank concatenation: exactly one blank between the operands.
            if (rhs.isObject()) throw std::runtime_error("object operand in blank concatenation is not implemented");
            std::string out; out.reserve(lhs.bytes.size() + 1 + rhs.bytes.size());
            out += lhs.bytes; out += ' '; out += rhs.bytes;
            return Value(std::move(out));
        }
        break;
    case '|':
        if (n == 1) return logicalOr(lhs, rhs);
        if (n == 2 && c1 == '|') {
            // Rexx concatenation joins the exact character strings, with no numeric normalisation.
            if (rhs.isObject()) throw std::runtime_error("object operand in || is not implemented");
            std::string out; out.reserve(lhs.bytes.size() + rhs.bytes.size());
            out += lhs.bytes; out += rhs.bytes;
            return Value(std::move(out));
        }
        break;
    case '&':
        if (n == 1 || (n == 2 && c1 == '&')) {
            // Both operands were already evaluated (Rexx never short-circuits) and must be exactly 0 or 1.
            if (rhs.isObject()) throw std::runtime_error("object operand in logical operator is not implemented");
            const bool l = condition(lhs), r = condition(rhs);
            return Value::string((n == 1 ? (l && r) : (l != r)) ? "1" : "0");
        }
        break;
    case '+': if (n == 1) return numericAdd(lhs, rhs, numeric); break;
    case '-': if (n == 1) return numericSub(lhs, rhs, numeric); break;
    case '*':
        if (n == 1) return numericMul(lhs, rhs, numeric);
        if (n == 2 && c1 == '*') return numericPower(lhs, rhs, numeric);
        break;
    case '/':
        if (n == 1) return numericDiv(lhs, rhs, numeric);
        if (n == 2 && c1 == '/') return numericRemainder(lhs, rhs, numeric);
        break;
    case '%': if (n == 1) return numericWholeDivide(lhs, rhs, numeric); break;
    default: {
        const CmpOp op = cmpOpOf(sel, n);
        if (op != CmpOp::None) return numericCompare(lhs, op, rhs, numeric);
    }
    }
    throw std::runtime_error("unknown binary operator message: " + std::string(sel, n));
}
inline Value sendBinary(const Value &lhs, const std::string &selector, const Value &rhs,
                        const ActivationNumeric &numeric) {
    return sendBinaryOp(lhs, selector.data(), selector.size(), rhs, numeric);
}
inline Value sendBinary(const Value &lhs, const char *selector, const Value &rhs, const ActivationNumeric &numeric) {
    return sendBinaryOp(lhs, selector, std::strlen(selector), rhs, numeric);
}
inline Value sendBinary(const Value &lhs, const std::string &selector, const Value &rhs) {
    return sendBinary(lhs, selector, rhs, currentNumeric ? *currentNumeric : ActivationNumeric{});
}
inline Value sendUnary(const std::string &selector, const Value &operand, const ActivationNumeric &numeric) {
    if (operand.isObject()) return operand.object->sendUnary(selector);
    // + / - of a short plain number of at most DIGITS digits: nothing to round, so the result is the operand's numeric
    // form (sign changed), fixed notation when formatRexxDecimal would write it so
    if ((rx::eqLit(selector, "-") || rx::eqLit(selector, "+")) && numeric.digits <= 18 && numeric.digits >= 1) {
        std::int64_t c; int e;
        if (smallDecimal(operand, c, e)) {
            const int nd = digitCount(static_cast<unsigned __int128>(c < 0 ? -c : c));
            if (nd <= static_cast<int>(numeric.digits) &&
                (c == 0 || (nd - 1 + e < static_cast<int>(numeric.digits) && -e <= 2 * static_cast<int>(numeric.digits))))
                return pendingNumber(rx::eqLit(selector, "-") ? -c : c, e);
        }
    }
    if (rx::eqLit(selector, "+")) {
        const RexxDecimal d = parseRexxDecimal(operand);
        checkLostDigits(d, operand, numeric);
        return numberResult(d, numeric);
    }
    if (rx::eqLit(selector, "-")) {
        RexxDecimal result = parseRexxDecimal(operand);
        checkLostDigits(result, operand, numeric);
        result.coefficient = -result.coefficient;
        return numberResult(result, numeric);
    }
    if (rx::eqLit(selector, "\\")) return truthValue(!condition(operand));
    throw std::runtime_error("unknown unary operator message: " + selector);
}
inline Value sendUnary(const std::string &selector, const Value &operand) {
    return sendUnary(selector, operand, currentNumeric ? *currentNumeric : ActivationNumeric{});
}
// Where a logical value is required (RexxObject::truthValue's error code): 34.1 IF, 34.2 WHEN, 34.3 WHILE, 34.4 UNTIL,
// 34.6 an element of a logical list, 34.901 a logical operator or method (& | && \), 34.905 a SELECT CASE comparison.
enum class Truth { If, When, While, Until, List, Method, Case, Guard, Supplier };
[[noreturn]] inline void badLogicalValue(const Value &v, Truth where) {
    static const char *const codes[] = {"34.1", "34.2", "34.3", "34.4", "34.6", "34.901", "34.905", "34.902", "34.906"};
    static const char *const lead[] = {"Value of expression following IF keyword", "Value of expression following WHEN keyword",
                                       "Value of expression following WHILE keyword", "Value of expression following UNTIL keyword",
                                       "Value of logical list expression element", "Logical value", "SELECT CASE comparison result",
                                       "Value of expression following GUARD keyword", "Supplier AVAILABLE method"};
    const int k = static_cast<int>(where);
    const std::string found = v.isObject() ? v.object->display() : v.bytes.str();
    const char *const must = where == Truth::Supplier ? " did not return" : " must be";
    SyntaxCondition e(codes[k], std::string(lead[k]) + must + " exactly \"0\" or \"1\"; found \"" + found + "\"", false);
    e.substitutions.push_back(v);
    throw e;
}
inline bool condition(const Value &v, Truth where) {
    // Rexx logical conditions must be exactly 0 or 1, not generic C++ truthiness.
    // an object: its string value (RexxInternalObject::truthValue: requestString, NOSTRING when only STRING gives one)
    if (v.isObject()) {
        const Value s = requestString(v);
        if (s.isObject()) badLogicalValue(s, where);
        return condition(s, where);
    }
    // a number made by arithmetic or a comparison: its characters are exactly its digits
    { const std::uint32_t m = v.bytes.numCache().meta.load(std::memory_order_acquire);
      if ((m & NumCache::pending) && (m & NumCache::integer)) {
          const std::int64_t c = v.bytes.numCache().coef.load(std::memory_order_relaxed);
          if (c == 0) return false;
          if (c == 1) return true;
      } }
    // ooRexx accepts exactly "0" or "1": padded (" 1 "), zero-led ("01") and empty values are errors, so no trimming.
    if (v.bytes == "0") return false;
    if (v.bytes == "1") return true;
    badLogicalValue(v, where);
}
inline bool condition(const Value &v) { return condition(v, Truth::Method); }
// DO WITH INDEX i ITEM x OVER source (WithLoop, SupplierClass::loopNext and the like): the source is sent SUPPLIER, whose
// answer must be a Supplier (or an instance of a subclass of it, whose methods are then the ones that run: 91.999 when
// one that must answer does not); loopSupplierHook: is it one (the library lane asks the interpreter's class).
inline bool (*&loopSupplierHook())(const Value &) { static bool (*hook)(const Value &) = nullptr; return hook; }
inline Value loopSupplier(const Value &source) {
    static const std::string selector("SUPPLIER");
    MessageResult made = sendMessage(source, selector, {});
    if (made && made->isObject() && (!loopSupplierHook() || loopSupplierHook()(*made))) return std::move(*made);
    SyntaxCondition e("98.994", "Unable to convert object \"" + (source.isObject() ? source.object->display() : source.bytes.str()) +
                                "\" to a supplier object", false);
    e.substitutions.push_back(source);
    throw e;
}
// DO x OVER source (OverLoop::setup, DoBlock::checkOver): an Array gives its items, holes left out, as they are when the
// loop starts; anything else is asked for an array (RexxInternalObject::requestArray: MAKEARRAY, REQUEST('ARRAY') when it
// is of a class that is not built in), whose items are taken one at a time, a hole as .nil; no array: error 98.913.
inline int (*&overElementHook())(const Value &, std::size_t, Value &) { static int (*hook)(const Value &, std::size_t, Value &) = nullptr; return hook; }
class OverItems {
    std::vector<Value> items;
    std::optional<Value> array;   // the array the source answered: read as the loop goes on
    std::size_t at = 0;
public:
    explicit OverItems(const Value &source) {
        if (!overElementHook()) { items = arrayItems(source); return; }
        if (source.isObject()) {
            if (auto *snapshot = dynamic_cast<ItemSnapshot *>(source.object.get()))
                if (auto own = snapshot->snapshotItems()) { items = std::move(*own); return; }
            Value v = nil();
            int is = overElementHook()(source, 1, v);
            if (is != 0) {
                for (std::size_t i = 1; is > 0; is = overElementHook()(source, ++i, v)) if (is == 1) items.push_back(v);
                return;
            }
        }
        MessageResult made;
        if (source.isObject() && source.object->notBaseClass()) made = sendMessage(source, "REQUEST", {Value::string("ARRAY")});
        else {
            try { const AskingString asking; made = sendMessage(source, "MAKEARRAY", {}); }
            catch (const NoMethod &) {}
        }
        Value v = nil();
        if (!made || !made->isObject() || overElementHook()(*made, 1, v) == 0) {
            SyntaxCondition e("98.913", "Unable to convert object \"" + (source.isObject() ? source.object->display() : source.bytes.str()) +
                                        "\" to a single-dimensional array value", false);
            e.substitutions.push_back(source);
            throw e;
        }
        array = std::move(*made);
    }
    bool next(Value &out) {
        if (array) return overElementHook()(*array, ++at, out) > 0;
        if (at >= items.size()) return false;
        out = std::move(items[at++]);
        return true;
    }
};
inline void loopSupplierNext(const Value &supplier) { static const std::string selector("NEXT"); (void)sendMessage(supplier, selector, {}); }
inline bool loopSupplierAvailable(const Value &supplier) {
    static const std::string selector("AVAILABLE");
    return condition(messageValue(supplier, selector, {}, false), Truth::Supplier);
}
inline Value loopSupplierValue(const Value &supplier, const char *which) { return messageValue(supplier, which, {}, false); }
// rx::condition(stemGet1(...), where) without copying the element
template <typename T>
inline bool stemCondition1(const Value *stemVar, const Variables &vars, const char *stem, const T &tail, Truth where) {
    if (stemVar && stemVar->isObject())
        if (StemObject *so = stemVar->object->asStem()) {
            std::size_t i = 0;
            bool r = false;
            if (!so->remote && denseTailValue(tail, i) && so->withIndex(i, [&](const Value &v) { r = condition(v, where); })) return r;
        }
    return condition(stemGet1(stemVar, vars, stem, tail), where);
}
// v.bytes == "1" (a loop's TO / FOR test), without writing the characters of a number made by a comparison.
inline bool isOne(const Value &v) {
    const std::uint32_t m = v.bytes.numCache().meta.load(std::memory_order_acquire);
    if ((m & NumCache::pending) && (m & NumCache::integer)) return v.bytes.numCache().coef.load(std::memory_order_relaxed) == 1;
    return v.bytes == "1";
}
// Operators whose selector is known when the program is compiled (OperatorRules, StmtDo). Two plain whole numbers
// (NumCache integer: at most 9 digits, within DIGITS) are added, subtracted or multiplied as machine integers and the
// result is made as its numeric form, as numericAdd / numericSub / numericMul make it; a comparison of two strings is
// made as a C++ bool. Anything else (an object operand, a decimal, a longer number) is the message sendBinaryOp sends:
// the operand's own method for an object, the String class's otherwise.
namespace fastop {
__attribute__((always_inline)) inline bool wholeNumbers(const Value &a, const Value &b, const ActivationNumeric &n,
                                                        std::int64_t &p, std::int64_t &q) {
    if (a.isObject() || b.isObject() || n.digits < 9) return false;
    if (!(numMeta(a) & numMeta(b) & kNumInteger)) return false;
    p = a.bytes.numCache().coef.load(std::memory_order_relaxed);
    q = b.bytes.numCache().coef.load(std::memory_order_relaxed);
    return true;
}
}  // namespace fastop
inline Value opAdd(const Value &a, const Value &b, const ActivationNumeric &n) {
    std::int64_t p, q;
    if (fastop::wholeNumbers(a, b, n, p, q)) { const std::int64_t r = p + q; if (n.digits >= 10 || fitsDigits(r, n)) return intResult(r); }
    return sendBinaryOp(a, "+", 1, b, n);
}
inline Value opSub(const Value &a, const Value &b, const ActivationNumeric &n) {
    std::int64_t p, q;
    if (fastop::wholeNumbers(a, b, n, p, q)) { const std::int64_t r = p - q; if (n.digits >= 10 || fitsDigits(r, n)) return intResult(r); }
    return sendBinaryOp(a, "-", 1, b, n);
}
inline Value opMul(const Value &a, const Value &b, const ActivationNumeric &n) {
    std::int64_t p, q;
    if (fastop::wholeNumbers(a, b, n, p, q)) { const std::int64_t r = p * q; if (n.digits >= 18 || fitsDigits(r, n)) return intResult(r); }
    return sendBinaryOp(a, "*", 1, b, n);
}
inline Value opIntDiv(const Value &a, const Value &b, const ActivationNumeric &n) {
    std::int64_t p, q;
    if (fastop::wholeNumbers(a, b, n, p, q) && q != 0) return intResult(p / q);   // (numericWholeDivide's whole-number path)
    if (!a.isObject() && !b.isObject()) return numericWholeDivide(a, b, n);
    return sendBinaryOp(a, "%", 1, b, n);
}
inline Value opRem(const Value &a, const Value &b, const ActivationNumeric &n) {
    std::int64_t p, q;
    if (fastop::wholeNumbers(a, b, n, p, q) && q != 0) return intResult(p % q);   // (numericRemainder's whole-number path)
    if (!a.isObject() && !b.isObject()) return numericRemainder(a, b, n);
    return sendBinaryOp(a, "//", 2, b, n);
}
inline Value opDiv(const Value &a, const Value &b, const ActivationNumeric &n) {
    if (!a.isObject() && !b.isObject()) return numericDiv(a, b, n);
    return sendBinaryOp(a, "/", 1, b, n);
}
// a comparison as a value ("1" / "0"); sel is the selector as written (an object's method is looked up by it)
inline Value opCmp(const Value &a, CmpOp op, const char *sel, const Value &b, const ActivationNumeric &n) {
    if (!a.isObject() && !b.isObject()) return truthValue(compareStrings(a, op, b, n));
    return sendBinaryOp(a, sel, std::strlen(sel), b, n);
}
// a comparison that is a whole IF / WHEN / WHILE / UNTIL condition: rx::condition(opCmp(...), where) without the value
inline bool cmpTest(const Value &a, CmpOp op, const char *sel, const Value &b, const ActivationNumeric &n, Truth where) {
    if (!a.isObject() && !b.isObject()) return compareStrings(a, op, b, n);
    return condition(sendBinaryOp(a, sel, std::strlen(sel), b, n), where);
}
// a controlled loop's TO test: rx::isOne(sendBinary(control, ">" or "<", limit))
inline bool loopPast(const Value &control, bool down, const Value &limit, const ActivationNumeric &n) {
    if (!control.isObject() && !limit.isObject()) {
        std::int64_t p, q;
        if (fastop::wholeNumbers(control, limit, n, p, q) && n.fuzz == 0) return down ? p < q : p > q;
        return compareStrings(control, down ? CmpOp::Lt : CmpOp::Gt, limit, n);
    }
    return isOne(sendBinaryOp(control, down ? "<" : ">", 1, limit, n));
}
// A controlled loop run on a machine integer (StmtDo): when the start, BY and TO values are plain whole numbers (and
// DIGITS is at least 9) the loop keeps its control value as n, writes it to the variable as a number made by arithmetic
// (the characters only when read), and tests n against TO. Every pass first checks that the variable still holds n
// (loopHolds: nothing assigned it, or assigned a string with the same numeric form, which + and the TO test treat
// alike); otherwise, or when the next value leaves the plain whole-number range or NUMERIC changes, the loop goes on
// with the message path (opAdd / loopPast) from the variable's value, for good.
inline bool loopInts(const Value &start, const Value &by, const Value *to, const ActivationNumeric &n,
                     std::int64_t &cur, std::int64_t &step, std::int64_t &limit) {
    if (n.digits < 9 || start.isObject() || by.isObject() || (to && to->isObject())) return false;
    if (!(numMeta(start) & numMeta(by) & kNumInteger)) return false;
    if (to && !(numMeta(*to) & kNumInteger)) return false;
    cur = start.bytes.numCache().coef.load(std::memory_order_relaxed);
    step = by.bytes.numCache().coef.load(std::memory_order_relaxed);
    limit = to ? to->bytes.numCache().coef.load(std::memory_order_relaxed) : 0;
    return true;
}
inline Value *loopHolds(const Value &v, std::int64_t cur) {
    if (v.isObject()) return nullptr;
    const NumCache &c = v.bytes.numCache();
    if (!(c.meta.load(std::memory_order_acquire) & kNumInteger) || c.coef.load(std::memory_order_relaxed) != cur) return nullptr;
    return const_cast<Value *>(&v);
}
// the next control value, when it is still a plain whole number under DIGITS >= 9
inline bool loopStep(std::int64_t &cur, std::int64_t step, const ActivationNumeric &n) {
    const std::int64_t next = cur + step;
    if (n.digits < 9 || next > 999999999 || next < -999999999) return false;
    cur = next;
    return true;
}
__attribute__((always_inline)) inline void loopStore(Value &v, std::int64_t cur) {
    v.bytes.setPendingNumber(cur, kNumKnown | kNumDecimal | kNumInteger | (128u << 8));
}
// Native registers (rules/RxNative.cls). A simple variable read and written by whole-number arithmetic is kept as a
// machine integer in the activation's slot table (nr[k], valid while nk[k]) as well as in its variable: every native
// write also writes the variable (as a number made by arithmetic), so anything else that reads it (a BIF, SAY, a
// called routine, INTERPRET, a condition handler) reads the variable as before. Anything that may write a variable
// without the register knowing clears the register: a generic assignment its own, and a call, a message, any other
// instruction, a label (SIGNAL / an internal routine entered) or a CALL ON handler all of them; the next native read
// loads it again from the variable. A native expression is only whole numbers (at most 9 digits, as NumCache integer)
// under DIGITS >= 9 and FUZZ 0, with + - * % // and exact /, unary - +, the non-strict comparisons, and & | && \ of
// comparison results: any operand or result outside that sets ok false and the statement runs as before.
inline bool nOn(const ActivationNumeric &n) { return n.digits >= 9 && n.fuzz == 0; }
__attribute__((noinline)) inline std::int64_t nLoad(const Value *p, std::uint8_t &valid, std::int64_t &reg, bool &ok) {
    std::uint32_t m;
    if (p && !p->isObject() && ((m = numMeta(*p)) & kNumInteger)) {
        reg = p->bytes.numCache().coef.load(std::memory_order_relaxed);
        valid = (m & NumCache::canonical) ? 2 : 1;
        return reg;
    }
    ok = false;
    return 0;
}
template <std::size_t K> __attribute__((always_inline)) inline std::int64_t nGet(LocalSlots<K> &L, std::size_t k, const Variables &vars,
                                                                                 const char *name, bool &ok) {
    if (L.nk[k]) return L.nr[k];
    return nLoad(L.find(k, vars, name), L.nk[k], L.nr[k], ok);
}
// a variable read as the whole value of V = Y: only when Y's characters are its number's own (then writing the number
// to V gives V the same characters)
template <std::size_t K> __attribute__((always_inline)) inline std::int64_t nGetCanonical(LocalSlots<K> &L, std::size_t k, const Variables &vars,
                                                                                          const char *name, bool &ok) {
    const std::int64_t r = nGet(L, k, vars, name, ok);
    if (L.nk[k] != 2) ok = false;
    return r;
}
template <std::size_t K> __attribute__((always_inline)) inline void nSet(LocalSlots<K> &L, std::size_t k, Variables &vars, const char *name, std::int64_t r) {
    L.nr[k] = r; L.nk[k] = 2;
    if (Value *p = L.resolve(k, vars); p && !p->isObject()) { p->bytes.setPendingNumber(r, kNumKnown | kNumDecimal | kNumInteger | (128u << 8)); return; }
    L.set(k, vars, name, intResult(r));
}
template <std::size_t K> inline void nPut(LocalSlots<K> &L, std::size_t k, std::int64_t r) { L.nr[k] = r; L.nk[k] = 2; }
// X = Y (Y a simple variable): X's variable now holds Y's value, so X's register is Y's (valid or not)
template <std::size_t K> inline void nCopy(LocalSlots<K> &L, std::size_t to, std::size_t from) { L.nr[to] = L.nr[from]; L.nk[to] = L.nk[from]; }
template <std::size_t K> inline void nInv(LocalSlots<K> &L, std::size_t k) { L.nk[k] = 0; }
template <std::size_t K> inline void nInvAll(LocalSlots<K> &L) { std::memset(L.nk, 0, sizeof L.nk); }
template <std::size_t K, typename T> inline T nAfter(LocalSlots<K> &L, T v) { nInvAll(L); return v; }
// the whole-number operations (results kept within NumCache integer: at most 9 digits)
inline std::int64_t nRange(bool &ok, std::int64_t r) { if (r > 999999999 || r < -999999999) { ok = false; return 0; } return r; }
inline std::int64_t nAdd(bool &ok, std::int64_t a, std::int64_t b) { return nRange(ok, a + b); }
inline std::int64_t nSub(bool &ok, std::int64_t a, std::int64_t b) { return nRange(ok, a - b); }
inline std::int64_t nMul(bool &ok, std::int64_t a, std::int64_t b) { return nRange(ok, a * b); }
inline std::int64_t nIntDiv(bool &ok, std::int64_t a, std::int64_t b) { if (b == 0) { ok = false; return 0; } return a / b; }
inline std::int64_t nRem(bool &ok, std::int64_t a, std::int64_t b) { if (b == 0) { ok = false; return 0; } return a % b; }
inline std::int64_t nDiv(bool &ok, std::int64_t a, std::int64_t b) { if (b == 0 || a % b != 0) { ok = false; return 0; } return a / b; }
#define RX_NGETK(K, N) (::rx::nGet(_rxL, K, vars, N, _rxOk))
#define RX_NCANONK(K, N) (::rx::nGetCanonical(_rxL, K, vars, N, _rxOk))
#define RX_NSETK(K, N, R) (::rx::nSet(_rxL, K, vars, N, R))
#define RX_NPUTK(K, N, R) (::rx::nPut(_rxL, K, R))
#define RX_NHOLDSK(K, N, R) (_rxL.nk[K] != 0 && _rxL.nr[K] == (R))
#define RX_NINVK(K, N) (::rx::nInv(_rxL, K))
#define RX_NFROMK(K, N) K
#define RX_NCOPYK(K, N, FROM) (::rx::nCopy(_rxL, K, FROM))
#define RX_NINV_ALL (::rx::nInvAll(_rxL))
#define RX_NAFTER(...) (::rx::nAfter(_rxL, (__VA_ARGS__)))
inline bool within(std::int64_t current, std::int64_t limit, std::int64_t step) {
    if (step == 0) throw std::runtime_error("DO BY 0 unsupported");
    return step > 0 ? current <= limit : current >= limit;
}
// X = X || a || b (rules/StmtAssign.cls): the same evaluation, order and result as the || messages, but when nobody else
// holds X's string the pieces are appended to it where it is, so a string built piece by piece is not copied for each.
// left holds the string meanwhile: a piece that changes X, or takes a copy of it, sees and keeps what it should.
class Append {
    Value left;
    std::string tail;
    const ActivationNumeric &numeric;
public:
    Append(const Value &x, const ActivationNumeric &n) : left(x), numeric(n) {}
    void add(const Value &piece) {
        if (left.isObject()) { const Value receiver = left; left = sendBinary(receiver, "||", piece, numeric); return; }
        if (!piece.isObject()) { tail.append(piece.bytes.view()); return; }
        const Value held = piece;
        tail.append(requestString(held).bytes.view());
    }
    Value take(const Value *variable) {
        if (tail.empty()) return std::move(left);
        if (variable && !variable->isObject() && left.bytes.sameBuffer(variable->bytes)) {
            left = Value::string(std::string());
            left = variable->bytes.shared() ? *variable : std::move(const_cast<Value &>(*variable));
        }
        left.bytes += tail;
        return std::move(left);
    }
};
// SAY output: standard output, or (in a native library) the interpreter's .OUTPUT, as Activity::sayOutput does.
inline void (*&sayHook())(const std::string &) { static void (*hook)(const std::string &) = nullptr; return hook; }
inline void say(const std::vector<Value> &items) {
    if (sayHook()) {
        std::string line;
        bool first = true;
        for (const auto &item : items) {
            if (!first) line += ' ';
            first = false;
            line += item.isObject() ? requestString(item).bytes.str() : item.bytes.str();   // (NOSTRING: evaluateStringExpression)
        }
        sayHook()(line);
        return;
    }
    bool first = true;
    for (const auto &item : items) {
        if (!first) std::cout << ' ';
        first = false;
        std::cout << (item.isObject() ? item.object->display() : item.bytes.str());
    }
    std::cout << '\n';
}
// SAY in a traced body: TRACE R traces the line it says (RexxInstructionSay: evaluateStringExpression) before it is said.
inline void sayTraced(const std::vector<Value> &items, int depth) {
    if (!tracingResults()) { say(items); return; }
    std::string line;
    bool first = true;
    for (const auto &item : items) {
        if (!first) line += ' ';
        first = false;
        line += sayHook() && item.isObject() ? requestString(item).bytes.str() : item.isObject() ? item.object->display() : item.bytes.str();
    }
    const Value said = Value::string(line);
    traceValueLine(said, depth);
    say({said});
}
} // namespace rx
#endif
