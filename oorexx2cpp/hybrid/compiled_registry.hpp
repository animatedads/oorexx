#ifndef RX2CPP_COMPILED_REGISTRY_HPP
#define RX2CPP_COMPILED_REGISTRY_HPP
// Native object registry for the hybrid boundary. The registry and callback
// MUST reside in the same shared library so callback calls see live objects.
#include <memory>
#include <string>
#include <unordered_map>
#include <atomic>
#include <mutex>
#include <condition_variable>
#include <thread>
#include <vector>
#include <optional>
#include <stdexcept>
#include "minirexx_runtime.hpp"
#include <stdexcept>

namespace rx2cpp {
/* Recursive lock whose whole recursion depth can be released while the native
   method calls back into the interpreter, then restored. Holding a C++ lock
   across an interpreter callout would hide a deadlock from ooRexx's detector. */
class ScopeLock {
    // The holder (this thread's token, 0 = free) is atomic: taking and giving back a free lock, or taking it again in
    // the thread that holds it, costs no mutex (compiled methods take it on every call). The mutex and condition
    // variable are for waiting only: a waiter counts itself in waiters_ before it looks, and a release that sees a
    // waiter wakes it under the mutex, so no wake-up is lost.
    std::mutex m_;
    std::condition_variable cv_;
    std::atomic<std::uintptr_t> owner_{0};
    unsigned depth_ = 0;                          // (written by the holder only)
    std::atomic<unsigned> waiters_{0};
    std::atomic<unsigned long long> version_{0};  // counts full releases: the compiled variables may have changed (GUARD WHEN)
    static std::uintptr_t token(const rx::ThreadState &ts) { return reinterpret_cast<std::uintptr_t>(&ts); }
    static std::uintptr_t me() { return token(rx::threadState()); }
    bool take(std::uintptr_t self) { std::uintptr_t free = 0; return owner_.compare_exchange_strong(free, self, std::memory_order_seq_cst); }
    void giveBack() {   // (the holder, depth now 0; only a holder counts, so the count needs no locked addition)
        version_.store(version_.load(std::memory_order_relaxed) + 1, std::memory_order_release);
        owner_.store(0, std::memory_order_seq_cst);
        if (waiters_.load(std::memory_order_seq_cst) > 0) { std::lock_guard<std::mutex> g(m_); cv_.notify_all(); }
    }
    void waitToTake(std::uintptr_t self, unsigned depth) {   // (not the holder)
        std::unique_lock<std::mutex> g(m_);
        waiters_.fetch_add(1, std::memory_order_seq_cst);
        while (!take(self)) cv_.wait(g);
        waiters_.fetch_sub(1, std::memory_order_seq_cst);
        depth_ = depth;
    }
public:
    void lock() { lock(rx::threadState()); }
    void lock(const rx::ThreadState &ts) {   // (the caller has the thread's state)
        const std::uintptr_t self = token(ts);
        if (owner_.load(std::memory_order_relaxed) == self) { ++depth_; return; }
        if (take(self)) { depth_ = 1; return; }
        waitToTake(self, 1);
    }
    void unlock() {
        if (--depth_ == 0) giveBack();
    }
    // (only this thread's hold: a method running under another thread's hold - a REPLY method before its reply,
    // while its caller waits - has nothing to release)
    unsigned release_all() {
        if (owner_.load(std::memory_order_relaxed) != me() || depth_ == 0) return 0;
        const unsigned d = depth_;
        depth_ = 0;
        giveBack();
        return d;
    }
    // GUARD WHEN: let this thread's hold go and wait until another thread has held and released the lock (it may have
    // changed the compiled variables), then hold it again as deep as before.
    void waitForChange() {
        const std::uintptr_t self = me();
        unsigned d = 0;
        std::unique_lock<std::mutex> g(m_);
        waiters_.fetch_add(1, std::memory_order_seq_cst);
        if (owner_.load(std::memory_order_relaxed) == self && depth_ > 0) {
            d = depth_; depth_ = 0;
            version_.fetch_add(1, std::memory_order_seq_cst);
            owner_.store(0, std::memory_order_seq_cst);
            cv_.notify_all();
        }
        const unsigned long long seen = version_.load(std::memory_order_seq_cst);
        while (version_.load(std::memory_order_seq_cst) == seen) cv_.wait(g);
        if (d > 0) { while (!take(self)) cv_.wait(g); depth_ = d; }
        waiters_.fetch_sub(1, std::memory_order_seq_cst);
    }
    bool heldByMe() {
        return owner_.load(std::memory_order_relaxed) == me() && depth_ > 0;
    }
    void reacquire(unsigned d) {
        if (d == 0) return;
        const std::uintptr_t self = me();
        if (take(self)) { depth_ = d; return; }
        waitToTake(self, d);
    }
};
/* SELF~selector(arg): the sender is installed only for the duration of one
   interpreter-invoked native method on the current thread. It is never cached
   globally; with no active frame the send fails explicitly. */
struct SelfSender {
    virtual ~SelfSender() = default;
    virtual std::string send(const std::string &selector, const std::vector<std::string> &args) = 0;
    virtual std::string forward(const std::string &selector) = 0;
    /* Object-capable send (host-API libraries): arguments/result are interpreter objects or strings, omitted arguments
       are rx::omittedArgument(); nullopt = the method returned no value. The scope lock is released around the send. */
    virtual std::optional<rx::Value> sendValues(const std::string &selector, const std::vector<rx::Value> &) {
        throw std::runtime_error("object-capable SELF send needs the host-API native lane: " + selector);
    }
    /* Object-capable FORWARD MESSAGE: the original arguments, any result (object or string); nullopt = no result. */
    virtual std::optional<rx::Value> forwardValues(const std::string &selector) { return rx::Value::string(forward(selector)); }
};
namespace detail {
// The running compiled method's sender, kept in the thread's rx::ThreadState (one thread-local lookup for all of it):
// reads and assignments as of a SelfSender pointer.
struct CurrentSenderRef {
    operator SelfSender *() const { return static_cast<SelfSender *>(rx::threadState().currentSender); }
    SelfSender *operator->() const { return static_cast<SelfSender *>(rx::threadState().currentSender); }
    CurrentSenderRef &operator=(SelfSender *s) { rx::threadState().currentSender = s; return *this; }
};
inline CurrentSenderRef currentSender;
}
inline std::string selfSend(const std::string &selector, const std::vector<std::string> &args) {
    if (!detail::currentSender)
        throw std::runtime_error("SELF send outside an interpreter-invoked native method");
    return detail::currentSender->send(selector, args);
}
/* FORWARD runs against the interpreter method activation, not the synthetic
   C++ scope. The host supplies the original arguments and SELF identity. */
inline std::string forwardMessage(const std::string &selector) {
    if (!detail::currentSender)
        throw std::runtime_error("FORWARD outside an interpreter-invoked native method");
    return detail::currentSender->forward(selector);
}
inline rx::Value forwardMessageValue(const std::string &selector) {
    if (!detail::currentSender)
        throw std::runtime_error("FORWARD outside an interpreter-invoked native method");
    auto r = detail::currentSender->forwardValues(selector);
    if (!r) throw std::runtime_error("FORWARD " + selector + " returned no result");
    return *r;
}
inline std::optional<rx::Value> selfSendValues(const std::string &selector, const std::vector<rx::Value> &args) {
    SelfSender *const sender = detail::currentSender;
    if (!sender) throw std::runtime_error("SELF send outside an interpreter-invoked native method");
    return sender->sendValues(selector, args);
}
inline rx::Value selfSendValue(const std::string &selector, const std::vector<rx::Value> &args) {
    auto r = selfSendValues(selector, args);
    if (!r) throw std::runtime_error("SELF~" + selector + " returned no value");
    return std::move(*r);
}
struct CompiledObject {
    /* One lock per class scope. It protects the compiled C++ state against
       concurrent interpreter activities even for UNGUARDED methods. It is a
       memory-safety lock, not the ooRexx GUARD semantics (the interpreter's
       scope lock still decides what GUARDED means). */
    ScopeLock scope_lock;
    virtual ~CompiledObject() = default;
    /* Cycle collection (native_package_template.cpp.in collectCycles): the object variables of this scope, and
       dropping them all (the instance was found unreachable). */
    virtual void gcFields(const std::function<void(const rx::Value &)> &) const {}
    virtual void gcClear() {}
    virtual std::string invoke(const std::string &selector, const std::string &value) = 0;
    virtual std::string invoke2(const std::string &selector, const std::string &, const std::string &) {
        throw std::runtime_error("two-argument selector not implemented: " + selector);
    }
    virtual std::string invoke0(const std::string &selector) {
        throw std::runtime_error("zero-argument selector not implemented: " + selector);
    }
    /* The ooRexx ARGLIST as sparse positional values (nullopt = omitted). Generated classes override this one
       entry point and accept any number of arguments. Hand-written objects that only implement invoke0/invoke/invoke2
       keep working through this default (at most two arguments). */
    virtual std::string invokeArgs(const std::string &selector,
                                   const std::vector<std::optional<std::string>> &arguments) {
        auto at = [&](std::size_t i) { return arguments[i] ? *arguments[i] : std::string(); };
        if (arguments.empty()) return invoke0(selector);
        if (arguments.size() == 1) return invoke(selector, at(0));
        if (arguments.size() == 2) return invoke2(selector, at(0), at(1));
        throw std::runtime_error("selector does not accept " + std::to_string(arguments.size()) + " arguments: " + selector);
    }
    /* Interpreter-object-capable entry: arguments and result are rx::Value (strings or interpreter objects, omitted = nullopt).
       Generated classes override this; invokeArgs above is then only the string adapter. The default bridges the other way, so
       hand-written string-only objects keep working (they cannot receive objects). */
    virtual rx::Value invokeValues(const std::string &selector, const std::vector<std::optional<rx::Value>> &arguments) {
        std::vector<std::optional<std::string>> strings;
        strings.reserve(arguments.size());
        for (const auto &a : arguments) {
            if (!a) strings.emplace_back(std::nullopt);
            else if (a->isObject()) throw std::runtime_error("object argument not supported by native selector: " + selector);
            else strings.emplace_back(a->bytes);
        }
        return rx::Value::string(invokeArgs(selector, strings));
    }
    /* Native package routine ABI receives the ooRexx ARGLIST as sparse,
       positional values; omitted and missing arguments stay unbound. */
    virtual std::string invokeMany(const std::string &selector,
                                   const std::vector<std::optional<std::string>> &) {
        throw std::runtime_error("multi-argument native routine not implemented: " + selector);
    }
};
class Registry {
    std::mutex gate_;
    std::unordered_map<std::string, std::shared_ptr<CompiledObject>> objects_;
    unsigned long next_ = 0;
public:
    static Registry &instance();
    std::string add(std::shared_ptr<CompiledObject> object);
    void remove(const std::string &token);
    std::shared_ptr<CompiledObject> find(const std::string &token);
};
// Counter stands in for a generated C++ ooRexx object in this first ABI test.
// Actual generated class binding is NOT implemented yet.
class CompiledCounter : public CompiledObject {
    long value_;
public:
    explicit CompiledCounter(long start = 0) : value_(start) {}
    long value() const { return value_; }
    std::string invoke(const std::string &selector, const std::string &text) override;
};
}
#endif
