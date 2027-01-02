#pragma once
#include <cstdio>
// Real interpreter objects as rx::Value. One wrapper, two backends:
//  RX2CPP_KERNEL   : the interpreter compiled into the program (rx_kernel_bif.cpp)
//  RX2CPP_HOST_API : the interpreter that loaded this library (public oorexxapi.h, current thread context)
// Either way messages go to the interpreter's own dispatch and results are its own objects: no marshalling.
#if defined(RX2CPP_KERNEL) || defined(RX2CPP_HOST_API)
#include "minirexx_runtime.hpp"
#include <csignal>
#ifdef RX2CPP_KERNEL
#include "rx_kernel_bif.h"
namespace rxobj {
using Arg = rxkernel::Arg; using Result = rxkernel::Result;
inline void *findClass(const std::string &n) { return rxkernel::findClass(n); }
inline void release(void *h) { rxkernel::release(h); }
inline void *environmentObject(const std::string &) { return nullptr; }
inline void *environmentEntry(const std::string &) { return nullptr; }
inline void *selfHandle() { return nullptr; }   // the kernel backend has no receiver
inline void *nilObject() { return rxkernel::nil(); }
inline void *stringHandle(std::string_view) { throw std::runtime_error("interpreter String fallback is not available in kernel mode"); }
inline bool send(void *t, const std::string &s, const std::vector<Arg> &a, Result &r, std::string &c, std::string &x) {
    return rxkernel::send(t, s, a, r, c, x);
}
}
#else
#include <oorexxapi.h>
#include "rx_api_epoch.hpp"
#include <mutex>
#include <condition_variable>
#include <typeinfo>
#include <cstdlib>
#include <pwd.h>
#include <sys/time.h>
#include <ctime>
#include <unistd.h>
#include <dlfcn.h>
#include <clocale>
#include <cmath>
#include <map>
namespace rx { inline std::shared_ptr<ObjectDispatch> takeKeptCondition(); [[noreturn]] inline void throwRaised(SyntaxCondition &raised); }
namespace rxobj {
// hold: a pin of obj for the life of the argument (a native instance's interpreter object, which nothing else in the
// interpreter references, must survive a collection during the send).
struct Arg { void *obj = nullptr; std::string bytes; bool omitted = false; std::shared_ptr<void> hold; };
struct Result { int kind = 0; std::string bytes; void *obj = nullptr; };
inline thread_local RexxThreadContext *current = nullptr;
inline thread_local RexxObjectPtr currentSelf = NULLOBJECT;
// The threads running compiled code. The library's cycle collector (native_package_template.cpp.in collectCycles)
// looks at every native object, so it runs only while the calling thread is the one thread in compiled code; a thread
// entering compiled code meanwhile waits for it to finish (exclusiveNative).
struct NativeGate { std::mutex m; std::condition_variable cv; int active = 0; bool collecting = false; };
inline NativeGate &nativeGate() { static NativeGate *g = new NativeGate; return *g; }   // never destroyed: used during exit
inline thread_local int nativeDepth = 0;
template <class F> inline bool exclusiveNative(F &&f) {
    NativeGate &g = nativeGate();
    {
        std::lock_guard<std::mutex> l(g.m);
        if (g.active != 1 || g.collecting || nativeDepth == 0) return false;
        g.collecting = true;
    }
    try { f(); } catch (...) {}
    { std::lock_guard<std::mutex> l(g.m); g.collecting = false; }
    g.cv.notify_all();
    return true;
}
inline void unpinRef(RexxThreadContext *t, void *h);
inline RexxObjectPtr pinRef(RexxThreadContext *t, RexxObjectPtr o);
// An interpreter object a native entry returns, that nothing else may reference (a native instance's own object, which
// compiled code does not pin): pinned until the next entry into compiled code, when the interpreter has it.
inline std::vector<void *> &returnPins() { static thread_local std::vector<void *> p; return p; }
inline void *returnPin(void *h);
// Set by every native method/routine entry for the duration of the call (self is NULLOBJECT in routines).
struct Scope {
    RexxThreadContext *previous; RexxObjectPtr previousSelf; Scope *outer;
    RexxThreadInterface *replaced = nullptr;   // the context's function table, while the epoch table is in place
    static Scope *&innermost() { static thread_local Scope *s = nullptr; return s; }
    explicit Scope(RexxThreadContext *c, RexxObjectPtr self = NULLOBJECT)
        : previous(current), previousSelf(currentSelf), outer(innermost()) {
        interpreterChanged();   // (the interpreter ran before this entry)
        replaced = installEpochTable(c);
        current = c; currentSelf = self; innermost() = this;
        if (!returnPins().empty()) for (void *h : std::exchange(returnPins(), std::vector<void *>())) unpinRef(c, h);
        if (nativeDepth++ == 0) {
            NativeGate &g = nativeGate();
            std::unique_lock<std::mutex> l(g.m);
            g.cv.wait(l, [&] { return !g.collecting; });
            ++g.active;
        }
    }
    ~Scope() {
        innermost() = outer;
        restoreEpochTable(current, replaced);
        interpreterChanged();   // (the interpreter runs after this entry returns)
        current = previous; currentSelf = previousSelf;
        if (--nativeDepth == 0) { NativeGate &g = nativeGate(); std::lock_guard<std::mutex> l(g.m); --g.active; }
    }
};
// Every object an API call returns stays referenced until the native method returns. A long-running compiled method makes
// millions of temporaries, so each is dropped as soon as it has been used.
struct LocalRefs {
    RexxThreadContext *t; std::vector<RexxObjectPtr> objs;
    explicit LocalRefs(RexxThreadContext *c) : t(c) {}
    RexxObjectPtr operator()(RexxObjectPtr o) { objs.push_back(o); return o; }
    ~LocalRefs() { for (RexxObjectPtr o : objs) if (o != NULLOBJECT) t->ReleaseLocalReference(o); }
};
// References kept by compiled code. ooRexx 5.3.0's ReleaseGlobalReference adds a global reference instead of removing one
// (InterpreterInstance::removeGlobalReference calls addGlobalReference), so an object once referenced from native code could
// never be collected (no UNINIT, a WeakReference never cleared, memory never returned). Compiled code keeps its references
// in an interpreter Array of its own instead (the pin table): one slot per object, counted here, emptied on the last release.
struct PinTable {
    std::mutex lock;
    RexxArrayObject array = NULLOBJECT;
    std::unordered_map<void *, std::pair<std::size_t, std::size_t>> slots;   // object -> (slot, count)
    std::vector<std::size_t> freeSlots;
    std::size_t nextSlot = 1;
};
inline PinTable &pinTable() { static PinTable *p = new PinTable; return *p; }   // never destroyed: used during exit
inline RexxObjectPtr pinRef(RexxThreadContext *t, RexxObjectPtr o) {
    if (o == NULLOBJECT) return o;
    PinTable &p = pinTable();
    std::lock_guard<std::mutex> g(p.lock);
    if (p.array == NULLOBJECT) {
        RexxArrayObject a = t->NewArray(1024);
        p.array = (RexxArrayObject)t->RequestGlobalReference((RexxObjectPtr)a);   // the table itself: kept for good
        t->ReleaseLocalReference((RexxObjectPtr)a);
    }
    auto it = p.slots.find((void *)o);
    if (it != p.slots.end()) { ++it->second.second; return o; }
    std::size_t slot;
    if (!p.freeSlots.empty()) { slot = p.freeSlots.back(); p.freeSlots.pop_back(); } else slot = p.nextSlot++;
    t->ArrayPut(p.array, o, slot);
    p.slots.emplace((void *)o, std::make_pair(slot, std::size_t(1)));
    return o;
}
// A pin dropped where no thread context is at hand (a destructor running outside a native call): released at the next
// pin or unpin that has one.
inline std::vector<void *> &deferredUnpins() { static std::vector<void *> *v = new std::vector<void *>; return *v; }
inline void unpinRef(RexxThreadContext *t, void *h);
inline void unpinLater(void *h) {
    if (!h) return;
    if (current) { unpinRef(current, h); return; }
    std::lock_guard<std::mutex> g(pinTable().lock);
    deferredUnpins().push_back(h);
}
inline void *returnPin(void *h) {
    if (h && current) returnPins().push_back((void *)pinRef(current, (RexxObjectPtr)h));
    return h;
}
inline void unpinRef(RexxThreadContext *t, void *h) {
    if (!h) return;
    PinTable &p = pinTable();
    std::lock_guard<std::mutex> g(p.lock);
    for (void *d : std::exchange(deferredUnpins(), std::vector<void *>())) {
        auto dt = p.slots.find(d);
        if (dt == p.slots.end() || --dt->second.second > 0) continue;
        t->ArrayPut(p.array, t->Nil(), dt->second.first);
        p.freeSlots.push_back(dt->second.first);
        p.slots.erase(dt);
    }
    auto it = p.slots.find(h);
    if (it == p.slots.end() || --it->second.second > 0) return;
    t->ArrayPut(p.array, t->Nil(), it->second.first);
    p.freeSlots.push_back(it->second.first);
    p.slots.erase(it);
}
inline void *selfHandle() {
    if (!current || currentSelf == NULLOBJECT) return nullptr;
    return (void *)rxobj::pinRef(current, currentSelf);
}
inline void *stringHandle(std::string_view bytes) {
    RexxThreadContext *t = current;
    if (!t) throw std::runtime_error("interpreter object used outside a native entry");
    RexxStringObject str = t->NewString(bytes.data(), bytes.size());
    void *h = (void *)rxobj::pinRef(t, (RexxObjectPtr)str);
    t->ReleaseLocalReference((RexxObjectPtr)str);
    return h;
}
inline void *nilObject() { return current ? (void *)current->Nil() : nullptr; }
inline RexxThreadContext *need() {
    if (!current) throw std::runtime_error("interpreter object used outside a native entry");
    return current;
}
inline RexxObjectPtr &libraryPackage();
inline void *findClass(const std::string &name) {
    RexxThreadContext *t = need();
    // the library's own package first (its classes that are not PUBLIC too), then the global search, as the interpreter
    // resolves a class name in the package that uses it
    RexxClassObject c = NULLOBJECT;
    if (libraryPackage() != NULLOBJECT) {
        c = t->FindPackageClass((RexxPackageObject)libraryPackage(), name.c_str());
        if (c == NULLOBJECT) t->ClearCondition();
        // (PackageClass::findClass goes on to .LOCAL and .ENVIRONMENT and answers any entry there: only a class is one,
        // as FindClass filters (NativeActivation::findClass); an entry such as a string is an environment entry)
        else {
            static thread_local RexxClassObject classClass = NULLOBJECT;
            if (classClass == NULLOBJECT) {
                classClass = t->FindClass("CLASS");
                if (classClass != NULLOBJECT) rxobj::pinRef(t, (RexxObjectPtr)classClass);
            }
            if (classClass != NULLOBJECT && !t->IsInstanceOf((RexxObjectPtr)c, classClass)) {
                t->ReleaseLocalReference((RexxObjectPtr)c);
                return nullptr;
            }
        }
    }
    if (c == NULLOBJECT) c = t->FindClass(name.c_str());
    if (c == NULLOBJECT) { t->ClearCondition(); return nullptr; }
    void *h = (void *)rxobj::pinRef(t, (RexxObjectPtr)c);
    t->ReleaseLocalReference((RexxObjectPtr)c);   // a long native call keeps every unreleased local reference
    return h;
}
// .LOCAL / .ENVIRONMENT are environment directories, not classes.
// The part of PackageClass::findClass whose answer the interpreter keeps for a .NAME (cachedValue): a class of the
// package (installed, installed public), one a required package made public (merged), or a public class of the REXX
// package. Asked of the collections the package answers (CLASSES, PUBLICCLASSES, IMPORTEDCLASSES): no environment
// directory is read (their entries, and a Directory's SETMETHOD entry or UNKNOWN method, are the dynamic part).
// The interpreter answers CLASSES / PUBLICCLASSES / IMPORTEDCLASSES with a copy (PackageClass::getClassesRexx), so they
// are asked once, when the library is loaded (takeFixedClassTables, after the packages it requires are imported), and
// looked up with StringTableAt afterwards: a lookup allocates nothing, as the interpreter's own findClass does not (the
// copies made at each first lookup moved what the interpreter's save stack still held: test_object_lifetime.sh).
struct FixedClassTables { RexxObjectPtr tables[4] = { NULLOBJECT, NULLOBJECT, NULLOBJECT, NULLOBJECT }; bool made = false; };
inline FixedClassTables &fixedClassTables() { static FixedClassTables f; return f; }
inline void takeFixedClassTables(RexxThreadContext *t) {
    FixedClassTables &f = fixedClassTables();
    LocalRefs temps(t);
    auto table = [&](RexxObjectPtr owner, const char *selector) -> RexxObjectPtr {
        if (owner == NULLOBJECT) return NULLOBJECT;
        RexxObjectPtr v = temps(t->SendMessage0(owner, selector));
        if (t->CheckCondition()) { t->ClearCondition(); return NULLOBJECT; }
        if (v == NULLOBJECT || v == t->Nil() || !t->IsStringTable(v)) return NULLOBJECT;
        return pinRef(t, v);
    };
    RexxObjectPtr pkg = libraryPackage();
    f.tables[0] = table(pkg, "CLASSES");
    f.tables[1] = table(pkg, "PUBLICCLASSES");
    f.tables[2] = table(pkg, "IMPORTEDCLASSES");
    RexxObjectPtr object = temps((RexxObjectPtr)t->FindClass("OBJECT"));
    RexxObjectPtr rexxPackage = object == NULLOBJECT ? NULLOBJECT : temps(t->SendMessage0(object, "PACKAGE"));
    if (t->CheckCondition()) { t->ClearCondition(); rexxPackage = NULLOBJECT; }
    if (rexxPackage != NULLOBJECT && rexxPackage != t->Nil()) f.tables[3] = table(rexxPackage, "PUBLICCLASSES");
    f.made = true;
}
inline void *packageClass(const std::string &name) {
    RexxThreadContext *t = need();
    FixedClassTables &f = fixedClassTables();
    if (!f.made) takeFixedClassTables(t);   // (a library loaded without the template's loader)
    for (RexxObjectPtr tab : f.tables) {
        if (tab == NULLOBJECT) continue;
        RexxObjectPtr c = t->StringTableAt((RexxStringTableObject)tab, name.c_str());
        if (c == NULLOBJECT) continue;
        void *h = (void *)pinRef(t, c);
        t->ReleaseLocalReference(c);
        return h;
    }
    return nullptr;
}
inline void *environmentObject(const std::string &name) {
    RexxThreadContext *t = need();
    RexxObjectPtr d = NULLOBJECT;
    if (rx::eqLit(name, "LOCAL")) d = (RexxObjectPtr)t->GetLocalEnvironment();
    else if (rx::eqLit(name, "ENVIRONMENT")) d = (RexxObjectPtr)t->GetGlobalEnvironment();
    if (d == NULLOBJECT) return nullptr;
    return (void *)rxobj::pinRef(t, d);
}
// The package that declares a native library's classes (set by its loader): .CONTEXT~PACKAGE, package-local symbols.
inline RexxObjectPtr &libraryPackage() { static RexxObjectPtr p = NULLOBJECT; return p; }
// A routine compiled code makes to run interpreter code for it (a helper) runs under the security manager of the
// compiled code's package, as that code would interpreted: RexxActivation takes its security manager from its code's
// package (settings.securityManager), so the helper's package is given the library package's (its PackageClass::
// securityManager field, packageFields). helperRoutine: kept and given it again before every call (CallRoutine, the
// epoch table: the library's manager may change); transientRoutine: used at once and dropped, given it now.
struct PackageFields { int securityManager = -1, manager = -1; bool known = false; };
inline std::unordered_map<void *, void *> &helperPackages() { static std::unordered_map<void *, void *> m; return m; }
inline PackageFields &packageFields(RexxThreadContext *t);
// The security manager (the interpreter's SecurityManager wrapper) compiled code runs under: its activation's, taken
// when it started (rx::ActivationScope::security), else the library package's now.
inline void *librarySecurity(RexxThreadContext *t) {
    if (libraryPackage() == NULLOBJECT) return nullptr;
    const PackageFields &f = packageFields(t);
    if (f.securityManager < 0) return nullptr;
    return reinterpret_cast<void *const *>(libraryPackage())[f.securityManager];
}
inline void *activationSecurity(RexxThreadContext *t) {
    if (rx::ActivationScope *s = rx::ActivationScope::current()) return s->security;
    return librarySecurity(t);
}
// (set while compiled code asks a security manager itself: that message is sent as is)
inline bool &securityCallInProgress() { static thread_local bool on = false; return on; }
// (librarySecurity with the field's address kept: the package object does not move, its fields are found once; at
// every compiled method or routine call)
inline void *securityAtActivationStart() {
    // (no library package yet, as while its classes are being installed: none, before the cache is consulted, which
    // starts out holding no package and so would match)
    static std::atomic<RexxObjectPtr> package{NULLOBJECT};   // (the package the field belongs to: set after it)
    static std::atomic<void *const *> field{nullptr};
    if (libraryPackage() == NULLOBJECT) return nullptr;
    if (libraryPackage() != package.load(std::memory_order_acquire)) {
        if (!current) return nullptr;
        const PackageFields &f = packageFields(current);
        if (f.securityManager < 0) return nullptr;
        field.store(reinterpret_cast<void *const *>(libraryPackage()) + f.securityManager, std::memory_order_relaxed);
        package.store(libraryPackage(), std::memory_order_release);
    }
    return *field.load(std::memory_order_relaxed);
}
inline const bool securityHookInstalled = (rx::ActivationScope::securityHook() = &securityAtActivationStart, true);
// The manager object of a SecurityManager wrapper (NULLOBJECT: none).
inline RexxObjectPtr securityManagerObject(RexxThreadContext *t, void *wrapper) {
    if (!wrapper) return NULLOBJECT;
    const PackageFields &f = packageFields(t);
    if (f.manager < 0) return NULLOBJECT;
    return (RexxObjectPtr)reinterpret_cast<void *const *>(wrapper)[f.manager];
}
inline void giveLibrarySecurity(RexxThreadContext *t, void *package) {
    if (!package || libraryPackage() == NULLOBJECT) return;
    const PackageFields &f = packageFields(t);
    if (f.securityManager < 0) return;
    void *const wanted = activationSecurity(t);
    void *&mine = reinterpret_cast<void **>(package)[f.securityManager];
    if (mine != wanted) mine = wanted;   // (OrefSet of an object made at run time: a plain store)
}
// The library's RX2CPP_CALLER_CONTEXT routine (NativeLibraryEmitter): a helper's own context, from ~CALL of it, without a
// .CONTEXT lookup (which a security manager is asked about, as for any environment symbol). NULLOBJECT: none.
inline RexxObjectPtr callerContextRoutine(RexxThreadContext *t) {
    static RexxObjectPtr routine = NULLOBJECT;
    static bool looked = false;
    if (looked) return routine;
    looked = true;
    if (libraryPackage() == NULLOBJECT) return routine;
    RexxDirectoryObject all = t->GetPackageRoutines((RexxPackageObject)libraryPackage());
    if (t->CheckCondition()) { t->ClearCondition(); return routine; }
    if (all == NULLOBJECT) return routine;
    RexxObjectPtr r = t->DirectoryAt(all, "RX2CPP_CALLER_CONTEXT");
    if (t->CheckCondition()) { t->ClearCondition(); return routine; }
    if (r != NULLOBJECT) routine = pinRef(t, r);
    return routine;
}
// A routine of the compiled code's own machinery (merging packages, the interpreter's version, a collection): no
// security manager, as the interpreter's own work has none.
inline RexxRoutineObject internalRoutine(RexxThreadContext *, RexxRoutineObject r) { return r; }
inline RexxRoutineObject transientRoutine(RexxThreadContext *t, RexxRoutineObject r) {
    if (r == NULLOBJECT) return r;
    RexxPackageObject p = t->GetRoutinePackage(r);
    giveLibrarySecurity(t, (void *)p);
    return r;
}
inline RexxRoutineObject helperRoutine(RexxThreadContext *t, RexxRoutineObject r) {
    if (r == NULLOBJECT) return r;
    RexxPackageObject p = t->GetRoutinePackage(r);
    helperPackages()[(void *)r] = (void *)p;
    giveLibrarySecurity(t, (void *)p);
    return r;
}
// (the epoch table's CallRoutine: a helper's package is given the library package's security manager first)
inline void beforeCallRoutine(RexxThreadContext *t, RexxRoutineObject r) {
    auto &m = helperPackages();
    if (m.empty()) return;
    auto it = m.find((void *)r);
    if (it != m.end()) giveLibrarySecurity(t, it->second);
}
inline const bool beforeCallRoutineInstalled = (callRoutineHook() = &beforeCallRoutine, true);
// An interpreter routine for compiled code to run: created in the library's declaration package when there is one, so
// it resolves names as the compiled code's own package would (public routines and classes of its ::REQUIRES, e.g. PP of
// ooTest.frm); otherwise a routine of its own.
inline RexxRoutineObject packageRoutine(RexxThreadContext *t, const char *name, const std::string &source) {
    if (libraryPackage() == NULLOBJECT) return rxobj::helperRoutine(t, t->NewRoutine(name, source.c_str(), source.size()));
    RexxObjectPtr routineClass = (RexxObjectPtr)t->FindClass("ROUTINE");
    RexxArrayObject lines = t->NewArray(0);
    std::size_t from = 0;
    while (from <= source.size()) {
        std::size_t nl = source.find('\n', from);
        if (nl == std::string::npos) nl = source.size();
        t->ArrayAppend(lines, (RexxObjectPtr)t->NewString(source.data() + from, nl - from));
        from = nl + 1;
    }
    RexxArrayObject args = t->ArrayOfThree((RexxObjectPtr)t->String(name), (RexxObjectPtr)lines, libraryPackage());
    RexxObjectPtr r = t->SendMessage(routineClass, "NEW", args);
    if (t->CheckCondition()) { t->ClearCondition(); return NULLOBJECT; }
    return helperRoutine(t, (RexxRoutineObject)r);
}
// An environment symbol that is not a class: the package's LOCAL directory, then .local, then .environment.
inline void *environmentEntry(const std::string &name) {
    RexxThreadContext *t = need();
    // Every local reference made here is released: inside one long native call they would pile up in its table.
    LocalRefs temps(t);
    RexxObjectPtr o = NULLOBJECT;
    if (libraryPackage() != NULLOBJECT) {
        RexxObjectPtr local = temps(t->SendMessage0(libraryPackage(), "LOCAL"));
        if (t->CheckCondition()) t->ClearCondition();
        else if (local != NULLOBJECT) o = temps(t->SendMessage1(local, "[]", temps((RexxObjectPtr)t->String(name.c_str()))));
        if (o == t->Nil()) o = NULLOBJECT;
    }
    if (o == NULLOBJECT) o = temps(t->DirectoryAt((RexxDirectoryObject)temps((RexxObjectPtr)t->GetLocalEnvironment()), name.c_str()));
    if (o == NULLOBJECT) o = temps(t->DirectoryAt((RexxDirectoryObject)temps((RexxObjectPtr)t->GetGlobalEnvironment()), name.c_str()));
    if (t->CheckCondition()) t->ClearCondition();
    if (o == NULLOBJECT) return nullptr;
    return (void *)rxobj::pinRef(t, o);
}
// environmentEntry's lookup without its per-call costs: the three directories (the package's LOCAL, .local,
// .environment) are found once per thread and kept; DirectoryAt is the interpreter's own get(), as
// PackageClass::findClass does. Answers a local reference (the caller releases it), or NULLOBJECT.
inline void bifStat(const std::string &name);
inline void bifStat(const char *name);
struct EnvDirs { RexxDirectoryObject pkg = NULLOBJECT, local = NULLOBJECT, global = NULLOBJECT; bool pkgDone = false; };
inline EnvDirs &envDirs() { static thread_local EnvDirs d; return d; }
// Does this Directory have SETMETHOD entries or an UNKNOWN method (DirectoryClass::methodTable, ::unknownMethod)? Its
// get() runs them, so a value read from it may be computed every time. The two fields are found once by comparing
// Directories made for the purpose (none, a SETMETHOD entry, an UNKNOWN method) and checked again after UNSETMETHOD of
// the UNKNOWN; when they cannot be found exactly the answer is always true (nothing is kept). A methodTable once made
// stays (empty) after UNSETMETHOD: still true, the safe side.
// An interpreter object's size in pointers (RexxInternalObject: its vtable, then ObjectHeader::objectSize in bytes);
// 0 when the size is not plausible. Bounds the scans below.
inline std::size_t objectWords(RexxObjectPtr o) {
    if (o == NULLOBJECT) return 0;
    const std::size_t bytes = reinterpret_cast<const std::size_t *>(o)[1];
    if (bytes < 4 * sizeof(void *) || bytes > 65536 || bytes % sizeof(void *) != 0) return 0;
    return bytes / sizeof(void *);
}
// A result String's bytes without calls into the interpreter (ObjectToString, StringData, StringLength: each an API
// context; with the release of ObjectToString's reference, a third of a message's cost): read where the String
// keeps them (RexxString::length and ::stringData, StringClass.hpp; a String never changes and does not move). The
// words are found once, by comparing Strings made for the purpose: the length word holds each one's length, the
// bytes follow, and the behaviour word is the one every plain String shares and a String subclass's instance, a
// Directory and an Array do not (an exact String: its methods the String class's own). Not found: the API's way.
struct StringFields { int behaviourWord = -1, lengthWord = -1; std::size_t dataOffset = 0; void *behaviour = nullptr; bool known = false; };
inline StringFields &stringFields(RexxThreadContext *t) {
    static StringFields f;
    if (f.known) return f;
    f.known = true;
    static const char *const texts[] = {"rx2cpp string probe ABCDEFGHIJKLMNOPQRSTUVWXYZ", "xy", "12345", "q r s t u v w"};
    constexpr int count = 4;
    RexxObjectPtr strings[count];
    for (int i = 0; i < count; ++i) {
        RexxObjectPtr o = (RexxObjectPtr)t->NewString(texts[i], std::strlen(texts[i]));
        if (o == NULLOBJECT) return f;
        strings[i] = pinRef(t, o);
    }
    RexxObjectPtr dir = pinRef(t, (RexxObjectPtr)t->NewDirectory());
    RexxObjectPtr arr = pinRef(t, (RexxObjectPtr)t->NewArray(3));
    static const char source[] = "return .rx2cppProbeString~new('abc')\n::class rx2cppProbeString subclass string\n";
    RexxRoutineObject maker = internalRoutine(t, t->NewRoutine("rx2cpp_string_probe", source, sizeof(source) - 1));
    RexxObjectPtr sub = maker == NULLOBJECT ? NULLOBJECT : t->CallRoutine(maker, t->NewArray(0));
    if (t->CheckCondition() || sub == NULLOBJECT) { t->ClearCondition(); return f; }
    sub = pinRef(t, sub);
    auto word = [](RexxObjectPtr o, std::size_t i) { return reinterpret_cast<void *const *>(o)[i]; };
    std::size_t size = std::min({objectWords(dir), objectWords(arr), objectWords(sub)});
    for (RexxObjectPtr o : strings) size = std::min(size, objectWords(o));
    if (size < 4) return f;
    int lengthWord = -1, lengths = 0;
    for (std::size_t i = 1; i < size; ++i) {
        bool all = true;
        for (int k = 0; k < count; ++k) all = all && reinterpret_cast<const std::size_t *>(strings[k])[i] == std::strlen(texts[k]);
        if (all) { lengthWord = static_cast<int>(i); ++lengths; }
    }
    if (lengths != 1) { bifStat("string fields not found (length)"); return f; }
    const std::size_t bytes0 = objectWords(strings[0]) * sizeof(void *), len0 = std::strlen(texts[0]);
    std::size_t offset = 0;
    for (std::size_t at = (lengthWord + 1) * sizeof(void *); at + len0 <= bytes0; ++at)
        if (std::memcmp(reinterpret_cast<const char *>(strings[0]) + at, texts[0], len0) == 0) { offset = at; break; }
    if (offset == 0) { bifStat("string fields not found (data)"); return f; }
    for (int k = 1; k < count; ++k)
        if (std::memcmp(reinterpret_cast<const char *>(strings[k]) + offset, texts[k], std::strlen(texts[k])) != 0) {
            bifStat("string fields not found (data)"); return f;
        }
    int behaviourWord = -1;
    for (std::size_t i = 1; i < static_cast<std::size_t>(lengthWord); ++i) {
        void *w = word(strings[0], i);
        if (!w) continue;
        bool same = true;
        for (int k = 1; k < count; ++k) same = same && word(strings[k], i) == w;
        if (same && word(sub, i) != w && word(dir, i) != w && word(arr, i) != w) { behaviourWord = static_cast<int>(i); break; }
    }
    if (behaviourWord < 0) { bifStat("string fields not found (behaviour)"); return f; }
    f.behaviourWord = behaviourWord; f.lengthWord = lengthWord; f.dataOffset = offset; f.behaviour = word(strings[0], behaviourWord);
    bifStat("string fields " + std::to_string(behaviourWord) + "/" + std::to_string(lengthWord) + "/" + std::to_string(offset));
    return f;
}
// An exact String's bytes, read in place (stringFields); false: not one, or not known (use the API).
inline bool plainStringBytes(RexxThreadContext *t, RexxObjectPtr o, const char *&data, std::size_t &length) {
    const StringFields &f = stringFields(t);
    if (f.behaviourWord < 0 || o == NULLOBJECT) return false;
    if (reinterpret_cast<void *const *>(o)[f.behaviourWord] != f.behaviour) return false;
    length = reinterpret_cast<const std::size_t *>(o)[f.lengthWord];
    data = reinterpret_cast<const char *>(o) + f.dataOffset;
    return true;
}
struct DirectoryFields { int methodTable = -1, unknownMethod = -1; bool known = false; };
inline DirectoryFields &directoryFields(RexxThreadContext *t) {
    static DirectoryFields f;
    if (f.known) return f;
    f.known = true;
    constexpr int words = 8;
    auto make = [&](const char *selector, const char *name) -> RexxObjectPtr {
        RexxObjectPtr d = (RexxObjectPtr)t->NewDirectory();
        if (d == NULLOBJECT) return NULLOBJECT;
        d = pinRef(t, d);
        if (selector) {
            RexxObjectPtr src = (RexxObjectPtr)t->String("return 1");
            t->SendMessage2(d, selector, (RexxObjectPtr)t->String(name), src);
            if (t->CheckCondition()) { t->ClearCondition(); return NULLOBJECT; }
        }
        return d;
    };
    RexxObjectPtr none1 = make(nullptr, nullptr), none2 = make(nullptr, nullptr);
    RexxObjectPtr method1 = make("SETMETHOD", "X"), method2 = make("SETMETHOD", "Y");
    RexxObjectPtr unknown1 = make("SETMETHOD", "UNKNOWN"), unknown2 = make("SETMETHOD", "UNKNOWN");
    if (!none1 || !none2 || !method1 || !method2 || !unknown1 || !unknown2) return f;
    auto word = [](RexxObjectPtr o, int i) { return reinterpret_cast<void *const *>(o)[i]; };
    int mt = -1, um = -1, mtCount = 0, umCount = 0;
    const int size = static_cast<int>(std::min({objectWords(none1), objectWords(method1), objectWords(unknown1)}));
    for (int i = 3; i < words && i < size; ++i) {
        const bool noneZero = !word(none1, i) && !word(none2, i);
        if (noneZero && word(method1, i) && word(method2, i) && !word(unknown1, i) && !word(unknown2, i)) { mt = i; ++mtCount; }
        if (noneZero && !word(method1, i) && !word(method2, i) && word(unknown1, i) && word(unknown2, i)) { um = i; ++umCount; }
    }
    if (mtCount != 1 || umCount != 1 || um != mt + 1) { bifStat("directory fields not found"); return f; }   // (declared one after the other)
    t->SendMessage1(unknown1, "UNSETMETHOD", (RexxObjectPtr)t->String("UNKNOWN"));
    if (t->CheckCondition()) { t->ClearCondition(); return f; }
    if (word(unknown1, um)) return f;
    f.methodTable = mt; f.unknownMethod = um;
    bifStat("directory fields " + std::to_string(mt) + "/" + std::to_string(um));
    return f;
}
// Would DirectoryClass::get of NAME from this Directory run code? get() answers an entry of its contents first; only
// when there is none does it run a SETMETHOD entry of that name (methodTable), then the UNKNOWN method. So a NAME is
// computed when the Directory has an UNKNOWN method, or a SETMETHOD entry of that very name. (.environment always has
// one SETMETHOD entry, LOCAL: the interpreter's own ActivityManager::getLocalRexx, Setup.cpp; only .LOCAL is computed.)
// StringTableAt is the method table's own get: no Rexx code. Fields not found: always computed (nothing is kept).
inline bool directoryComputes(RexxThreadContext *t, RexxDirectoryObject d, const char *name) {
    if (d == NULLOBJECT) return false;
    const DirectoryFields &f = directoryFields(t);
    if (f.methodTable < 0) return true;
    auto word = [&](int i) { return reinterpret_cast<void *const *>(d)[i]; };
    if (word(f.unknownMethod) != nullptr) return true;
    void *methods = word(f.methodTable);
    if (methods == nullptr) return false;
    RexxObjectPtr m = t->StringTableAt((RexxStringTableObject)methods, name);
    if (m == NULLOBJECT) return false;
    t->ReleaseLocalReference(m);
    return true;
}
// The three directories of an environment symbol answer NAME from their own entries (no SETMETHOD entry of that name,
// no UNKNOWN method): a value found there stays the same while the interpreter epoch does not move.
inline EnvDirs &findEnvDirs(RexxThreadContext *t);
inline bool environmentEntriesOnly(RexxThreadContext *t, const std::string &name) {
    EnvDirs &d = findEnvDirs(t);
    return !directoryComputes(t, d.pkg, name.c_str()) && !directoryComputes(t, d.local, name.c_str()) &&
           !directoryComputes(t, d.global, name.c_str());
}
inline EnvDirs &findEnvDirs(RexxThreadContext *t) {
    EnvDirs &d = envDirs();
    if (!d.pkgDone && libraryPackage() != NULLOBJECT) {
        d.pkgDone = true;
        RexxObjectPtr l = t->SendMessage0(libraryPackage(), "LOCAL");
        if (t->CheckCondition()) t->ClearCondition();
        else if (l != NULLOBJECT && l != t->Nil() && t->IsDirectory(l)) d.pkg = (RexxDirectoryObject)pinRef(t, l);
        if (l != NULLOBJECT) t->ReleaseLocalReference(l);
    }
    if (d.local == NULLOBJECT) {
        RexxObjectPtr l = (RexxObjectPtr)t->GetLocalEnvironment();
        d.local = (RexxDirectoryObject)pinRef(t, l); t->ReleaseLocalReference(l);
        RexxObjectPtr g = (RexxObjectPtr)t->GetGlobalEnvironment();
        d.global = (RexxDirectoryObject)pinRef(t, g); t->ReleaseLocalReference(g);
    }
    return d;
}
// The package's security manager (PackageClass::securityManager, a SecurityManager whose ::manager is the object set by
// SETSECURITYMANAGER): PackageClass::findClass asks it (LOCAL, ENVIRONMENT) before .local and .environment. The two
// fields are found once: in a package given a security manager (an object made for the purpose) the one pointer
// that is empty in a package without one, and in the object it points to, the manager itself.
inline PackageFields &packageFields(RexxThreadContext *t) {
    static PackageFields f;
    if (f.known) return f;
    f.known = true;
    RexxObjectPtr packageClass = (RexxObjectPtr)t->FindClass("PACKAGE"), objectClass = (RexxObjectPtr)t->FindClass("OBJECT");
    if (packageClass == NULLOBJECT || objectClass == NULLOBJECT) { t->ClearCondition(); return f; }
    auto make = [&](const char *name) -> RexxObjectPtr {
        RexxObjectPtr p = t->SendMessage2(packageClass, "NEW", (RexxObjectPtr)t->String(name), (RexxObjectPtr)t->String("nop"));
        if (t->CheckCondition()) { t->ClearCondition(); return NULLOBJECT; }
        return p == NULLOBJECT ? NULLOBJECT : pinRef(t, p);
    };
    RexxObjectPtr plain1 = make("RX2CPP_PROBE_1"), plain2 = make("RX2CPP_PROBE_2"), managed = make("RX2CPP_PROBE_3");
    RexxObjectPtr m = t->SendMessage0(objectClass, "NEW");
    if (!plain1 || !plain2 || !managed || m == NULLOBJECT || t->CheckCondition()) { t->ClearCondition(); return f; }
    m = pinRef(t, m);
    t->SendMessage1(managed, "SETSECURITYMANAGER", m);
    if (t->CheckCondition()) { t->ClearCondition(); return f; }
    auto word = [](RexxObjectPtr o, std::size_t i) { return reinterpret_cast<void *const *>(o)[i]; };
    const std::size_t size = std::min({objectWords(plain1), objectWords(plain2), objectWords(managed)});
    int sm = -1, mg = -1, found = 0;
    for (std::size_t i = 3; i < size; ++i) {
        if (word(plain1, i) || word(plain2, i) || !word(managed, i)) continue;
        RexxObjectPtr wrapper = (RexxObjectPtr)word(managed, i);
        const std::size_t wsize = objectWords(wrapper);
        for (std::size_t j = 3; j < wsize; ++j)
            if (word(wrapper, j) == (void *)m) { sm = static_cast<int>(i); mg = static_cast<int>(j); ++found; }
    }
    if (found != 1) { bifStat("security manager fields not found"); return f; }
    f.securityManager = sm; f.manager = mg;
    bifStat("security manager fields " + std::to_string(sm) + "/" + std::to_string(mg));
    return f;
}
// The security manager of a package: 0 none, 1 one (its manager object in m), -1 not known (its fields were not found).
inline int packageSecurityManager(RexxThreadContext *t, RexxObjectPtr package, RexxObjectPtr &m) {
    m = NULLOBJECT;
    if (package == NULLOBJECT) return 0;
    const PackageFields &f = packageFields(t);
    if (f.securityManager < 0) return -1;
    void *wrapper = reinterpret_cast<void *const *>(package)[f.securityManager];
    if (!wrapper) return 0;
    m = (RexxObjectPtr)reinterpret_cast<void *const *>(wrapper)[f.manager];
    return 1;
}
inline RexxObjectPtr environmentLookup(RexxThreadContext *t, const std::string &name) {
    EnvDirs &d = findEnvDirs(t);
    // (a condition raised by a SETMETHOD entry or an UNKNOWN method stays pending for the caller: rx::envValue raises it)
    RexxObjectPtr o = NULLOBJECT;
    if (d.pkg != NULLOBJECT) o = t->DirectoryAt(d.pkg, name.c_str());
    if (t->CheckCondition()) return NULLOBJECT;
    if (o == NULLOBJECT && d.local != NULLOBJECT) o = t->DirectoryAt(d.local, name.c_str());
    if (t->CheckCondition()) return NULLOBJECT;
    if (o == NULLOBJECT && d.global != NULLOBJECT) o = t->DirectoryAt(d.global, name.c_str());
    if (t->CheckCondition()) { if (o != NULLOBJECT) t->ReleaseLocalReference(o); return NULLOBJECT; }
    return o;
}
// Does this object run Object's own == and \== (identity, RexxObject::strictEqual)? Asked of the object's behaviour
// (INSTANCEMETHOD), compared with .Object's methods; false when unsure.
inline bool objectIdentityEquality(void *h) {
    RexxThreadContext *t = need();
    LocalRefs temps(t);
    static thread_local RexxObjectPtr eq = NULLOBJECT, ne = NULLOBJECT;
    auto method = [&](RexxObjectPtr target, const char *selector, const char *name) -> RexxObjectPtr {
        RexxObjectPtr m = temps(t->SendMessage1(target, selector, temps((RexxObjectPtr)t->String(name))));
        if (t->CheckCondition()) { t->ClearCondition(); return NULLOBJECT; }
        return m;
    };
    if (eq == NULLOBJECT) {
        RexxObjectPtr object = temps((RexxObjectPtr)t->FindClass("OBJECT"));
        RexxObjectPtr e = method(object, "METHOD", "=="), n = method(object, "METHOD", "\\==");
        if (e == NULLOBJECT || n == NULLOBJECT) return false;
        eq = pinRef(t, e); ne = pinRef(t, n);
    }
    RexxObjectPtr e = method((RexxObjectPtr)h, "INSTANCEMETHOD", "=="), n = method((RexxObjectPtr)h, "INSTANCEMETHOD", "\\==");
    return e != NULLOBJECT && e == eq && n != NULLOBJECT && n == ne;
}
// RX2CPP_REF_STATS=1: global references taken by sends, released, and dropped without a context (leaked); printed at exit.
struct RefStats {
    std::atomic<unsigned long> taken{0}, released{0}, dropped{0};
    bool on = std::getenv("RX2CPP_REF_STATS") != nullptr;
    ~RefStats() { if (on) std::fprintf(stderr, "rx2cpp refs: taken %lu released %lu dropped %lu\n", taken.load(), released.load(), dropped.load()); }
};
inline RefStats &refStats() { static RefStats s; return s; }
inline void release(void *h) {
    if (!h) return;
    if (current) { unpinRef(current, h); if (refStats().on) ++refStats().released; }
    else if (refStats().on) ++refStats().dropped;
}
// A value that crosses as a plain string: a .String (or the interpreter's internal integer/number forms of it). An instance of
// a String SUBCLASS (json.cls JsonString, ...) is an object and keeps its class.
inline bool isPlainString(RexxThreadContext *t, RexxObjectPtr o) {
    if (t->IsString(o)) return true;
    static thread_local RexxObjectPtr stringClass = NULLOBJECT;
    if (stringClass == NULLOBJECT) stringClass = rxobj::pinRef(t, (RexxObjectPtr)t->FindClass("STRING"));
    // Instance test against the cached class object, not a by-name class lookup per result.
    if (!t->IsInstanceOf(o, (RexxClassObject)stringClass)) return false;
    RexxObjectPtr cls = t->SendMessage0(o, "CLASS");
    if (t->CheckCondition()) { t->ClearCondition(); return true; }
    if (cls != NULLOBJECT) t->ReleaseLocalReference(cls);
    return cls == stringClass;
}
// The substitution values (ADDITIONAL) of the last interpreter condition a send turned into a C++ exception, so the
// condition can be raised again unchanged when it leaves compiled code.
inline std::vector<std::string> &lastAdditional() { static thread_local std::vector<std::string> v; return v; }
// The interpreter's condition object (a global reference) of the last condition the bridge cleared to throw it in C++;
// the thrower attaches it to the exception (takeKeptCondition), so a compiled SIGNAL ON trap sees the real object.
inline void *&keptCondition() { static thread_local void *h = nullptr; return h; }
inline void keepCondition(RexxThreadContext *t) {
    if (keptCondition()) { unpinRef(t, keptCondition()); keptCondition() = nullptr; }
    LocalRefs temps(t);
    RexxObjectPtr info = temps((RexxObjectPtr)t->GetConditionInfo());
    if (info != NULLOBJECT) keptCondition() = (void *)rxobj::pinRef(t, info);
}
inline void captureAdditional(RexxThreadContext *t, RexxDirectoryObject info) {
    lastAdditional().clear();
    if (info == NULLOBJECT) return;
    LocalRefs temps(t);   // (an error in a loop would fill the activation's table of references, and slow every call)
    RexxObjectPtr add = temps(t->DirectoryAt(info, "ADDITIONAL"));
    if (add == NULLOBJECT || !t->IsArray(add)) return;
    const size_t n = t->ArraySize((RexxArrayObject)add);
    for (size_t i = 1; i <= n; ++i) {
        RexxObjectPtr o = temps(t->ArrayAt((RexxArrayObject)add, i));
        if (o == NULLOBJECT) { lastAdditional().push_back(std::string()); continue; }
        // An explicit ~STRING: the API's implicit conversion would raise NOSTRING when the caller traps ANY.
        RexxObjectPtr s = t->IsString(o) ? o : temps(t->SendMessage0(o, "STRING"));
        if (t->CheckCondition()) { t->ClearCondition(); s = NULLOBJECT; }
        lastAdditional().push_back(s == NULLOBJECT || !t->IsString(s) ? std::string() : std::string(t->ObjectToStringValue(s)));
    }
}
// The condition pending after a call, taken: its code ("97.1"; "0.0" for one without) and message (or `otherwise`), the object
// kept (keepCondition), the substitutions captured, nothing pending any more, and no local reference left behind.
inline void takePending(RexxThreadContext *t, std::string &code, std::string &text, const std::string &otherwise) {
    LocalRefs temps(t);
    RexxDirectoryObject info = (RexxDirectoryObject)temps((RexxObjectPtr)t->GetConditionInfo());
    if (keptCondition()) { unpinRef(t, keptCondition()); keptCondition() = nullptr; }
    code = "0.0"; text = otherwise;
    if (info != NULLOBJECT) {
        keptCondition() = (void *)rxobj::pinRef(t, (RexxObjectPtr)info);
        RexxObjectPtr c = temps(t->DirectoryAt(info, "CODE"));
        if (c != NULLOBJECT && t->IsString(c)) {
            code = t->ObjectToStringValue(c);
            if (code.find('.') == std::string::npos) code += ".0";
        }
        RexxObjectPtr m = temps(t->DirectoryAt(info, "MESSAGE"));
        if (m != NULLOBJECT && t->IsString(m)) text = t->ObjectToStringValue(m);
    }
    t->ClearCondition();
    captureAdditional(t, info);   // (sends ~STRING: only with no condition pending)
}
// A new interpreter Array of `size` slots holding `items` (items[i] at index i+1; an omitted Arg leaves a hole).
inline void *newArray(std::size_t size, const std::vector<Arg> &items) {
    RexxThreadContext *t = need();
    LocalRefs temps(t);
    RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(size));
    for (std::size_t i = 0; i < items.size(); i++) {
        const Arg &a = items[i];
        if (a.omitted) continue;
        t->ArrayPut(arr, a.obj ? (RexxObjectPtr)a.obj : temps((RexxObjectPtr)t->NewString(a.bytes.data(), a.bytes.size())), i + 1);
    }
    return (void *)rxobj::pinRef(t, (RexxObjectPtr)arr);
}
// Store entries into an interpreter Directory in the given order (the same as [] = for each, without a send per entry).
inline void directoryPutAll(void *dir, const std::vector<std::string> &keys, const std::vector<Arg> &values, bool directory = true) {
    RexxThreadContext *t = need();
    for (std::size_t i = 0; i < keys.size(); i++) {
        LocalRefs temps(t);
        const Arg &a = values[i];
        RexxObjectPtr value = a.obj ? (RexxObjectPtr)a.obj : temps((RexxObjectPtr)t->NewString(a.bytes.data(), a.bytes.size()));
        // (DirectoryPut is the Directory API; a StringTable takes []=, the same put)
        if (directory && keys[i].find('\0') == std::string::npos) t->DirectoryPut((RexxDirectoryObject)dir, value, keys[i].c_str());
        else temps(t->SendMessage2((RexxObjectPtr)dir, "[]=", value, temps((RexxObjectPtr)t->NewString(keys[i].data(), keys[i].size()))));
    }
}
// The interpreter's condition object for SYNTAX `code` with these substitutions, made by the interpreter itself (a tiny
// routine that RAISEs it under SIGNAL ON SYNTAX): CODE, RC, MESSAGE, ERRORTEXT, ADDITIONAL, DESCRIPTION are exact.
inline void *conditionObject(const std::string &code, const std::vector<Arg> &subs) {
    RexxThreadContext *t = need();
    static thread_local RexxObjectPtr routine = NULLOBJECT;
    if (routine == NULLOBJECT) {
        static const char source[] =
            "use arg code, subs\n"
            "signal on syntax\n"
            "if subs~size = 0 then raise syntax (code)\n"
            "raise syntax (code) additional (subs)\n"
            "syntax: return condition('O')\n";
        RexxRoutineObject made = rxobj::internalRoutine(t, t->NewRoutine("rx2cpp_condition", source, sizeof(source) - 1));
        if (made == NULLOBJECT || t->CheckCondition()) { t->ClearCondition(); throw std::runtime_error("cannot build a condition object"); }
        routine = rxobj::pinRef(t, (RexxObjectPtr)made);
    }
    LocalRefs temps(t);
    RexxArrayObject array = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(subs.size()));
    for (std::size_t i = 0; i < subs.size(); i++)
        if (!subs[i].omitted) t->ArrayPut(array, subs[i].obj ? (RexxObjectPtr)subs[i].obj : temps((RexxObjectPtr)t->NewString(subs[i].bytes.data(), subs[i].bytes.size())), i + 1);
    RexxArrayObject args = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(2));
    t->ArrayPut(args, temps((RexxObjectPtr)t->NewString(code.data(), code.size())), 1);
    t->ArrayPut(args, (RexxObjectPtr)array, 2);
    RexxObjectPtr r = temps(t->CallRoutine((RexxRoutineObject)routine, args));
    if (t->CheckCondition() || r == NULLOBJECT) { t->ClearCondition(); throw std::runtime_error("cannot build a condition object for " + code); }
    return (void *)rxobj::pinRef(t, r);
}
// PARSE VERSION of the interpreter running this library (asked once).
inline std::string interpreterVersion() {
    // (a static's own once-only initialisation, not std::call_once: the thread-local variables of that one are not the
    // library's, and it is compiled for its own only: native/build.sh, -ftls-model)
    static const std::string version = [] {
        RexxThreadContext *t = need();
        static const char source[] = "parse version v\nreturn v\n";
        RexxRoutineObject r = rxobj::internalRoutine(t, t->NewRoutine("rx2cpp_version", source, sizeof(source) - 1));
        RexxObjectPtr v = r == NULLOBJECT ? NULLOBJECT : t->CallRoutine(r, t->NewArray(0));
        if (t->CheckCondition() || v == NULLOBJECT) { t->ClearCondition(); throw std::runtime_error("cannot read PARSE VERSION"); }
        return std::string(t->ObjectToStringValue(v));
    }();
    return version;
}
inline void bifStat(const std::string &name);
inline void bifStat(const char *name);
// RX2CPP_BIF_STATS: a native instance whose interpreter object was just made to be an argument (named with the send it
// goes to)
inline thread_local std::string pendingArgumentStat;
inline bool send(void *target, const std::string &selector, const std::vector<Arg> &args, Result &out,
                 std::string &code, std::string &text) {
    RexxThreadContext *t = need();
    static const bool sendStats = std::getenv("RX2CPP_BIF_STATS") != nullptr;
    if (sendStats) {
        std::string cls = t->ObjectToStringValue(t->SendMessage0((RexxObjectPtr)target, "CLASS"));
        // A class object: name the class itself (.Directory~new, .MathInteger~coerce, ...).
        if (cls == "The Class class") cls = std::string("class ") + t->ObjectToStringValue(t->SendMessage0((RexxObjectPtr)target, "ID"));
        bifStat("~" + selector + " to " + cls);
        if (!pendingArgumentStat.empty()) { bifStat(pendingArgumentStat + " to ~" + selector + " to " + cls); pendingArgumentStat.clear(); }
        // RX2CPP_TRAP_SEND="~NEW to class X": stop in the debugger at that send (where does it come from?).
        static const char *trap = std::getenv("RX2CPP_TRAP_SEND");
        if (trap && ("~" + selector + " to " + cls) == trap) std::raise(SIGTRAP);
    }
    LocalRefs temps(t);
    auto argObj = [&](const Arg &a) -> RexxObjectPtr {
        return a.obj ? (RexxObjectPtr)a.obj : temps((RexxObjectPtr)t->NewString(a.bytes.data(), a.bytes.size()));
    };
    bool holes = false;
    for (const Arg &a : args) holes = holes || a.omitted;
    RexxObjectPtr r;
    // routine~CALL / ~CALLWITH: sent from a small interpreted routine. The interpreter takes the frame that calls a native
    // routine for a Rexx activation (NativeActivation::callNativeRoutine, accessCallerContext): sent from compiled code,
    // that frame would be this method's native activation, and an error in the routine (reraiseException) or its
    // caller's context (digits, ...) would read it as one (a crash: compiled Rexx Parser, Clauses.cls).
    static const auto isRoutineCall = [](const std::string &sel) {
        if (sel.size() != 4 && sel.size() != 8) return false;
        std::string u(sel);
        for (char &c : u) c = (char)std::toupper((unsigned char)c);
        return u == "CALL" || u == "CALLWITH" || u == "SEND" || u == "SENDWITH";
    };
    // (message~SEND / SENDWITH too: MessageClass::dispatch asks the top frame to tell it of an error, which a Rexx
    // activation does and a native one does not: sent from compiled code, HASERROR would never be .true)
    RexxObjectPtr viaHelper = NULLOBJECT;
    if (isRoutineCall(selector)) {
        const bool messageSend = std::toupper((unsigned char)selector[0]) == 'S';
        static RexxClassObject routineClass = NULLOBJECT, messageClass = NULLOBJECT;
        if (routineClass == NULLOBJECT) {
            routineClass = t->FindClass("ROUTINE");
            if (routineClass != NULLOBJECT) rxobj::pinRef(t, (RexxObjectPtr)routineClass);
        }
        if (messageSend && messageClass == NULLOBJECT) {
            messageClass = t->FindClass("MESSAGE");
            if (messageClass != NULLOBJECT) rxobj::pinRef(t, (RexxObjectPtr)messageClass);
        }
        RexxClassObject wanted = messageSend ? messageClass : routineClass;
        if (wanted != NULLOBJECT && t->IsInstanceOf((RexxObjectPtr)target, wanted)) {
            static RexxRoutineObject routineHelper = NULLOBJECT, messageHelper = NULLOBJECT;
            RexxRoutineObject &helper = messageSend ? messageHelper : routineHelper;
            if (helper == NULLOBJECT) {
                // (a message's own SENDWITH is not Object's: the message SEND / SENDWITH goes in a message of its own)
                static const char source[] = "use arg rx2cppR, rx2cppM, rx2cppA\nrx2cppR~sendWith(rx2cppM, rx2cppA)\n"
                                             "if var('RESULT') then return result\nreturn\n";
                static const char messageSource[] = "use arg rx2cppR, rx2cppM, rx2cppA\n.message~new(rx2cppR, rx2cppM, 'A', rx2cppA)~send\n"
                                                    "if var('RESULT') then return result\nreturn\n";
                helper = messageSend ? rxobj::helperRoutine(t, t->NewRoutine("rx2cpp_message_send", messageSource, sizeof(messageSource) - 1))
                                     : rxobj::helperRoutine(t, t->NewRoutine("rx2cpp_routine_call", source, sizeof(source) - 1));
                if (helper != NULLOBJECT) rxobj::pinRef(t, (RexxObjectPtr)helper);
                else t->ClearCondition();
            }
            if (helper != NULLOBJECT) {
                RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size()));
                for (std::size_t i = 0; i < args.size(); i++)
                    if (!args[i].omitted) t->ArrayPut(arr, argObj(args[i]), i + 1);
                RexxArrayObject call = (RexxArrayObject)temps((RexxObjectPtr)t->ArrayOfThree((RexxObjectPtr)target,
                    temps((RexxObjectPtr)t->String(selector.c_str())), (RexxObjectPtr)arr));
                viaHelper = helper;
                r = temps(t->CallRoutine(helper, call));
            }
        }
    }
    // Under a security manager (the activation's: activationSecurity) the message is sent from a helper that runs under
    // it: the interpreter asks the sender's manager about a PROTECTED method (RexxObject::processProtectedMethod, the
    // top frame's: a helper activation takes its package's), as it would of this code interpreted.
    if (viaHelper == NULLOBJECT && !securityCallInProgress() && securityManagerObject(t, activationSecurity(t)) != NULLOBJECT) {
        static RexxRoutineObject secured = NULLOBJECT;
        if (secured == NULLOBJECT) {
            static const char source[] = "use arg rx2cppO, rx2cppM, rx2cppA\nrx2cppO~sendWith(rx2cppM, rx2cppA)\n"
                                         "if var('RESULT') then return result\nreturn\n";
            secured = helperRoutine(t, t->NewRoutine("rx2cpp_secured_send", source, sizeof(source) - 1));
            if (secured != NULLOBJECT) rxobj::pinRef(t, (RexxObjectPtr)secured);
            else t->ClearCondition();
        }
        if (secured != NULLOBJECT) {
            RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size()));
            for (std::size_t i = 0; i < args.size(); i++)
                if (!args[i].omitted) t->ArrayPut(arr, argObj(args[i]), i + 1);
            RexxArrayObject call = (RexxArrayObject)temps((RexxObjectPtr)t->ArrayOfThree((RexxObjectPtr)target,
                temps((RexxObjectPtr)t->String(selector.c_str())), (RexxObjectPtr)arr));
            viaHelper = secured;
            r = temps(t->CallRoutine(secured, call));
        }
    }
    // Up to two arguments and no omitted ones: no argument array is built.
    if (viaHelper != NULLOBJECT) {}
    else if (!holes && args.empty()) r = temps(t->SendMessage0((RexxObjectPtr)target, selector.c_str()));
    else if (!holes && args.size() == 1) r = temps(t->SendMessage1((RexxObjectPtr)target, selector.c_str(), argObj(args[0])));
    else if (!holes && args.size() == 2) {
        RexxObjectPtr a1 = argObj(args[0]), a2 = argObj(args[1]);
        r = temps(t->SendMessage2((RexxObjectPtr)target, selector.c_str(), a1, a2));
    } else {
        RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size()));
        // Omitted arguments stay holes at their positions (an array hole is an omitted ARG).
        for (std::size_t i = 0; i < args.size(); i++) {
            const Arg &a = args[i];
            if (a.omitted) continue;
            t->ArrayPut(arr, argObj(a), i + 1);
        }
        r = temps(t->SendMessage((RexxObjectPtr)target, selector.c_str(), arr));
    }
    if (t->CheckCondition()) {
        takePending(t, code, text, "error in message " + selector);
        return false;
    }
    if (r == NULLOBJECT) { out.kind = 0; return true; }
    {
        const char *data = nullptr; std::size_t length = 0;
        if (plainStringBytes(t, r, data, length)) { out.kind = 1; out.bytes.assign(data, length); return true; }
        // .true / .false (RexxInteger objects, the thread interface's own): their string values
        if (r == t->True()) { out.kind = 1; out.bytes.assign("1", 1); return true; }
        if (r == t->False()) { out.kind = 1; out.bytes.assign("0", 1); return true; }
    }
    if (isPlainString(t, r)) {
        RexxStringObject str = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(r));
        out.kind = 1; out.bytes.assign(t->StringData(str), t->StringLength(str));
    } else { out.kind = 2; out.obj = (void *)rxobj::pinRef(t, r); if (refStats().on) ++refStats().taken; }
    return true;
}
// RX2CPP_BIF_STATS=1: count the BIFs/String methods that went to the interpreter (printed at exit): the next native candidates.
inline bool bifStatsOn() { static const bool stats = std::getenv("RX2CPP_BIF_STATS") != nullptr; return stats; }
inline void bifStat(const std::string &name) {
    if (!bifStatsOn()) return;
    static std::mutex m;
    static std::map<std::string, std::size_t> counts;
    std::lock_guard<std::mutex> g(m);
    static const bool registered = (std::atexit([] { for (auto &c : counts) std::fprintf(stderr, "rx2cpp via interpreter: %s %zu\n", c.first.c_str(), c.second); }), true);
    (void)registered;
    ++counts[name];
}
// (a literal name: no string is made unless the statistics are on; the environment-symbol cache asks millions of times)
inline void bifStat(const char *name) { if (bifStatsOn()) bifStat(std::string(name)); }
// Delegated BIFs run in the host interpreter: a tiny routine per (name, omission pattern, NUMERIC settings), cached.
// receiver~selector(args) for a String receiver, executed under the caller's NUMERIC settings (omitted arguments stay omitted).
inline bool sendStringNumeric(std::string_view receiver, const std::string &selector, const std::vector<Arg> &args,
                              std::size_t digits, std::size_t fuzz, bool engineering, Result &out,
                              std::string &code, std::string &text) {
    RexxThreadContext *t = need();
    LocalRefs temps(t);
    static thread_local std::unordered_map<std::string, RexxRoutineObject> cache;
    std::string source = "numeric digits " + std::to_string(digits) + "; numeric fuzz " + std::to_string(fuzz) +
                         "; numeric form " + (engineering ? "engineering" : "scientific") + "; return arg(1)~'" + selector + "'(";   // (quoted: '+', '=', ...)
    for (std::size_t i = 0; i < args.size(); i++) {
        if (i) source += ",";
        if (!args[i].omitted) source += "arg(" + std::to_string(i + 2) + ")";
    }
    source += ")";
    RexxRoutineObject routine;
    auto it = cache.find(source);
    if (it == cache.end()) {
        routine = rxobj::helperRoutine(t, t->NewRoutine("rx2cpp_msg", source.c_str(), source.size()));
        if (routine == NULLOBJECT) { code = "98.900"; text = "cannot create message routine for " + selector; t->ClearCondition(); return false; }
        rxobj::pinRef(t, (RexxObjectPtr)routine);
        cache.emplace(source, routine);
    } else routine = it->second;
    RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size() + 1));
    t->ArrayPut(arr, temps((RexxObjectPtr)t->NewString(receiver.data(), receiver.size())), 1);
    for (std::size_t i = 0; i < args.size(); i++) {
        if (args[i].omitted) continue;
        t->ArrayPut(arr, args[i].obj ? (RexxObjectPtr)args[i].obj : temps((RexxObjectPtr)t->NewString(args[i].bytes.data(), args[i].bytes.size())), i + 2);
    }
    RexxObjectPtr r = temps(t->CallRoutine(routine, arr));
    if (t->CheckCondition()) {
        takePending(t, code, text, "error in message " + selector);
        return false;
    }
    if (r == NULLOBJECT) { out.kind = 0; return true; }
    if (isPlainString(t, r)) {
        RexxStringObject str = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(r));
        out.kind = 1; out.bytes.assign(t->StringData(str), t->StringLength(str));
    } else { out.kind = 2; out.obj = (void *)rxobj::pinRef(t, r); if (refStats().on) ++refStats().taken; }
    return true;
}
inline std::string callBif(const std::string &name, const std::vector<std::pair<bool, std::string>> &args,
                           std::size_t digits, std::size_t fuzz, bool engineering, const std::string &directives = std::string()) {
    RexxThreadContext *t = need();
    LocalRefs temps(t);
    bifStat(name);
    static thread_local std::unordered_map<std::string, RexxRoutineObject> cache;
    std::string source = "numeric digits " + std::to_string(digits) + "; numeric fuzz " + std::to_string(fuzz) +
                         "; numeric form " + (engineering ? "engineering" : "scientific") + "; return " + name + "(";
    for (std::size_t i = 0; i < args.size(); i++) {
        if (i) source += ",";
        if (args[i].first) source += "arg(" + std::to_string(i + 1) + ")";
    }
    source += ")";
    if (!directives.empty()) source += "\n" + directives + "\n";
    auto it = cache.find(source);
    RexxRoutineObject routine;
    if (it == cache.end()) {
        routine = rxobj::helperRoutine(t, t->NewRoutine("rx2cpp_bif", source.c_str(), source.size()));
        if (routine == NULLOBJECT) throw std::runtime_error("cannot create BIF routine for " + name);
        rxobj::pinRef(t, (RexxObjectPtr)routine);
        cache.emplace(source, routine);
    } else routine = it->second;
    RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size()));
    for (const auto &a : args) {
        if (a.first) t->ArrayAppend(arr, temps((RexxObjectPtr)t->NewString(a.second.data(), a.second.size())));
        else t->ArrayAppend(arr, (RexxObjectPtr)t->Nil());
    }
    RexxObjectPtr r = temps(t->CallRoutine(routine, arr));
    if (t->CheckCondition()) {
        std::string code, text;
        takePending(t, code, text, "error in " + name);
        rx::SyntaxCondition raised(code, text, false);
        for (const std::string &a : lastAdditional()) raised.substitutions.push_back(rx::Value::string(a));
        raised.conditionObject = rx::takeKeptCondition();
        rx::throwRaised(raised);
    }
    if (r == NULLOBJECT) return std::string();
    RexxStringObject str = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(r));
    return std::string(t->StringData(str), t->StringLength(str));
}
}
#endif
namespace rx {
// A compiled instance that has no interpreter object yet (dual representation). Handing it to the interpreter creates one.
struct NativeRefBase : ObjectDispatch {
    virtual void *materialize() = 0;   // the interpreter object (valid for the current native call)
    NativeRefBase *asNativeRef() override { return this; }
};
// Hooks installed by a generated library: package classes created natively, and SELF of a natively dispatched method.
inline std::optional<Value> (*packageClassHook)(const std::string &) = nullptr;
// An interpreter object that is a live instance of one of this library's compiled classes comes back as that native
// instance (its compiled methods then run directly). The hook takes over the global reference it is given.
inline std::optional<Value> (*adoptHook)(void *globalRef) = nullptr;
inline std::optional<Value> (*selfObjectHook)() = nullptr;
struct EnvObject;
// Installed by a generated library with ::ROUTINEs: runs routine~CALL / ~CALLWITH natively when the receiver is one of
// its compiled routines (ours set); otherwise ours stays false and the message goes to the interpreter.
inline MessageResult (*&routineCallHook())(void *routine, const std::string &selector, const std::vector<Value> &args, bool &ours) {
    static MessageResult (*hook)(void *, const std::string &, const std::vector<Value> &, bool &) = nullptr;
    return hook;
}
struct EnvObject : ObjectDispatch {   // (SourcedExecutable below is one too: the same object, one message apart)
    void *handle;
    explicit EnvObject(void *h) : handle(h) {}
    EnvObject *asEnv() override { return this; }
    ~EnvObject() override { rxobj::release(handle); }
    // A global reference from the interpreter as a Value: a compiled instance of this library, or an interpreter object.
    static Value adopt(void *globalRef) {
        if (adoptHook) if (auto v = adoptHook(globalRef)) return std::move(*v);
        return Value::fromObject(std::make_shared<EnvObject>(globalRef));
    }
    static Value wrap(const rxobj::Result &r) {
        if (r.kind == 2) return adopt(r.obj);
        return Value::string(r.bytes);
    }
    // A compiled stem object crosses once: it becomes an interpreter stem holding its contents, and the compiled object
    // forwards to that stem from then on (both sides share one stem), as in the hosted tier.
    // (DropStemElement leaves an element that exists without a value, as DROP does; one that does not exist is made first)
    static bool dropStemElement(RexxThreadContext *t, RexxStemObject stem, const std::string &tail) {
        if (tail.find('\0') != std::string::npos) return false;
        t->SetStemElement(stem, tail.c_str(), (RexxObjectPtr)t->NullString());
        t->DropStemElement(stem, tail.c_str());
        return true;
    }
    static void *stemHandle(StemObject &st) {
        std::lock_guard<rx::SpinLock> g(st.lock);
        if (st.remote) {
            if (auto *e = rx::envOf(st.remote.get())) return e->handle;
            throw std::runtime_error("stem object is bound to a non-interpreter object");
        }
        RexxThreadContext *t = rxobj::need();
        rxobj::LocalRefs temps(t);
        RexxStemObject stem = t->NewStem(st.name.c_str());
        void *h = (void *)rxobj::pinRef(t, (RexxObjectPtr)stem);
        auto one = [&](const Value &v) -> RexxObjectPtr {
            std::vector<rxobj::Arg> c; convert({v}, c);
            return c[0].obj ? (RexxObjectPtr)c[0].obj : temps((RexxObjectPtr)t->NewString(c[0].bytes.data(), c[0].bytes.size()));
        };
        if (st.dflt) {
            t->SendMessage1((RexxObjectPtr)stem, "[]=", one(*st.dflt));
            if (t->CheckCondition()) { t->ClearCondition(); throw std::runtime_error("cannot set the stem default"); }
        }
        st.takeElements([&](const std::string &tail, const Value &v) { t->SetStemElement(stem, tail.c_str(), one(v)); });
        // (an element dropped under the default stays without a value)
        if (st.dflt) for (const std::string &tail : st.dropped) if (!st.aliasOf(tail)) dropStemElement(t, stem, tail);
        st.dflt.reset(); st.dropped.clear();
        st.remote = std::make_shared<EnvObject>(h);
        return h;
    }
    static void convert(const std::vector<Value> &args, std::vector<rxobj::Arg> &out) {
        for (const Value &v : args) {
            rxobj::Arg a;
            if (v.isObject()) {
                auto *k = rx::envOf(v.object.get());
                if (!k && dynamic_cast<NilObject *>(v.object.get())) {
                    a.obj = rxobj::nilObject();
                    if (!a.obj) throw std::runtime_error(".NIL cannot be passed to interpreter messages here");
                    out.push_back(std::move(a));
                    continue;
                }
                if (!k) {
                    if (auto *st = dynamic_cast<StemObject *>(v.object.get())) {
                        a.obj = stemHandle(*st);
                        out.push_back(std::move(a));
                        continue;
                    }
                    if (auto *n = rx::nativeRefOf(v.object.get())) {
                        a.obj = n->materialize();
                        if (a.obj && rxobj::current)
                            a.hold = std::shared_ptr<void>((void *)rxobj::pinRef(rxobj::current, (RexxObjectPtr)a.obj),
                                                           [](void *h) { if (rxobj::current) rxobj::unpinRef(rxobj::current, h); });
                        out.push_back(std::move(a));
                        continue;
                    }
                    throw std::runtime_error(std::string("only interpreter objects can be passed to interpreter messages (") +
                                             typeid(*v.object).name() + ")");
                }
                if (k->handle == nullptr) a.omitted = true;   // rx::omittedArgument()
                else a.obj = k->handle;
            } else a.bytes = v.bytes;
            out.push_back(std::move(a));
        }
    }
    bool isNilObject() const override { return handle && handle == (void *)rxobj::nilObject(); }
    // Not of a built-in class (its class is not from the REXX package): its string value through REQUEST('STRING').
    // Per class, remembered (the class pinned, so its address stays its own).
    bool requestsString() const override {
        RexxThreadContext *t = rxobj::need();
        rxobj::LocalRefs temps(t);
        RexxObjectPtr cls = temps(t->SendMessage0((RexxObjectPtr)handle, "CLASS"));
        if (t->CheckCondition() || cls == NULLOBJECT) { t->ClearCondition(); return false; }
        static std::mutex gate;
        static std::unordered_map<void *, bool> known;
        { std::lock_guard<std::mutex> g(gate); auto it = known.find((void *)cls); if (it != known.end()) return it->second; }
        bool user = false;
        RexxObjectPtr pkg = temps(t->SendMessage0(cls, "PACKAGE"));
        if (t->CheckCondition()) t->ClearCondition();
        // a class made at run time (.object~subclass(...), .class~new) has no package: not built in either (its instances'
        // behaviour is not primitive: RexxInternalObject::isBaseClass)
        else if (pkg == NULLOBJECT || pkg == t->Nil()) user = true;
        else {
            RexxObjectPtr name = temps(t->SendMessage0(pkg, "NAME"));
            if (t->CheckCondition()) t->ClearCondition();
            else if (name != NULLOBJECT) user = std::string(t->ObjectToStringValue(name)) != "REXX";
        }
        rxobj::pinRef(t, cls);
        std::lock_guard<std::mutex> g(gate);
        known[(void *)cls] = user;
        return user;
    }
    // .Array [] / []= with one index, for an object of the Array class itself (a subclass may override them) that is
    // one-dimensional with items (only an empty array can become multi-dimensional): ArrayClass::getRexx / putRexx
    // for a positive whole-number index written plainly ("17"), done through the native API's ArrayAt / ArrayPut
    // instead of a message (no index or selector string, no index parsing, two interpreter entries instead of six).
    // An empty slot, any other index, or any other array goes through the message.
    mutable signed char plainArray = -1;     // -1 not known yet, 0 no, 1 yes
    static bool plainIndex(const Value &v, std::size_t &index) {
        if (v.isObject()) return false;
        const std::string &s = v.bytes.str();
        if (s.empty() || s.size() > 8 || s[0] < '1' || s[0] > '9') return false;
        std::size_t n = 0;
        for (char c : s) { if (c < '0' || c > '9') return false; n = n * 10 + static_cast<std::size_t>(c - '0'); }
        index = n;
        return true;
    }
    bool isPlainArray() const {
        if (plainArray >= 0) return plainArray == 1;
        RexxThreadContext *t = rxobj::need();
        bool yes = false;
        if (t->IsArray((RexxObjectPtr)handle)) {
            static thread_local RexxObjectPtr arrayClass = NULLOBJECT;
            if (arrayClass == NULLOBJECT) arrayClass = rxobj::pinRef(t, (RexxObjectPtr)t->FindClass("ARRAY"));
            rxobj::LocalRefs temps(t);
            RexxObjectPtr cls = temps(t->SendMessage0((RexxObjectPtr)handle, "CLASS"));
            if (t->CheckCondition()) t->ClearCondition();
            else yes = cls == arrayClass && t->ArraySize((RexxArrayObject)handle) > 0 &&
                       t->ArrayDimension((RexxArrayObject)handle) == 1;
            // (an empty array is asked again next time: it may still get items, or dimensions)
            if (!yes && cls == arrayClass && t->ArraySize((RexxArrayObject)handle) == 0) return false;
        }
        plainArray = yes ? 1 : 0;
        return yes;
    }
    std::optional<MessageResult> arrayAccess(const std::string &selector, const std::vector<Value> &args) const {
        std::size_t index = 0;
        if (selector.size() == 2 && rx::eqLit(selector, "[]") && args.size() == 1) {
            if (!plainIndex(args[0], index) || !isPlainArray()) return std::nullopt;
            RexxThreadContext *t = rxobj::need();
            RexxObjectPtr r = t->ArrayAt((RexxArrayObject)handle, index);
            if (r == NULLOBJECT) return std::nullopt;       // empty or beyond the end: the message answers .nil
            {
                const char *data = nullptr; std::size_t length = 0;
                if (rxobj::plainStringBytes(t, r, data, length)) {
                    Value v = Value::string(std::string(data, length));
                    t->ReleaseLocalReference(r);
                    return MessageResult(std::move(v));
                }
            }
            if (t->IsString(r)) {
                Value v = Value::string(std::string(t->StringData((RexxStringObject)r), t->StringLength((RexxStringObject)r)));
                t->ReleaseLocalReference(r);
                return MessageResult(std::move(v));
            }
            rxobj::Result out;
            if (rxobj::isPlainString(t, r)) {
                RexxStringObject s = t->ObjectToString(r);
                out.kind = 1; out.bytes.assign(t->StringData(s), t->StringLength(s));
                t->ReleaseLocalReference((RexxObjectPtr)s);
            } else { out.kind = 2; out.obj = (void *)rxobj::pinRef(t, r); }
            t->ReleaseLocalReference(r);
            return MessageResult(wrap(out));
        }
        if (selector.size() == 3 && rx::eqLit(selector, "[]=") && args.size() == 2) {
            if (!plainIndex(args[1], index) || !isPlainArray()) return std::nullopt;
            const Value &v = args[0];
            if (v.isObject()) {
                auto *e = rx::envOf(v.object.get());
                if (!e || !e->handle) return std::nullopt;   // native objects, omitted: the message path converts them
                rxobj::need()->ArrayPut((RexxArrayObject)handle, (RexxObjectPtr)e->handle, index);
                return MessageResult(std::nullopt);
            }
            RexxThreadContext *t = rxobj::need();
            RexxObjectPtr s = (RexxObjectPtr)t->NewString(v.bytes.str().data(), v.bytes.size());
            t->ArrayPut((RexxArrayObject)handle, s, index);
            t->ReleaseLocalReference(s);
            return MessageResult(std::nullopt);
        }
        return std::nullopt;
    }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        if (!selector.empty() && selector[0] == '[') if (auto fast = arrayAccess(selector, args)) return *fast;
        if (trappedSendHook()) if (auto trapped = trappedSendHook()(handle, selector, args)) return *trapped;
        // .nil~isNil: Object's ISNIL (RexxObject::isNilRexx), the interpreter's .NIL itself
        if (args.empty() && selector.size() == 5 && rx::eqLit(selector, "ISNIL") && isNilObject()) return Value::string("1");
        // routine~CALL / ~CALLWITH of a routine compiled in this library: run it here (routineCallHook), its arguments
        // staying native (no interpreter frame, no interpreter copy of an argument array)
        if (routineCallHook() && (selector.size() == 4 || selector.size() == 8) &&
            (rx::eqLit(selector, "CALL") || rx::eqLit(selector, "CALLWITH"))) {
            bool ours = false;
            MessageResult r = routineCallHook()(handle, selector, args, ours);
            if (ours) return r;
        }
        {
            MessageResult answer;
            if (sent(handle, selector, args, answer)) return answer;
        }
        throwSendError();
    }
    // The message sent: its answer, or false with the error in sendError(), to be thrown (throwSendError) by a caller that
    // has nothing left to destroy: each frame with something to destroy costs the unwinding of an error some 23,000
    // instructions, as much as a third of the interpreter's own work for it.
    struct SendError { std::string code, text; std::shared_ptr<ObjectDispatch> object; };
    static SendError &sendError() { static thread_local SendError e; return e; }
    static bool sent(void *handle, const std::string &selector, const std::vector<Value> &args, MessageResult &answer) {
        std::vector<rxobj::Arg> in; convert(args, in);
        rxobj::Result r;
        SendError &e = sendError();
        std::string code, text;
        if (!rxobj::send(handle, selector, in, r, code, text)) {
            if (code.compare(0, 3, "97.") == 0 && noMethodHook()) noMethodHook()(handle, selector, args, code);
            e.code = std::move(code); e.text = std::move(text);
            return false;
        }
        if (r.kind != 0) answer = wrap(r);
        return true;
    }
    static bool sendErrorThrown();
    static NoMethod unknownMessage() {
        NoMethod missing(sendError().text);
        for (const std::string &a : rxobj::lastAdditional()) missing.substitutions.push_back(Value::string(a));
        missing.conditionObject = takeKeptCondition();
        return missing;
    }
    static SyntaxCondition raisedError() {
        SyntaxCondition condition(sendError().code, sendError().text, false);
        for (const std::string &a : rxobj::lastAdditional()) condition.substitutions.push_back(Value::string(a));
        condition.conditionObject = std::move(sendError().object);
        return condition;
    }
    [[noreturn, gnu::noinline]] static void throwSendThrown() {   // (throwRaised looks at what was thrown)
        SyntaxCondition condition = raisedError();
        throwRaised(condition);
    }
    [[noreturn, gnu::noinline]] static void throwSendError() {
        if (sendError().code == "97.1") throw unknownMessage();
        throwCallError();
    }
    [[noreturn, gnu::noinline]] static void throwCallError() {
        if (sendErrorThrown()) throwSendThrown();
        throw raisedError();
    }
    // == and \== of an object that runs Object's own (a Routine compared with .nil: once per clause in the Rexx
    // Parser): identity, answered here for a string, .nil or another interpreter object (asked once per object).
    // (asked at the second comparison of the same object: a wrapper used once is compared by the interpreter, one send
    // instead of three)
    int identityEquality = -1;
    unsigned comparisons = 0;
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        const bool strict = selector.size() == 2 && selector[0] == '=' && selector[1] == '=';
        const bool notStrict = selector.size() == 3 && selector[0] == '\\' && selector[1] == '=' && selector[2] == '=';
        if ((strict || notStrict) && handle) {
            void *other = nullptr; bool known = false;
            if (!rhs.isObject()) known = true;   // a string is never this object
            else if (rhs.object->isNilObject()) { other = rxobj::nilObject(); known = other != nullptr; }
            else if (auto *e = rx::envOf(rhs.object.get())) { other = e->handle; known = other != nullptr; }
            if (known && (identityEquality >= 0 || ++comparisons >= 2)) {
                if (identityEquality < 0) identityEquality = rxobj::objectIdentityEquality(handle) ? 1 : 0;
                if (identityEquality == 1) return Value::string((other == handle) == strict ? "1" : "0");
            }
        }
        auto r = sendMessage(selector, {rhs});
        if (!r) throw std::runtime_error("operator message returned no value: " + selector);
        return *r;
    }
    Value sendUnary(const std::string &selector) override {
        auto r = sendMessage(selector, {});
        if (!r) throw std::runtime_error("operator message returned no value: " + selector);
        return *r;
    }
    std::string display() const override {
        std::vector<rxobj::Arg> none; rxobj::Result r; std::string code, text;
        if (!rxobj::send(handle, "STRING", none, r, code, text) || r.kind != 1)
            throw std::runtime_error("object has no string value");
        return r.bytes;
    }
};
#ifdef RX2CPP_HOST_API
// Install the interpreter String fallback (done at every native entry; cheap and idempotent).
inline MessageResult hostStringNumeric(const Value &receiver, const std::string &selector, const std::vector<Value> &args);
// (false: an error, in EnvObject::sendError)
inline bool hostStringSent(const Value &receiver, const std::string &selector, const std::vector<Value> &args, MessageResult &answer) {
    // Only numeric-sensitive String methods need a routine that carries the caller's NUMERIC settings (a routine call starts a
    // whole activity and is slow); all others are a plain message send.
    static const std::unordered_set<std::string> numericSensitive{
        "ABS","CEILING","FLOOR","ROUND","TRUNC","FORMAT","SIGN","MAX","MIN","SQRT","C2D","D2C","X2D","D2X","B2X","X2B","DATATYPE",
        "+","-","*","/","%","//","**","=","\\=","<",">","<=",">=","<>","><","==","\\==","COMPARE","ISINTEGER","ISWHOLE"};
    std::string upperSelector = selector;
    for (char &c : upperSelector) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    // RX2CPP_STRING_FALLBACK_STATS=1 prints, at exit, which String messages still reach the interpreter (the next BIFs to mirror).
    struct Stats {
        std::unordered_map<std::string, unsigned long> counts; bool on = std::getenv("RX2CPP_STRING_FALLBACK_STATS") != nullptr;
        ~Stats() { if (on) for (auto &kv : counts) std::fprintf(stderr, "string fallback %s %lu\n", kv.first.c_str(), kv.second); }
    };
    static Stats stats;
    if (stats.on) stats.counts[upperSelector]++;
    if (numericSensitive.count(upperSelector)) { answer = hostStringNumeric(receiver, selector, args); return true; }
    EnvObject str(rxobj::stringHandle(receiver.bytes));
    if (trappedSendHook()) if (auto trapped = trappedSendHook()(str.handle, selector, args)) { answer = std::move(*trapped); return true; }
    return EnvObject::sent(str.handle, selector, args, answer);
}
inline MessageResult hostStringMessage(const Value &receiver, const std::string &selector, const std::vector<Value> &args) {
    {
        MessageResult answer;
        if (hostStringSent(receiver, selector, args, answer)) return answer;
    }
    EnvObject::throwSendError();
}
inline MessageResult hostStringNumeric(const Value &receiver, const std::string &selector, const std::vector<Value> &args) {
    std::vector<rxobj::Arg> in; EnvObject::convert(args, in);
    const ActivationNumeric def;
    const ActivationNumeric &n = currentNumeric ? *currentNumeric : def;
    rxobj::Result r; std::string code, text;
    if (!rxobj::sendStringNumeric(receiver.bytes, selector, in, n.digits, n.fuzz, n.engineering, r, code, text)) {
        SyntaxCondition raised(code, text, false);
        for (const std::string &a : rxobj::lastAdditional()) raised.substitutions.push_back(Value::string(a));
        raised.conditionObject = takeKeptCondition();
        throwRaised(raised);
    }
    if (r.kind == 0) return std::nullopt;
    return EnvObject::wrap(r);
}
inline const bool hostStringFallbackInstalled = (stringMessageFallback() = &hostStringMessage, true);
inline MessageResult hostNilMessage(const std::string &selector, const std::vector<Value> &args) {
    RexxThreadContext *t = rxobj::need();
    EnvObject nil((void *)rxobj::pinRef(t, t->Nil()));   // the interpreter's own .NIL (released with this wrapper)
    return nil.sendMessage(selector, args);
}
inline const bool hostNilFallbackInstalled = (nilMessageFallback() = &hostNilMessage, true);
#endif
#ifdef RX2CPP_HOST_API
inline Value envClass(const std::string &name);
// .CONTEXT inside a native library method: PACKAGE is the library's package; other RexxContext methods fail loudly
// (a compiled method has no interpreter activation to describe).
// A combined library's package as seen from code of one of its source files (compile_program.sh, combine_package.rex):
// NAME is that file's name, as interpreted (the Rexx Parser finds its resources/ next to its own file); any other
// message, and the object handed to the interpreter, is the library's package.
// The answers of the library package's FINDROUTINE (Routine objects), kept: a package's routines and the public routines
// of the packages it requires are fixed once loaded. Compiled code changing the package (ADDROUTINE, ADDPACKAGE, ...)
// empties it. (Interpreted code changing a compiled library's package is not seen.)
struct PackageRoutines { std::mutex lock; std::unordered_map<std::string, Value> found; };
inline PackageRoutines &packageRoutines() { static PackageRoutines *p = new PackageRoutines; return *p; }
inline MessageResult libraryPackageMessage(EnvObject &package, const std::string &selector, const std::vector<Value> &args) {
    auto caselessEquals = [](const std::string &a, const char *b) {
        const std::size_t n = std::strlen(b);
        if (a.size() != n) return false;
        for (std::size_t i = 0; i < n; i++)
            if (std::toupper(static_cast<unsigned char>(a[i])) != static_cast<unsigned char>(b[i])) return false;
        return true;
    };
    static const char *const changes[] = {"ADDROUTINE", "ADDPUBLICROUTINE", "ADDPACKAGE", "LOADPACKAGE", "LOADLIBRARY",
                                          "ADDCLASS", "ADDPUBLICCLASS"};
    if (args.size() == 1 && !args[0].isObject() && caselessEquals(selector, "FINDROUTINE")) {
        std::string key = args[0].bytes.str();
        for (char &c : key) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        PackageRoutines &r = packageRoutines();
        {
            std::lock_guard<std::mutex> g(r.lock);
            auto it = r.found.find(key);
            if (it != r.found.end()) return it->second;
        }
        MessageResult result = package.sendMessage(selector, args);
        if (result && result->isObject() && !result->object->isNilObject()) {
            std::lock_guard<std::mutex> g(r.lock);
            r.found.insert_or_assign(key, *result);
        }
        return result;
    }
    for (const char *c : changes) if (caselessEquals(selector, c)) {
        std::lock_guard<std::mutex> g(packageRoutines().lock);
        packageRoutines().found.clear();
        break;
    }
    return package.sendMessage(selector, args);
}
// The library's package as compiled code sees it (.context~package): in a combined library, named after the source file
// of the code (`path`; '' is the library's own name).
struct PackageView final : NativeRefBase {
    std::string path;
    std::shared_ptr<EnvObject> package;
    PackageView(std::string p, std::shared_ptr<EnvObject> pkg) : path(std::move(p)), package(std::move(pkg)) {}
    void *materialize() override { return package->handle; }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        if (args.empty() && !path.empty() && rx::eqLit(selector, "NAME")) return Value::string(path);
        return libraryPackageMessage(*package, selector, args);
    }
    Value sendBinary(const std::string &selector, const Value &rhs) override { return package->sendBinary(selector, rhs); }
    Value sendUnary(const std::string &selector) override { return package->sendUnary(selector); }
    std::string display() const override { return package->display(); }
};
struct LibraryContext final : ObjectDispatch {
    std::string sourcePath;   // the source file of the code using it, in a combined library ('' otherwise)
    LibraryContext() = default;
    explicit LibraryContext(std::string p) : sourcePath(std::move(p)) {}
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &) override {
        if (rx::eqLit(selector, "PACKAGE") && rxobj::libraryPackage() != NULLOBJECT) {
            // (the package object made once: kept for the life of the library)
            static const std::shared_ptr<EnvObject> pkg =
                std::make_shared<EnvObject>((void *)rxobj::pinRef(rxobj::need(), rxobj::libraryPackage()));
            static const Value library = Value::fromObject(std::make_shared<PackageView>(std::string(), pkg));
            if (!sourcePath.empty()) return Value::fromObject(std::make_shared<PackageView>(sourcePath, pkg));
            return library;
        }
        throw SyntaxCondition("98.926", ".CONTEXT~" + selector + " is not available in compiled code", false);
    }
    std::string display() const override { return "a RexxContext"; }
};
// ---- The TRACEBACK of an error in compiled code ----
// The interpreter sees compiled code as native activations called through small stubs, and its helpers as routines of
// their own. In the condition object it made, those lines give way to the clauses of the compiled code that ran
// (frames: when it was raised; none: the code running now), formatted as PackageClass::traceBack does; the lines of
// interpreted code between them stay. STACKFRAMES keeps the interpreter's own frames (a program cannot make one)
// without the helpers' and stubs'. POSITION and PROGRAM follow the first line. An object with nothing of ours in it (it
// was put right where the error first met compiled code) is left alone.
// Few questions go to the interpreter, since errors can be frequent: the lines of TRACEBACK say which frames are native and
// name them; helper: the first frame is known to be a helper's (rxobj::conditionObject).
// STACKFRAMES of compiled code: StackFrame and RexxContext have no NEW for a program, nor for a subclass of theirs. So
// compiled activations have stand-ins, of classes of a helper's that answer the same messages (CLASS and ISA as the
// built-in ones). Not known: INVOCATION, and a frame's CONTEXT (.nil).
} namespace rxobj {
struct StandIns { RexxObjectPtr frame = NULLOBJECT, context = NULLOBJECT; };
inline const StandIns &standIns(RexxThreadContext *t) {
    static StandIns made;
    static bool tried = false;
    if (tried || libraryPackage() == NULLOBJECT) return made;
    tried = true;
    static const char *source =
        "use arg rx2cppAsk\n.StackFrame~ask(rx2cppAsk); .RexxContext~ask(rx2cppAsk)\nreturn .array~of(.StackFrame, .RexxContext)\n"
        "::class 'StackFrame'\n::method ask class\n  expose ask\n  use arg ask\n::method asked class\n  expose ask\n  return ask\n"
        "::method class\n  return rexx:StackFrame\n::method isA\n  use strict arg class\n  return rexx:StackFrame~isSubclassOf(class)\n"
        "::method isInstanceOf\n  use strict arg class\n  return rexx:StackFrame~isSubclassOf(class)\n"
        "::method init\n  expose type name executable target arguments line traceLine\n  use arg type, name, executable, target, arguments, line, traceLine\n"
        "::attribute type get\n::attribute name get\n::attribute target get\n::attribute arguments get\n::attribute line get\n::attribute traceLine get\n"
        "::method executable\n  expose executable\n  return self~class:super~asked~call(executable, 'EXECUTABLE')\n"
        "::method context\n  return .nil\n::method invocation\n  return .nil\n"
        "::method string\n  expose traceLine\n  return traceLine\n::method makeString\n  expose traceLine\n  return traceLine\n"
        "::class 'RexxContext'\n::method ask class\n  expose ask\n  use arg ask\n::method asked class\n  expose ask\n  return ask\n"
        "::method class\n  return rexx:RexxContext\n::method isA\n  use strict arg class\n  return rexx:RexxContext~isSubclassOf(class)\n"
        "::method isInstanceOf\n  use strict arg class\n  return rexx:RexxContext~isSubclassOf(class)\n"
        "::method init\n  expose id\n  use arg id\n";
    std::string text(source);
    for (const char *m : {"args", "condition", "copy", "digits", "executable", "form", "fuzz", "interpreter", "invocation", "line", "name",
                          "package", "rs", "stackFrames", "thread", "variables"})
        text += std::string("::method ") + m + "\n  expose id\n  use strict arg\n  return self~class:super~asked~call(id, '" + m + "')\n";
    RexxDirectoryObject all = t->GetPackageRoutines((RexxPackageObject)libraryPackage());
    RexxObjectPtr ask = all != NULLOBJECT ? t->DirectoryAt(all, "RX2CPP_CONTEXT") : NULLOBJECT;
    if (ask == NULLOBJECT) { if (t->CheckCondition()) t->ClearCondition(); return made; }
    RexxRoutineObject r = helperRoutine(t, t->NewRoutine("rx2cpp_context", text.c_str(), text.size()));
    RexxObjectPtr classes = r != NULLOBJECT ? t->CallRoutine(r, t->ArrayOfOne(ask)) : NULLOBJECT;
    if (classes == NULLOBJECT || t->CheckCondition()) { if (t->CheckCondition()) t->ClearCondition(); return made; }
    made.frame = pinRef(t, t->ArrayAt((RexxArrayObject)classes, 1));
    made.context = pinRef(t, t->ArrayAt((RexxArrayObject)classes, 2));
    return made;
}
inline bool isStandIn(RexxThreadContext *t, RexxObjectPtr o, RexxObjectPtr cls) {
    return cls != NULLOBJECT && o != NULLOBJECT && t->IsInstanceOf(o, (RexxClassObject)cls);
}
} namespace rx {
// The clause of a loop that runs in the interpreter (rx::rollLoop), from the helper's line of a traceback: INTERPRET's
// carries its entry (RX2CPP_ROLL's third argument), the DO its counter's name; any other is the source's, found by line
// and text. The compiled frame, and the line SIGL gets, are then at that clause.
inline void rolledClause(TraceFrame &f, const std::string &line) {
    const std::size_t star = line.find(" *-* ");
    if (star == std::string::npos) return;
    const std::size_t from = line.find_first_not_of(' ');
    const std::size_t number = from < star ? std::strtoull(line.c_str() + from, nullptr, 10) : 0;
    const std::size_t begin = line.find_first_not_of(' ', star + 5);
    const std::string text = begin == std::string::npos ? std::string() : line.substr(begin);
    unsigned at = f.rolled->first;
    const std::size_t roll = text.find("RX2CPP_ROLL(");
    if (roll != std::string::npos) {
        std::size_t c = text.find(',', roll);
        if (c != std::string::npos) c = text.find(',', c + 1);
        if (c != std::string::npos) at = static_cast<unsigned>(std::strtoul(text.c_str() + c + 1, nullptr, 10));
    }
    else if (text.find("rx2cpplc") == std::string::npos) {
        bool found = false;
        for (unsigned k = f.rolled->first; k <= f.rolled->last && !found; ++k) if (f.table[k].line == number && text == f.table[k].text) { at = k; found = true; }
        for (unsigned k = f.rolled->last + 1; k-- > f.rolled->first && !found;) if (f.table[k].line == number) { at = k; found = true; }
    }
    if (at < f.rolled->first || at > f.rolled->last) return;
    // (the helper's clause has the loop's own indentation; a body that can trace has no depths in its table)
    if (begin != std::string::npos) f.indent = static_cast<int>((begin - (star + 5)) / 2) - f.rolledShift;
    f.clause = &f.table[at];
    for (CodeFrame *live = threadState().frames; live; live = live->up)
        if (live->rolled == f.rolled) { live->at = at; if (live->rolledLine) *live->rolledLine = f.table[at].line; break; }
}
// The frame of a clause that rx2cpp changed, with the clause as it was written.
inline RexxObjectPtr rewrittenStackFrame(RexxThreadContext *t, RexxObjectPtr standIn, RexxObjectPtr frame, const std::string &line, const std::string &name) {
    rxobj::LocalRefs temps(t);
    RexxArrayObject a = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(7));
    std::size_t i = 0;
    for (const char *what : {"TYPE", "NAME", "", "TARGET", "ARGUMENTS", "LINE"}) {
        ++i;
        RexxObjectPtr v = i == 2 && !name.empty() ? temps((RexxObjectPtr)t->NewString(name.data(), name.size())) : *what ? temps(t->SendMessage0(frame, what)) : (RexxObjectPtr)t->NullString();
        t->ArrayPut(a, v != NULLOBJECT ? v : t->Nil(), i);
    }
    t->ArrayPut(a, temps((RexxObjectPtr)t->NewString(line.data(), line.size())), 7);
    return t->SendMessage(standIn, "NEW", a);
}
// The stand-in for a frame of compiled code (RexxActivation::createStackFrame): line is its line of the traceback.
RexxObjectPtr compiledStackFrame(RexxThreadContext *t, RexxObjectPtr standIn, const TraceFrame &f, const std::string &line, const std::string &program);
inline void compiledTracebackLines(RexxObjectPtr object, const std::shared_ptr<TraceFrames> &raisedIn, bool helper) {
    RexxThreadContext *t = rxobj::need();
    if (object == NULLOBJECT || !t->IsDirectory(object)) return;
    RexxDirectoryObject d = (RexxDirectoryObject)object;
    rxobj::LocalRefs temps(t);   // (every reference is given back: an error in a loop would fill the activation's table)
    RexxObjectPtr stack = temps(t->DirectoryAt(d, "STACKFRAMES"));
    if (stack == NULLOBJECT || stack == t->Nil()) return;
    const std::shared_ptr<TraceFrames> ours = raisedIn ? raisedIn : liveFrames();
    if (!ours) return;
    RexxObjectPtr all = temps(t->SendMessage0(stack, "ALLITEMS"));
    if (all == NULLOBJECT || !t->IsArray(all)) { t->ClearCondition(); return; }
    RexxObjectPtr traceback = temps(t->DirectoryAt(d, "TRACEBACK"));
    if (traceback == NULLOBJECT || traceback == t->Nil()) return;
    RexxObjectPtr allLines = temps(t->SendMessage0(traceback, "ALLITEMS"));
    if (allLines == NULLOBJECT || !t->IsArray(allLines)) { t->ClearCondition(); return; }
    const std::size_t lineCount = t->ArraySize((RexxArrayObject)allLines);
    auto text = [&](RexxObjectPtr o) -> std::string { return o != NULLOBJECT && o != t->Nil() ? std::string(t->ObjectToStringValue(o)) : std::string(); };
    auto starts = [](const std::string &s, const char *p) { return s.compare(0, std::strlen(p), p) == 0; };
    struct Shown {   // a line, and the interpreter's frame when it is its own; or a compiled one
        std::string first; RexxObjectPtr second; const TraceFrame *own = nullptr;
        bool compile = false;     // (a string's translation error: its frame has the program's name)
        bool rewritten = false;   // (a clause of an INTERPRET string that interpretStateCalls changed: its frame has the changed text)
        Shown(std::string l, RexxObjectPtr f, const TraceFrame *o = nullptr) : first(std::move(l)), second(f), own(o) {}
    };
    std::vector<Shown> out;
    std::string program, position, mainName;
    std::size_t next = 0;
    std::unordered_set<std::size_t> ownStrings;   // (all of them: clauses of the program)
    std::vector<std::size_t> stringLines;   // (the lines of out that are clauses of the string being read)
    bool changed = false, inString = false, foreignTop = false, viaHelper = false;
    bool clauseSeen = false;   // a line of Rexx code is in out (the native methods above it have no line: POSITION is the code's)
    const std::size_t n = t->ArraySize((RexxArrayObject)all);
    auto drop = [&] { changed = true; if (!clauseSeen) foreignTop = true; };
    auto packageOf = [&](RexxObjectPtr f) -> std::string {
        RexxObjectPtr e = temps(t->SendMessage0(f, "EXECUTABLE"));
        RexxObjectPtr p = e != NULLOBJECT && e != t->Nil() ? temps(t->SendMessage0(e, "PACKAGE")) : NULLOBJECT;
        return p != NULLOBJECT && p != t->Nil() ? text(temps(t->SendMessage0(p, "NAME"))) : std::string();
    };
    // (an object that has been put right already has stand-ins for compiled frames)
    const RexxObjectPtr standIn = rxobj::standIns(t).frame;
    bool done = n != lineCount;
    for (std::size_t i = 1; i <= n && !done; ++i) done = rxobj::isStandIn(t, temps(t->ArrayAt((RexxArrayObject)all, i)), standIn);
    for (std::size_t i = 1; i <= n && !done; ++i) {
        if (helper && i == 1) { drop(); continue; }
        RexxObjectPtr f = temps(t->ArrayAt((RexxArrayObject)all, i));
        std::string line = text(temps(t->ArrayAt((RexxArrayObject)allLines, i)));
        // "       *-* Compiled method "NAME" with scope "SCOPE"." (NativeActivation::createStackFrame); a clause has a number
        const bool native = starts(line, "       *-* Compiled ");
        const std::size_t asItWas = line.size();
        if (!native) for (std::size_t at; (at = line.find("rx2cpp_1_context('")) != std::string::npos;) {
            const std::size_t end = line.find("')", at + 18);
            if (end != std::string::npos) line.erase(end, 2);
            line.erase(at, 18); changed = true;
        }
        if (!native) for (const char *prefix : {"rx2cpp_0_", "rx2cpp_1_", "RX2CPP_0_", "RX2CPP_1_"})   // (interpretStateCalls)
            for (std::size_t at; (at = line.find(prefix)) != std::string::npos;) { line.erase(at, 9); changed = true; }
        std::string name, type, packageName;
        if (native) {
            const std::size_t a = line.find('"'), b = a == std::string::npos ? a : line.find('"', a + 1);
            if (b != std::string::npos) name = line.substr(a + 1, b - a - 1);
        }
        else {
            packageName = packageOf(f);
            if (packageName == "INTERPRET") { name = text(temps(t->SendMessage0(f, "NAME"))); type = text(temps(t->SendMessage0(f, "TYPE"))); }
            // (a level that a RAISE has ended has no name any more)
            if (name.empty() && type == "INTERNALCALL" && line.find("interpret RX2CPP_TAKE('RX2CPP.INTERPRET.") != std::string::npos) name = "RX2CPP_BODY";
        }
        if (starts(packageName, "rx2cpp_")) {   // (a helper: and the CALLWITH or SEND it was running, not the program's)
            if (viaHelper) out.pop_back();
            viaHelper = false;
            inString = false; drop(); continue;
        }
        if (packageName == "INTERPRET" && type == "ROUTINE" && line.find("interpret RX2CPP_PLAIN(0)") != std::string::npos) {
            stringLines.clear();   // (interpretPlainly: compiled code called it directly)
            inString = false; drop(); continue;
        }
        // (the method of the compiled class that runs a method's string: rx2cpp_interpret's RX2CPP_INTERPRET)
        if (inString && !native && line.find(" Method RX2CPP_INTERPRET with scope ") != std::string::npos) { drop(); continue; }
        if (packageName == "INTERPRET" && (name == "RX2CPP_BODY" || type == "ROUTINE" || type == "METHOD")) {
            // (a loop that runs there: its clause is the one the helper's level was at)
            if (name == "RX2CPP_BODY" && next < ours->size() && (*ours)[next].rolled) rolledClause((*ours)[next], line);
            // (BODY's own blocks indent the string's clauses: they have the indentation of the INTERPRET)
            if (name == "RX2CPP_BODY" && next < ours->size() && !(*ours)[next].entry) {
                const std::size_t star = line.find(" *-* ");
                const std::size_t deep = star == std::string::npos ? 0 : line.find_first_not_of(' ', star + 5) - (star + 5);
                const std::size_t should = static_cast<std::size_t>(std::min(20, std::max(0, (*ours)[next].indent))) * 2;
                for (std::size_t k : stringLines) if (deep > should && deep < 64) {
                    const std::size_t at = out[k].first.find(" *-* ");
                    if (at != std::string::npos && out[k].first.compare(at + 5, deep - should, std::string(deep - should, ' ')) == 0) out[k].first.erase(at + 5, deep - should);
                }
            }
            stringLines.clear();
            inString = true; drop(); continue;
        }
        if (inString && native) { drop(); continue; }   // (CALLWITH and SEND between the string's routine and its helper)
        if (native && name == "SENDWITH" && next < ours->size() && (*ours)[next].forwards) { drop(); continue; }   // (a FORWARD's)
        if (native) {
            // the entry's name: a routine's or method's own, or RX2CPP_N_LIBRARY:CLASS:METHOD behind an interpreted stub
            // (RX2CPP_M_...: with a native method in front of the stub; RX2CPP_ENTER: a routine's, with the routine in front)
            std::size_t k = next;
            while (k < ours->size() && !(*ours)[k].entry) ++k;
            if (k < ours->size()) {
                const std::string entry = (*ours)[k].entry;
                const bool framed = name == "RX2CPP_ENTER", raising = framed || starts(name, "RX2CPP_M_"), stub = raising || starts(name, "RX2CPP_N_");
                if (name == entry || framed || (stub && name.size() > entry.size() && name.compare(name.size() - entry.size() - 1, std::string::npos, ":" + entry) == 0)) {
                    drop();
                    for (; next < k; ++next) {
                        const TraceFrame &c = (*ours)[next];
                        const int indent = std::min(20, std::max(0, c.indent));
                        if (position.empty()) position = std::to_string(c.clause->line);
                        clauseSeen = true;
                        out.emplace_back(traceLineNumber(c.clause->line) + " *-* " + std::string(static_cast<std::size_t>(indent) * 2, ' ') + c.clause->text, (RexxObjectPtr)nullptr, &c);
                    }
                    ++next;
                    // what called the entry: the method's stub, or the program's launcher (CALLWITH, its code)
                    // (RX2CPP_ICALL: the INTERPRET string's stub label)
                    if (name == "RX2CPP_ICALL") { ++i; continue; }
                    const std::size_t skip = raising ? 2 : stub ? 1 : name == "RX2CPP_MAIN" ? 2 : 0;
                    for (std::size_t s = 0; s < skip && i < n; ++s) {
                        ++i;
                        if (s + 1 < skip || (!program.empty() && name != "RX2CPP_MAIN")) continue;
                        const std::string from = packageOf(temps(t->ArrayAt((RexxArrayObject)all, i)));
                        if (name == "RX2CPP_MAIN") mainName = from;
                        if (program.empty()) program = from;
                    }
                    continue;
                }
            }
        }
        else if (program.empty() && packageName != "INTERPRET" && packageName != "REXX") program = packageName;
        if (position.empty() && !native) {
            const std::size_t from = line.find_first_not_of(' '), to = from == std::string::npos ? from : line.find_first_not_of("0123456789", from);
            if (to != std::string::npos) position = line.substr(from, to - from);
        }
        if (!native) clauseSeen = true;
        if (!native && packageName == "INTERPRET") { stringLines.push_back(out.size()); ownStrings.insert(out.size()); }
        viaHelper = native && (name == "SEND" || name == "CALLWITH" || name == "SENDWITH");
        out.emplace_back(line, f);
        // (a string's: its frame has no executable, and the helper's name)
        out.back().compile = !native && packageName.empty() && text(temps(t->SendMessage0(f, "TYPE"))) == "COMPILE" && text(temps(t->SendMessage0(f, "NAME"))) == "INTERPRET";
        out.back().rewritten = out.back().compile || (!native && line.size() != asItWas);
    }
    if (t->CheckCondition()) { t->ClearCondition(); return; }
    if (!changed) {
        // Put right in an inner entry (more lines than frames): when a native activation hands an error to its caller, the
        // interpreter sets POSITION to the caller's line (Activity::reraiseException), here a stub's or launcher's.
        if (lineCount == 0) {   // (an error of another thread, raised again by ~RESULT: no lines)
            for (const TraceFrame &c : *ours) if (!c.entry) { t->DirectoryPut(d, temps((RexxObjectPtr)t->String(std::to_string(c.clause->line).c_str())), "POSITION"); break; }
            return;
        }
        if (!done) return;
        for (std::size_t i = 1; i <= lineCount; ++i) {   // (a native method's line has no number)
            const std::string first = text(temps(t->ArrayAt((RexxArrayObject)allLines, i)));
            const std::size_t from = first.find_first_not_of(' ');
            const std::size_t to = from == std::string::npos ? from : first.find_first_not_of("0123456789", from);
            if (to == std::string::npos || to == from) continue;
            t->DirectoryPut(d, temps((RexxObjectPtr)t->NewString(first.data() + from, to - from)), "POSITION");
            break;
        }
        if (text(temps(t->DirectoryAt(d, "PROGRAM"))) == "INTERPRET" && rxobj::libraryPackage() != NULLOBJECT) {   // (as POSITION: the helper's)
            RexxObjectPtr name = temps(t->SendMessage0(rxobj::libraryPackage(), "NAME"));
            if (t->CheckCondition()) t->ClearCondition();
            else if (name != NULLOBJECT) t->DirectoryPut(d, name, "PROGRAM");
        }
        return;
    }
    // (the lists are the condition object's own, made with it)
    RexxObjectPtr lines = traceback, kept = stack;
    temps(t->SendMessage0(lines, "EMPTY"));
    temps(t->SendMessage0(kept, "EMPTY"));
    for (const auto &l : out) {
        temps(t->SendMessage1(lines, "APPEND", temps((RexxObjectPtr)t->NewString(l.first.data(), l.first.size()))));
        if (l.rewritten && standIn != NULLOBJECT) temps(t->SendMessage1(kept, "APPEND", temps(rewrittenStackFrame(t, standIn, l.second, l.first, l.compile ? program : std::string()))));
        else if (l.second != NULLOBJECT) temps(t->SendMessage1(kept, "APPEND", l.second));
        else if (l.own && standIn != NULLOBJECT) temps(t->SendMessage1(kept, "APPEND", temps(compiledStackFrame(t, standIn, *l.own, l.first, l.own->table[-1].depth == BodyCompile ? program : mainName))));
    }
    if (t->CheckCondition()) { t->ClearCondition(); return; }
    // PROPAGATED: did it leave interpreted code before it came to this activation? (A built-in function's or native method's
    // error is the calling clause's own; the helper it was called by is none of the program's.)
    bool foreign = false;
    for (std::size_t k = 0; k < out.size(); ++k) {
        if (out[k].second == NULLOBJECT || ownStrings.count(k)) break;
        if (starts(out[k].first, "       *-* Compiled ")) continue;
        if (text(temps(t->SendMessage0(out[k].second, "TYPE"))) == "COMPILE") continue;   // (a translation error: the clause that asked for it)
        foreign = true;
        break;
    }
    t->DirectoryPut(d, foreign ? t->True() : t->False(), "PROPAGATED");
    const std::string was = text(temps(t->DirectoryAt(d, "PROGRAM")));
    if (!program.empty() && (foreignTop || was == "INTERPRET")) t->DirectoryPut(d, temps((RexxObjectPtr)t->NewString(program.data(), program.size())), "PROGRAM");
    if (foreignTop && !position.empty()) t->DirectoryPut(d, temps((RexxObjectPtr)t->NewString(position.data(), position.size())), "POSITION");
}
// A condition that RAISE PROPAGATE raised in an interpreted caller has that caller's clause as its POSITION, whatever its
// traceback says (MethodTraps::propagate puts it here).
struct PropagatedPosition { std::shared_ptr<ObjectDispatch> object; std::string line; };
inline PropagatedPosition &propagatedPosition() { static thread_local PropagatedPosition p; return p; }
inline void compiledTraceback(RexxObjectPtr object, const std::shared_ptr<TraceFrames> &raisedIn, bool helper = false) {
    compiledTracebackLines(object, raisedIn, helper);
    const PropagatedPosition &p = propagatedPosition();
    if (!p.object || object == NULLOBJECT) return;
    EnvObject *env = envOf(p.object.get());
    if (!env || !env->handle) return;
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    // (the interpreter raises a copy of the object, with the same TRACEBACK list)
    if ((RexxObjectPtr)env->handle != object) {
        if (!t->IsDirectory(object)) return;
        RexxObjectPtr mine = temps(t->DirectoryAt((RexxDirectoryObject)env->handle, "TRACEBACK"));
        if (mine == NULLOBJECT || mine == t->Nil() || temps(t->DirectoryAt((RexxDirectoryObject)object, "TRACEBACK")) != mine) return;
    }
    t->DirectoryPut((RexxDirectoryObject)object, temps((RexxObjectPtr)t->NewString(p.line.data(), p.line.size())), "POSITION");
}
// The condition object of a trapped condition, made when something asks for it: most handlers never do, and making it was
// over half of a trapped error's cost. The clauses running at the error (its traceback) are taken at the error. raw: the interpreter's object, when there is one already and
// only its traceback is left to be put right: what compiledTraceback does not touch can be read from it.
struct LazyCondition final : ObjectDispatch {
    std::function<std::shared_ptr<EnvObject>()> make;
    std::shared_ptr<EnvObject> made;
    std::string code;                        // of an error raised by compiled code: CODE
    void *raw = nullptr;
    const char *instruction = nullptr;       // what took it: SIGNAL, CATCH (INSTRUCTION)
    const ActivationScope *scope = nullptr;  // the activation the interpreter raised it in
    bool propagated = false;                 // it left a compiled activation first (PROPAGATED)
    std::string description; bool described = false;   // of a NOVALUE: DESCRIPTION
    ~LazyCondition() override { if (raw && !made) rxobj::release(raw); }
    EnvObject &real() {
        if (!made) {
            made = make();
            make = nullptr;
            if (instruction) putTaken(made->handle, instruction, propagated);
        }
        return *made;
    }
    void taken(const char *by, bool left) {
        instruction = by; propagated = propagated || left;
        if (made) putTaken(made->handle, by, propagated);
    }
    static void putTaken(void *object, const char *by, bool left) {
        RexxThreadContext *t = rxobj::need();
        rxobj::LocalRefs temps(t);
        t->DirectoryPut((RexxDirectoryObject)object, temps((RexxObjectPtr)t->String(by)), "INSTRUCTION");
        if (left) t->DirectoryPut((RexxDirectoryObject)object, t->True(), "PROPAGATED");
    }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override { return real().sendMessage(selector, args); }
    EnvObject *asEnv() override { return &real(); }
    bool requestsString() const override { return const_cast<LazyCondition *>(this)->real().requestsString(); }
    bool notBaseClass() const override { return const_cast<LazyCondition *>(this)->real().notBaseClass(); }
    Value sendBinary(const std::string &selector, const Value &rhs) override { return real().sendBinary(selector, rhs); }
    Value sendUnary(const std::string &selector) override { return real().sendUnary(selector); }
    std::string display() const override { return const_cast<LazyCondition *>(this)->real().display(); }
};
// The interpreter condition object kept by the last failing interpreter call (see rxobj::takePending).
inline std::shared_ptr<ObjectDispatch> takeKeptCondition() {
    void *h = rxobj::keptCondition();
    if (!h) return nullptr;
    rxobj::keptCondition() = nullptr;
    const std::shared_ptr<TraceFrames> frames = liveFrames();
    if (!frames) return std::make_shared<EnvObject>(h);
    auto lazy = std::make_shared<LazyCondition>();
    lazy->raw = h;
    lazy->scope = frames->scope;
    lazy->make = [h, frames] {
        compiledTraceback((RexxObjectPtr)h, frames);
        return std::make_shared<EnvObject>(h);
    };
    return lazy;
}
// ---- SIGNAL ON / OFF, labels and CONDITION() in a compiled activation (method or package routine) ----
// A library-specific way to recognise "a condition is pending in the interpreter" (the template's PendingCondition):
// returns the condition object and clears the condition.
inline std::shared_ptr<ObjectDispatch> (*pendingConditionHook)(const std::exception &) = nullptr;
struct RaisedCondition {
    std::string name = "SYNTAX";
    std::string code;
    std::vector<Value> substitutions;
    std::shared_ptr<ObjectDispatch> object;
    std::size_t line = 0;   // (SyntaxCondition::line)
    std::shared_ptr<TraceFrames> frames;   // (SyntaxCondition::frames)
    bool propagated = false;
};
inline bool numericCode(const std::string &c) {
    return !c.empty() && c.find('.') != std::string::npos && c.find_first_not_of("0123456789.") == std::string::npos;
}
// The condition an exception from compiled code stands for (false: not a condition, e.g. EXIT).
inline RexxObjectPtr interpreterHelper(RexxThreadContext *t, rxobj::LocalRefs &temps, RexxRoutineObject &routine,
                                       const char *name, const char *source, const std::vector<Value> &args);
// The condition object of a NOVALUE raised by compiled code (DESCRIPTION: the variable's name), as the interpreter makes it.
inline std::shared_ptr<EnvObject> noValueConditionObject(const std::string &variable, const std::shared_ptr<TraceFrames> &frames) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    static thread_local RexxRoutineObject helper = NULLOBJECT;
    // (RAISE NOVALUE does not reach a trap: an unset variable is read instead, inside INTERPRET so any name works.)
    static const char source[] = "use arg rx2cppName\nsignal on novalue name rx2cppNovalue\n"
                                 "interpret 'rx2cppValue =' rx2cppName\nreturn .nil\nrx2cppNovalue: return condition('O')\n";
    RexxObjectPtr r = interpreterHelper(t, temps, helper, "rx2cpp_novalue", source, {Value::string(variable)});
    compiledTraceback(r, frames);
    return std::make_shared<EnvObject>((void *)rxobj::pinRef(t, r));
}
// LOSTDIGITS raised by native arithmetic (rx::checkLostDigits): the interpreter's own condition object for the operand.
inline void raiseLostDigits(const Value &operand) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    static thread_local RexxRoutineObject helper = NULLOBJECT;
    static const char source[] = "use arg rx2cppNumber\nsignal on lostdigits name rx2cppLost\nnumeric digits 1\n"
                                 "rx2cppValue = rx2cppNumber + 0\nreturn .nil\nrx2cppLost: return condition('O')\n";
    RexxObjectPtr r = interpreterHelper(t, temps, helper, "rx2cpp_lostdigits", source, {operand});
    compiledTraceback(r, nullptr);
    throw NotReadyCondition(std::make_shared<EnvObject>((void *)rxobj::pinRef(t, r)), "LOSTDIGITS");
}
// (installed as rx::lostDigitsHook by lostDigitsOption, after MethodTraps: ::OPTIONS LOSTDIGITS SYNTAX first)
// RAISE of a non-SYNTAX condition, reaching the native entry of a compiled method or routine: the interpreter raises
// it from a small routine whose caller is this native activation, which keeps it and raises it in its own caller when
// it returns (NativeActivation::checkConditions: trapped there, or ignored; the RESULT is the method's result).
inline std::string raiseCommand(const RaiseToCaller &r, std::vector<Value> &args) {
    std::string cmd = "raise " + r.name;
    args = {Value::string(r.name)};
    auto add = [&](const std::optional<Value> &v, const char *form) {
        if (!v) return;
        args.push_back(*v);
        cmd += std::string(" ") + form + " (arg(" + std::to_string(args.size()) + "))";
    };
    if (r.rc) { args.push_back(*r.rc); cmd += " (arg(" + std::to_string(args.size()) + "))"; }
    add(r.description, "description");
    add(r.additional, "additional");
    add(r.result, "return");
    return cmd;
}
// RaiseCondition (the API) makes the condition object and this native activation keeps it (willTrap: an API raise);
// RC, which the API cannot pass, goes into the kept object. When the method returns, NativeActivation::checkConditions
// raises it in the caller - trapped there, or ignored with the RESULT as the method's result.
// (Known gap: an untrapped HALT / NOMETHOD is ignored here, where RexxActivation::raise makes it error 4.1 / 97.)
inline void raiseToCaller(const RaiseToCaller &r) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
#if THREAD_INTERFACE_VERSION >= 104
    if (auto *env = r.object ? envOf(r.object.get()) : nullptr; env && env->handle) {   // RAISE PROPAGATE: the same object
        t->RaiseConditionObject((RexxDirectoryObject)env->handle);
        if (RexxDirectoryObject kept = t->GetConditionInfo()) t->DirectoryPut(kept, t->True(), "PROPAGATED");
        return;
    }
#endif
    std::vector<rxobj::Arg> conv;
    auto object = [&](const Value &v) -> RexxObjectPtr {
        conv.clear(); EnvObject::convert({v}, conv);
        return conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
    };
    RexxStringObject description = NULLOBJECT;
    if (r.description) {
        RexxObjectPtr d = object(*r.description);
        description = t->IsString(d) ? (RexxStringObject)d : (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(d));
    }
    RexxObjectPtr additional = r.additional ? object(*r.additional) : NULLOBJECT;
    RexxObjectPtr result = r.result ? object(*r.result) : NULLOBJECT;
    RexxObjectPtr rc = r.rc ? object(*r.rc) : NULLOBJECT;
    t->RaiseCondition(r.name.c_str(), description, additional, result);
#if THREAD_INTERFACE_VERSION >= 104
    // (the object it made has the lines of this native activation: raised again with those of the RAISE)
    if (RexxDirectoryObject kept = t->GetConditionInfo(); kept != NULLOBJECT && r.frames) {
        temps((RexxObjectPtr)kept);
        t->ClearCondition();
        if (rc != NULLOBJECT) t->DirectoryPut(kept, rc, "RC");
        compiledTraceback((RexxObjectPtr)kept, r.frames);
        if (t->CheckCondition()) t->ClearCondition();
        t->RaiseConditionObject(kept);
        return;
    }
#endif
    if (rc != NULLOBJECT) if (RexxDirectoryObject kept = t->GetConditionInfo()) t->DirectoryPut(kept, rc, "RC");
}
// The same condition as an object, for a compiled caller that traps it (describeRaised).
inline std::shared_ptr<ObjectDispatch> raisedConditionObject(const RaiseToCaller &r) {
    if (r.object) return r.object;
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    std::vector<Value> args;
    const std::string cmd = raiseCommand(r, args) + "\n";
    // The RAISE runs in a routine called by a helper routine, which is its caller and traps it (an internal routine
    // would do, but the interpreter loses a condition raised in an internal routine of a routine run by CALL).
    static const char outer[] = "use arg rx2cppInner, rx2cppArgs\nsignal on any name rx2cppCaught\n"
                                "rx2cppIgnored = rx2cppInner~callWith(rx2cppArgs)\nreturn .nil\nrx2cppCaught: return condition('O')\n";
    RexxRoutineObject inner = (RexxRoutineObject)temps((RexxObjectPtr)rxobj::transientRoutine(t, t->NewRoutine("rx2cpp_raise", cmd.c_str(), cmd.size())));
    RexxRoutineObject routine = (RexxRoutineObject)temps((RexxObjectPtr)rxobj::transientRoutine(t, t->NewRoutine("rx2cpp_raised", outer, sizeof(outer) - 1)));
    RexxArrayObject innerArgs = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size()));
    std::vector<rxobj::Arg> conv;
    for (std::size_t i = 0; i < args.size(); ++i) {
        conv.clear(); EnvObject::convert({args[i]}, conv);
        t->ArrayPut(innerArgs, conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size())), i + 1);
    }
    RexxArrayObject list = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(2));
    t->ArrayPut(list, (RexxObjectPtr)inner, 1);
    t->ArrayPut(list, (RexxObjectPtr)innerArgs, 2);
    RexxObjectPtr o = temps(t->CallRoutine(routine, list));
    if (t->CheckCondition()) { t->ClearCondition(); return nullptr; }
    if (o == NULLOBJECT || o == t->Nil()) return nullptr;
    compiledTraceback(o, r.frames);
    return std::make_shared<EnvObject>((void *)rxobj::pinRef(t, o));
}
// The exception held, when it is just a T; else nullptr (also where the library's exception_ptr is not known: the caller
// then rethrows it to see, which costs an unwinding, 15,000 instructions).
template <class T> inline const T *heldException(const std::exception_ptr &e) {
#if defined(__GLIBCXX__)
    static_assert(sizeof(std::exception_ptr) == sizeof(void *), "exception_ptr is a pointer to the exception");
    if (!e) return nullptr;
    const std::type_info *type = e.__cxa_exception_type();
    if (type && *type == typeid(T)) return static_cast<const T *>(*reinterpret_cast<void *const *>(&e));
#else
    (void)e;
#endif
    return nullptr;
}
// (an error raised by compiled code; one with an object among its substitutions is made at once: the object may change)
inline std::shared_ptr<ObjectDispatch> lazySyntaxCondition(const std::string &code, const std::vector<Value> &substitutions,
                                                           const std::shared_ptr<TraceFrames> &frames, std::size_t line) {
    auto make = [code, substitutions, frames, line]() {
        std::vector<rxobj::Arg> subs; EnvObject::convert(substitutions, subs);
        auto object = std::make_shared<EnvObject>(rxobj::conditionObject(code, subs));
        compiledTraceback((RexxObjectPtr)object->handle, frames, true);
        // raised by compiled code: POSITION is the line of its clause, not the interpreter's (the launcher's)
        if (!frames) object->sendMessage("PUT", {Value::number(std::to_string(line)), Value::string("POSITION")});
        return object;
    };
    for (const Value &v : substitutions) if (v.isObject()) return make();
    if (!frames) return make();
    auto lazy = std::make_shared<LazyCondition>();
    lazy->code = code;
    lazy->make = make;
    return lazy;
}
inline bool describeRaised(std::exception_ptr e, RaisedCondition &out) {
    auto syntax = [&](const SyntaxCondition &c) {
        out.object = c.conditionObject;
        out.line = c.line;
        out.frames = c.frames;
        out.propagated = c.propagated;
        if (numericCode(c.code)) { out.code = c.code; out.substitutions = c.substitutions; }
        else { out.code = "98.900"; out.substitutions = {Value::string(c.what())}; }
        return true;
    };
    auto noMethod = [&](const NoMethod &m) {
        out.object = m.conditionObject;
        // The interpreter's own "does not understand" (97.1) passes through as is; a compiled object's is 98.900.
        if (m.conditionObject) { out.code = "97.1"; out.substitutions = m.substitutions; }
        else { out.code = "98.900"; out.substitutions = {Value::string(m.what())}; }
        return true;
    };
    if (const auto *c = heldException<SyntaxCondition>(e)) return syntax(*c);
    if (const auto *m = heldException<NoMethod>(e)) return noMethod(*m);
    try { std::rethrow_exception(e); }
    catch (const SyntaxCondition &c) { return syntax(c); }
    catch (const NoMethod &m) { return noMethod(m); }
    catch (const NotReadyCondition &n) { out.name = n.name; out.object = n.conditionObject; return true; }
    catch (const NoValueCondition &n) {
        out.name = "NOVALUE";
        auto lazy = std::make_shared<LazyCondition>();
        lazy->description = n.variable; lazy->described = true;
        lazy->make = [variable = n.variable, frames = liveFrames()] { return noValueConditionObject(variable, frames); };
        out.object = lazy;
        return true;
    }
    catch (const RaiseToCaller &r) {
        if (!r.delivered) return false;   // RAISE ends its own activation: the condition is its caller's
        out.name = r.name;
        out.object = raisedConditionObject(r);
        return true;
    }
    catch (const ThrownCondition &c) { out.name = c.name; out.object = c.object; return true; }
    catch (const SignalJump &) { return false; }
    catch (const std::exception &x) {
        if (pendingConditionHook) if (auto o = pendingConditionHook(x)) { out.object = o; return true; }
        out.code = "98.900"; out.substitutions = {Value::string(x.what())};
        return true;
    }
    catch (...) { return false; }
}
inline bool skipsInternalTraps(const std::exception_ptr &e) {   // (SyntaxCondition::skipInternalTraps)
    if (const auto *c = heldException<SyntaxCondition>(e)) return c->skipInternalTraps;
    if (heldException<NoMethod>(e) || heldException<NoValueCondition>(e)) return false;
    try { std::rethrow_exception(e); } catch (const SyntaxCondition &c) { return c.skipInternalTraps; } catch (...) {}
    return false;
}
// A RAISE PROPAGATE of an internal routine on its way out of the method or program that called it (its traps: SyntaxCondition::leaving)
// or the error of a FORWARD's message, for which the forwarding activation is not there (RexxActivation::trap, isForwarded)
inline bool leavesUntrapped(const std::exception_ptr &e, const void *traps) {
    if (const ActivationScope *a = ActivationScope::current(); a && a->forwarding && a->traps == traps) return true;
    if (const auto *c = heldException<SyntaxCondition>(e)) return c->leaving == traps;
    if (heldException<NoMethod>(e) || heldException<NoValueCondition>(e)) return false;
    try { std::rethrow_exception(e); }
    catch (const SyntaxCondition &c) { return c.leaving == traps; }
    catch (...) { return false; }
}
inline Value conditionEntry(const std::shared_ptr<ObjectDispatch> &object, const char *key) {
    if (auto *lazy = dynamic_cast<LazyCondition *>(object.get()); lazy && !lazy->made) {
        const std::string_view k(key);
        if (lazy->described && k == "DESCRIPTION") return Value::string(lazy->description);
        if (!lazy->code.empty() && k == "CODE") return Value::string(lazy->code);
        if (!lazy->code.empty() && k == "RC") return Value::string(lazy->code.substr(0, lazy->code.find('.')));
        if (lazy->raw && (k == "CODE" || k == "RC" || k == "CONDITION" || k == "DESCRIPTION")) {
            RexxThreadContext *t = rxobj::need();
            rxobj::LocalRefs temps(t);
            RexxObjectPtr v = temps(t->DirectoryAt((RexxDirectoryObject)lazy->raw, key));
            if (v != NULLOBJECT && rxobj::isPlainString(t, v)) {
                RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(v));
                return Value::string(std::string(t->StringData(so), t->StringLength(so)));
            }
        }
    }
    MessageResult v = object->sendMessage("[]", {Value::string(key)});
    return v ? *v : nil();
}
// ---- THROW (RFE #31, trunk r13547+) ----
// An entry of an interpreter condition object set to .true / .false (THROWN, PROPAGATED), as the interpreter keeps them.
inline void putLogical(const std::shared_ptr<ObjectDispatch> &object, const char *key, bool value) {
    auto *env = object ? envOf(object.get()) : nullptr;
    if (!env || !env->handle) return;
    RexxThreadContext *t = rxobj::need();
    t->DirectoryPut((RexxDirectoryObject)env->handle, value ? t->True() : t->False(), key);
}
inline bool isTrueEntry(const std::shared_ptr<ObjectDispatch> &object, const char *key) {
    if (auto *lazy = dynamic_cast<LazyCondition *>(object.get()); lazy && !lazy->made) {
        if (!lazy->raw) return false;   // (a plain error: neither thrown nor propagated)
        RexxThreadContext *t = rxobj::need();
        return t->DirectoryAt((RexxDirectoryObject)lazy->raw, key) == t->True();
    }
    auto *env = object ? envOf(object.get()) : nullptr;
    if (!env || !env->handle) return false;
    RexxThreadContext *t = rxobj::need();
    return t->DirectoryAt((RexxDirectoryObject)env->handle, key) == t->True();
}
// A condition the interpreter left pending after a call, turned into a C++ exception: a SYNTAX error (raised), or a
// condition it threw (THROWN .true, any other name), which goes on as thrown (Activity::isThrown).
[[noreturn]] inline void throwRaised(SyntaxCondition &raised) {
    if (raised.conditionObject && isTrueEntry(raised.conditionObject, "THROWN")) {
        Value name = conditionEntry(raised.conditionObject, "CONDITION");
        if (!name.isObject() && name.bytes.str() != "SYNTAX") throw ThrownCondition{name.bytes.str(), raised.conditionObject, {}};
    }
    throw raised;
}
inline bool EnvObject::sendErrorThrown() {
    std::shared_ptr<ObjectDispatch> &object = sendError().object;
    object = takeKeptCondition();
    return object && isTrueEntry(object, "THROWN");
}
// A SYNTAX condition object as the SyntaxCondition compiled code carries (its CODE, ADDITIONAL and MESSAGE).
inline SyntaxCondition syntaxConditionOf(const std::shared_ptr<ObjectDispatch> &object) {
    Value code = conditionEntry(object, "CODE");
    Value message = conditionEntry(object, "MESSAGE");
    if (message.isObject()) message = conditionEntry(object, "ERRORTEXT");
    SyntaxCondition e(code.isObject() ? std::string("98.900") : code.bytes.str(), message.isObject() ? std::string() : message.bytes.str(), false);
    Value additional = conditionEntry(object, "ADDITIONAL");
    if (additional.isObject() && !dynamic_cast<NilObject *>(additional.object.get()))
        for (const Value &item : arrayItems(additional)) e.substitutions.push_back(item);
    e.conditionObject = object;
    return e;
}
inline std::vector<const void *> thrownLevels(const MethodTraps *origin);
// THROW condition [rc] [DESCRIPTION d] [ADDITIONAL a | ARRAY (...)] in compiled code (RexxInstructionRaise::
// throwCondition): the interpreter makes the condition object, by a THROW of its own that a CATCH clause takes at once
// (THROWN .true, PROPAGATED .false; an error in the THROW itself, a SYNTAX code out of range, is raised as that error).
// Its TRACEBACK is the compiled code's (compiledTraceback). Raised in this activation (origin, its traps), and thrown on
// from caller to caller.
[[noreturn]] inline void throwCondition(const std::string &name, const std::optional<Value> &rc, const std::optional<Value> &description,
                                        const std::optional<Value> &additional, const MethodTraps *origin, std::size_t line) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    std::string source = "use arg rx2cppR, rx2cppD, rx2cppA\ndo\nthrow " + name;
    if (rc) source += " (rx2cppR)";
    if (description) source += " description (rx2cppD)";
    if (additional) source += " additional (rx2cppA)";
    source += "\ncatch rx2cppC = any\nreturn rx2cppC\nend\n";
    static thread_local std::unordered_map<std::string, RexxRoutineObject> *helpers = new std::unordered_map<std::string, RexxRoutineObject>;
    RexxRoutineObject &helper = (*helpers)[source];
    const Value none = Value::string(std::string());
    RexxObjectPtr r = interpreterHelper(t, temps, helper, "rx2cpp_throw", source.c_str(),
                                        {rc ? *rc : none, description ? *description : none, additional ? *additional : none});
    auto object = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, r));
    compiledTraceback((RexxObjectPtr)object->handle, nullptr);
    object->sendMessage("PUT", {Value::number(std::to_string(line)), Value::string("POSITION")});
    Value raisedName = conditionEntry(object, "CONDITION");
    if (!isTrueEntry(object, "THROWN") || name == "SYNTAX") {
        SyntaxCondition e = syntaxConditionOf(object);
        throw e;
    }
    throw ThrownCondition{raisedName.isObject() ? name : raisedName.bytes.str(), object, thrownLevels(origin)};
}
// A thrown condition leaves compiled code for its interpreter caller: thrown on from there (a thrown condition the
// native activation keeps goes on, NativeActivation::checkConditions). 105 (r13554 and later): ThrowObject throws it,
// RaiseConditionObject would raise it (THROWN .false). 104 (r13329 to r13553): RaiseConditionObject kept THROWN.
inline void throwToCaller(const std::shared_ptr<ObjectDispatch> &object) {
    RexxThreadContext *t = rxobj::need();
    auto *env = object ? envOf(object.get()) : nullptr;
    if (!env || !env->handle) { t->RaiseException1(Rexx_Error_Execution_user_defined, t->String("a thrown condition has no condition object")); return; }
#if THREAD_INTERFACE_VERSION >= 105
    t->ThrowObject((RexxDirectoryObject)env->handle);
#elif THREAD_INTERFACE_VERSION >= 104
    t->RaiseConditionObject((RexxDirectoryObject)env->handle);
#else
    RexxObjectPtr name = t->DirectoryAt((RexxDirectoryObject)env->handle, "CONDITION");
    RexxObjectPtr description = t->DirectoryAt((RexxDirectoryObject)env->handle, "DESCRIPTION");
    t->RaiseCondition(name != NULLOBJECT && t->IsString(name) ? t->ObjectToStringValue(name) : "SYNTAX",
                      description != NULLOBJECT && t->IsString(description) ? (RexxStringObject)description : NULLOBJECT,
                      t->DirectoryAt((RexxDirectoryObject)env->handle, "ADDITIONAL"), NULLOBJECT);
#endif
}
// A thrown condition taken by a trap of an activation other than the one that threw it (block: by a block of one that
// is not on the level of the THROW, levels) has PROPAGATED .true.
inline void notePropagated(std::exception_ptr e, const void *here, bool block) {
    if (heldException<SyntaxCondition>(e) || heldException<NoMethod>(e) || heldException<NoValueCondition>(e)) return;
    try { std::rethrow_exception(e); }
    catch (const ThrownCondition &c) {
        if (c.levels.empty()) return;
        bool same = c.levels.front() == here;
        if (block) same = std::find(c.levels.begin(), c.levels.end(), here) != c.levels.end();
        if (!same) putLogical(c.object, "PROPAGATED", true);
    }
    catch (...) {}
}
// (raised in another activation than the one that takes it now)
inline bool leftActivation(const RaisedCondition &r) {
    const ActivationScope *in = r.frames ? r.frames->scope : nullptr;
    if (!in) if (auto *lazy = dynamic_cast<LazyCondition *>(r.object.get())) in = lazy->scope;
    return in && in != ActivationScope::current();
}
struct CatchBlock;
// What a CATCH clause with a code looks at (RFE #31): a SYNTAX condition's CODE, an ERROR / FAILURE condition's RC.
struct CatchKey {
    std::string syntaxCode;
    std::optional<Value> rc;
    static CatchKey of(const std::string &c, const std::shared_ptr<ObjectDispatch> &o) {
        CatchKey k;
        if (!o) return k;
        if (c == "SYNTAX") { Value code = conditionEntry(o, "CODE"); if (!code.isObject()) k.syntaxCode = code.bytes.str(); }
        else if (c == "ERROR" || c == "FAILURE") {
            Value rc = conditionEntry(o, "RC");
            if (!(rc.isObject() && dynamic_cast<NilObject *>(rc.object.get()))) k.rc = rc;
        }
        return k;
    }
    static CatchKey of(const RaisedCondition &r) {
        if (r.name == "SYNTAX" && !r.code.empty()) { CatchKey k; k.syntaxCode = r.code; return k; }
        return of(r.name, r.object);
    }
};
struct MethodTraps {
    enum Kind { SYNTAX, ERROR, FAILURE, NOVALUE, NOTREADY, LOSTDIGITS, NOSTRING, ANY, HALT, NOMETHOD, KINDS,
                USERS = 16, SLOTS = KINDS + USERS };   // slots past KINDS: USER conditions, in the order first trapped
    bool on[SLOTS] = {};
    bool callMode[SLOTS] = {};                 // CALL ON (the trap stays on; the handler is called at the clause boundary)
    bool delayed[SLOTS] = {};                  // its CALL ON handler is running (CONDITION('S') = DELAY)
    bool novalueOn = false;                    // SIGNAL ON NOVALUE or ANY: reading an unset variable raises NOVALUE
    const bool *savedNovalue = nullptr;
    bool lostDigitsOn = false;                 // SIGNAL ON LOSTDIGITS or ANY: native arithmetic raises LOSTDIGITS
    const bool *savedLostDigits = nullptr;
    // ::OPTIONS condition SYNTAX settings (ActivationScope::SyntaxOption bits) that a trap set or turned off in this
    // activation has disabled (RexxActivation::trapOn / trapOff); an internal routine starts with its caller's.
    unsigned char syntaxOff = 0;
    int label[SLOTS] = {};
    // The names of USER conditions and of missing SIGNAL ON labels, kept apart and made only when one is set (an
    // activation is entered on every internal routine call: its traps cost nothing until used).
    struct Names { std::string user[USERS]; std::string missing[SLOTS]; };
    std::unique_ptr<Names> names_;
    Names &names() { if (!names_) names_ = std::make_unique<Names>(); return *names_; }
    const std::string &userName(int u) const { static const std::string none; return names_ ? names_->user[u] : none; }
    const std::string &missing(int k) const { static const std::string none; return names_ ? names_->missing[k] : none; }
    int users = 0;
    bool has = false;                          // a condition was trapped in this activation (or its caller's, inherited)
    std::string name;
    std::string instruction;                   // SIGNAL or CALL
    std::shared_ptr<ObjectDispatch> object;
    // (seq: the trap's sequence when queued - which CALL ON handler it is, as RexxActivation's TrapHandler object)
    struct Queued { int slot; std::string name; std::shared_ptr<ObjectDispatch> object; unsigned long seq = 0; };
    // SIGNAL ON SYNTAX (or ANY) is on in this activation (for INTERPRET)
    bool syntaxSignalled() const { return (on[SYNTAX] && !callMode[SYNTAX]) || (on[ANY] && !callMode[ANY]); }
    std::vector<Queued> queue;                 // CALL ON conditions waiting for the clause boundary (processTraps)
    // The CALL ON conditions still waiting when a SIGNAL ON trap started the FINALLY clauses on the way to its label: held
    // until the jump reaches it, then queued again ahead of any raised since (RexxActivation::holdTraps / mergeHeldTraps,
    // trunk r13934, bug #2217), so their handlers are called at the end of the first clause there, not in the clauses.
    std::vector<Queued> held;
    void holdTraps() {
        if (queue.empty()) return;
        held.insert(held.end(), queue.begin(), queue.end());
        queue.clear();
    }
    void mergeHeldTraps() {
        if (held.empty()) return;
        held.insert(held.end(), queue.begin(), queue.end());
        queue.swap(held);
        held.clear();
    }
    // An EXIT in a CALL ON handler ends the program: nothing else pending is called, also when the EXIT runs FINALLY
    // clauses first (RexxActivation::discardTraps, bugs #2212 and #2217); conditions raised in those clauses are new.
    void discardTraps() { queue.clear(); held.clear(); }
    // A new ERROR or FAILURE for a CALL ON handler that is already waiting (queued or held) is ignored (rexxref, Condition
    // Traps: the trap is delayed from the moment its condition is raised; RexxActivation::isErrorPending).
    bool errorPending(int use, const std::string &c) const {
        if (c != "ERROR" && c != "FAILURE") return false;
        for (const Queued &q : queue) if (q.slot == use && q.seq == sequence[use]) return true;
        for (const Queued &q : held) if (q.slot == use && q.seq == sequence[use]) return true;
        return false;
    }
    // A condition for CALL ON trap slot use, queued for the clause boundary (RexxActivation::trap), unless errorPending.
    void enqueue(int use, const std::string &c, const std::shared_ptr<ObjectDispatch> &o) {
        if (errorPending(use, c)) return;
        o->sendMessage("PUT", {Value::string("CALL"), Value::string("INSTRUCTION")});
        queue.push_back({use, c, o, sequence[use]});
    }
    MethodTraps *saved = nullptr;
    bool internal = false;                     // an internal routine's activation (inherited from its caller)
    CatchBlock *catches = nullptr;             // the innermost running block with CATCH clauses (RFE #31), if any
    // A SIGNAL ON trap taken before the FINALLY clauses on the way to it run (RexxActivation::finallyBeforeTrap): it is
    // off while they run; fire takes it for that same condition (a condition raised in a clause replaces it).
    int predecided = -1;
    std::exception_ptr predecidedFor;
    void beforeFinally(std::exception_ptr e) {
        if (predecided >= 0 && predecidedFor == e) return;
        if (leavesUntrapped(e, this)) return;
        if (internal) {
            if (skipsInternalTraps(e)) return;
        }
        RaisedCondition raised;
        if (!describeRaised(e, raised)) return;
        const int use = trapping(raised.name, find(raised.name));
        if ((catches || catchAncestor) && catchWins(raised.name, CatchKey::of(raised), use)) return;
        if (use < 0 || callMode[use]) return;
        on[use] = false;
        syncNovalue();
        predecided = use;
        predecidedFor = e;
        holdTraps();   // (RexxActivation::processTraps: runningFinallyFor(FINALLY_SIGNAL_TRAP))
    }
    MethodTraps *caller = nullptr;             // an internal routine's: its caller's (whose blocks catch here too)
    // the next caller out with running CATCH blocks (theirs do not change while this runs: RexxActivation catchAncestor)
    const MethodTraps *catchAncestor = nullptr;
    // When each trap was enabled, and when this activation was entered (RexxActivation entrySequence): a trap that an
    // internal routine enabled for itself wins over the CATCH clauses of the code that called it (enabledBelow).
    unsigned long sequence[SLOTS] = {};
    unsigned long entrySequence = 0;
    static unsigned long &trapSequence() { static thread_local unsigned long n = 0; return n; }
    // The running block that catches condition c (object o: its CODE / RC for a coded clause), here or in the code that
    // called this internal routine (RexxActivation::findCatch); owner: the activation of the block.
    const CatchBlock *findCatch(const std::string &c, const CatchKey &key, const MethodTraps *&owner) const;
    bool catching(const std::string &c, const std::shared_ptr<ObjectDispatch> &o) const {
        const MethodTraps *owner = nullptr;
        return findCatch(c, CatchKey::of(c, o), owner) != nullptr;
    }
    // Was trap slot k enabled by an internal routine that runs for owner (this one, or one of its callers on the way)?
    bool enabledBelow(int k, const MethodTraps *owner) const {
        for (const MethodTraps *t = this; t && t != owner; t = t->caller)
            if (t->internal && sequence[k] > t->entrySequence) return true;
        return false;
    }
    // Does a CATCH clause take condition c, ahead of trap slot use (-1: none)? (RexxActivation::trap)
    bool catchWins(const std::string &c, const CatchKey &key, int use) const {
        const MethodTraps *owner = nullptr;
        if (!findCatch(c, key, owner)) return false;
        return use < 0 || !enabledBelow(use, owner);
    }
    bool catchesKind(const char *c) const;     // a clause names c, or ANY (for arming: NOVALUE, LOSTDIGITS, ...)
    // An internal routine (CALL label, label(...), a CALL ON handler) starts with a copy of its caller's trap settings
    // and condition information (RexxActivation INTERNALCALL); the caller sets inheritNext just before entering it.
    static MethodTraps *&inheritNext() { static thread_local MethodTraps *p = nullptr; return p; }
    struct Handing { std::string name; std::shared_ptr<ObjectDispatch> object; bool active = false; std::string instruction = "CALL"; };
    static Handing &handing() { static thread_local Handing h; return h; }   // a CALL ON handler's condition
    // The running activation's traps are known to the stream built-ins (NOTREADY), through its ActivationScope.
    MethodTraps() : MethodTraps(threadState()) {}
    explicit MethodTraps(ThreadState &t) : savedNovalue(t.novalueArmed), savedLostDigits(t.lostDigitsArmed) {
        if (MethodTraps *from = std::exchange(inheritNext(), nullptr)) {
            internal = true;
            std::memcpy(on, from->on, sizeof on); std::memcpy(callMode, from->callMode, sizeof callMode);
            std::memcpy(delayed, from->delayed, sizeof delayed); std::memcpy(label, from->label, sizeof label);
            if (from->names_) names_ = std::make_unique<Names>(*from->names_);
            users = from->users; has = from->has; name = from->name; instruction = from->instruction; object = from->object;
            std::memcpy(sequence, from->sequence, sizeof sequence);
            syntaxOff = from->syntaxOff;
            caller = from;
            catchAncestor = from->catches ? from : from->catchAncestor;
        }
        entrySequence = trapSequence();
        Handing &h = handing();
        if (h.active) { has = true; name = h.name; instruction = h.instruction; object = h.object; h = Handing(); }
        if (ActivationScope *a = t.scope) { saved = a->traps; a->traps = this; }
        t.novalueArmed = &novalueOn;
        t.lostDigitsArmed = &lostDigitsOn;
        syncNovalue();
    }
    ~MethodTraps() {
        ThreadState &t = threadState();
        if (ActivationScope *a = t.scope) if (a->traps == this) a->traps = saved;
        t.novalueArmed = savedNovalue;
        t.lostDigitsArmed = savedLostDigits;
    }
    // The slot that traps condition c (k its slot or -1), or -1: c's own trap, else ANY (CALL ON ANY cannot take the
    // conditions CALL ON does not trap: TrapHandler::canHandle).
    int trapping(const std::string &c, int k) const {
        if (k >= 0 && on[k]) return k;
        if (!on[ANY]) return -1;
        if (callMode[ANY] && (c == "SYNTAX" || c == "NOVALUE" || c == "LOSTDIGITS" || c == "NOSTRING" || c == "NOMETHOD")) return -1;
        return ANY;
    }
    void syncNovalue() {
        const bool catching = catches || catchAncestor;
        const unsigned char option = syntaxOptions();
        novalueOn = (on[NOVALUE] && !callMode[NOVALUE]) || (on[ANY] && !callMode[ANY]) || (catching && catchesKind("NOVALUE")) ||
                    (option & ActivationScope::NOVALUE_SYNTAX);
        lostDigitsOn = (on[LOSTDIGITS] && !callMode[LOSTDIGITS]) || (on[ANY] && !callMode[ANY]) ||
                       (catching && catchesKind("LOSTDIGITS")) || (option & ActivationScope::LOSTDIGITS_SYNTAX);
    }
    // The ::OPTIONS condition SYNTAX settings in force in this activation.
    unsigned char syntaxOptions() const {
        const ActivationScope *a = threadState().scope;
        return a ? static_cast<unsigned char>(a->conditionSyntax & ~syntaxOff) : 0;
    }
    // A trap set or turned off for condition c (SIGNAL: signal; CALL ON: not) disables its ::OPTIONS SYNTAX here, as
    // RexxActivation::trapOn / trapOff do: NOVALUE, LOSTDIGITS and NOSTRING by SIGNAL only; ANY for all of them.
    void optionTrap(const char *c, bool signal) {
        const std::string n(c);
        const bool any = n == "ANY";
        if (signal && (any || n == "NOVALUE")) syntaxOff |= ActivationScope::NOVALUE_SYNTAX;
        if (any || n == "ERROR") syntaxOff |= ActivationScope::ERROR_SYNTAX;
        if (any || n == "FAILURE") syntaxOff |= ActivationScope::FAILURE_SYNTAX;
        if (signal && (any || n == "LOSTDIGITS")) syntaxOff |= ActivationScope::LOSTDIGITS_SYNTAX;
        if (signal && (any || n == "NOSTRING")) syntaxOff |= ActivationScope::NOSTRING_SYNTAX;
        if (any || n == "NOTREADY") syntaxOff |= ActivationScope::NOTREADY_SYNTAX;
    }
    MethodTraps(const MethodTraps &) = delete;
    MethodTraps &operator=(const MethodTraps &) = delete;
    // Is NOTREADY trapped in the running activation (SIGNAL / CALL ON NOTREADY, or ANY)?
    static bool notReadyArmed() {
        ActivationScope *a = ActivationScope::current();
        return a && a->traps && (a->traps->trapping("NOTREADY", NOTREADY) >= 0 || a->traps->catchesKind("NOTREADY"));
    }
    // Which conditions raised inside the interpreter the running activation traps, as bits: 1 NOTREADY (SIGNAL ON),
    // 8 NOTREADY (CALL ON), 2 NOSTRING, 4 LOSTDIGITS, 16 NOMETHOD (an unknown message: reportNomethod); 0 none.
    static int interpreterConditionMode() {
        ActivationScope *a = ActivationScope::current();
        if (!a) return 0;
        if (!a->traps) return a->conditionSyntax ? optionConditionMode(a->conditionSyntax) : 0;
        const MethodTraps &m = *a->traps;
        int mode = 0;
        const int notReady = m.trapping("NOTREADY", NOTREADY);
        if (m.catchesKind("NOTREADY")) mode |= 1;   // (a CATCH clause takes it as SIGNAL ON does: raised now)
        else if (notReady >= 0) mode |= m.callMode[notReady] ? 8 : 1;
        if (m.trapping("NOSTRING", NOSTRING) >= 0 || m.catchesKind("NOSTRING")) mode |= 2;
        if (m.trapping("LOSTDIGITS", LOSTDIGITS) >= 0 || m.catchesKind("LOSTDIGITS")) mode |= 4;
        if (m.trapping("NOMETHOD", NOMETHOD) >= 0 || m.catchesKind("NOMETHOD")) mode |= 16;
        return mode | optionConditionMode(m.syntaxOptions());
    }
    // ::OPTIONS NOTREADY / NOSTRING / LOSTDIGITS SYNTAX: the interpreter hands such a condition back (as SIGNAL ON),
    // to become the SYNTAX error here (checkOptionSyntax). (A CALL ON NOTREADY trap has turned NOTREADY SYNTAX off.)
    static int optionConditionMode(unsigned char option) {
        return (option & ActivationScope::NOTREADY_SYNTAX ? 1 : 0) | (option & ActivationScope::NOSTRING_SYNTAX ? 2 : 0) |
               (option & ActivationScope::LOSTDIGITS_SYNTAX ? 4 : 0);
    }
    // Which command conditions the running activation traps, as bits: 1 ERROR, 2 FAILURE, 4 ANY.
    // ::OPTIONS ERROR / FAILURE SYNTAX: the helper traps that condition too, so that it comes back to become the SYNTAX
    // error (an untrapped FAILURE still becomes ERROR in the helper, as RexxActivation::command does).
    static int commandConditionMode() {
        ActivationScope *a = ActivationScope::current();
        if (!a) return 0;
        const unsigned char option = a->traps ? a->traps->syntaxOptions() : a->conditionSyntax;
        const int optionMode = (option & ActivationScope::ERROR_SYNTAX ? 1 : 0) | (option & ActivationScope::FAILURE_SYNTAX ? 2 : 0);
        if (!a->traps) return optionMode;
        const MethodTraps &m = *a->traps;
        return (m.on[ERROR] || m.catchesKind("ERROR") ? 1 : 0) | (m.on[FAILURE] || m.catchesKind("FAILURE") ? 2 : 0) |
               (m.on[ANY] || m.catchesKind("ANY") ? 4 : 0) | optionMode;
    }
    // The running activation's traps, for INTERPRET: the conditions (not SYNTAX) the interpreted string must hand back,
    // each with its form (true: CALL ON).
    static std::vector<std::pair<std::string, bool>> armedConditions() {
        std::vector<std::pair<std::string, bool>> names;
        ActivationScope *a = ActivationScope::current();
        if (!a || !a->traps) return names;
        static const char *const kinds[] = {"SYNTAX", "ERROR", "FAILURE", "NOVALUE", "NOTREADY", "LOSTDIGITS", "NOSTRING", "ANY",
                                            "HALT", "NOMETHOD"};
        const MethodTraps &m = *a->traps;
        for (int k = ERROR; k < KINDS; ++k) if (m.on[k]) names.emplace_back(kinds[k], m.callMode[k]);
        for (int u = 0; u < m.users; ++u) if (m.on[KINDS + u]) names.emplace_back(m.userName(u), m.callMode[KINDS + u]);
        return names;
    }
    static int kindOf(const std::string &c) {
        if (c == "SYNTAX") return SYNTAX;
        if (c == "ERROR") return ERROR;
        if (c == "FAILURE") return FAILURE;
        if (c == "NOVALUE") return NOVALUE;
        if (c == "NOTREADY") return NOTREADY;
        if (c == "LOSTDIGITS") return LOSTDIGITS;
        if (c == "NOSTRING") return NOSTRING;
        if (c == "ANY") return ANY;
        if (c == "HALT") return HALT;
        if (c == "NOMETHOD") return NOMETHOD;
        return -1;
    }
    // The slot of a condition: its kind, or the slot of a USER condition (a new one when create).
    int slotOf(const std::string &c, bool create) {
        const int k = kindOf(c);
        if (k >= 0) return k;
        for (int u = 0; u < users; ++u) if (userName(u) == c) return KINDS + u;
        if (!create) return -1;
        if (users == USERS) throw std::runtime_error("too many USER condition traps in one activation");
        names().user[users] = c;
        return KINDS + users++;
    }
    int find(const std::string &c) const { return const_cast<MethodTraps *>(this)->slotOf(c, false); }
    // (names_->missing[k]: SIGNAL ON c NAME label with no such label: 16.1 when c is raised)
    void set(const char *c, int target) { optionTrap(c, true); const int k = slotOf(c, true); on[k] = true; sequence[k] = ++trapSequence(); callMode[k] = false; label[k] = target; if (names_) names_->missing[k].clear(); syncNovalue(); }
    void setMissing(const char *c, const std::string &name) { optionTrap(c, true); const int k = slotOf(c, true); on[k] = true; sequence[k] = ++trapSequence(); callMode[k] = false; label[k] = -1; names().missing[k] = name; syncNovalue(); }
    void setCall(const char *c, int target) { optionTrap(c, false); const int k = slotOf(c, true); on[k] = true; sequence[k] = ++trapSequence(); callMode[k] = true; delayed[k] = false; label[k] = target; if (names_) names_->missing[k].clear(); syncNovalue(); }
    // CALL ON c NAME name set by an INTERPRET string, name not a label of the method: the handler is called as CALL name
    // is (a routine of the package, else external), by name (label -1, the name in names_->missing)
    void setCallNamed(const char *c, const std::string &name) { optionTrap(c, false); const int k = slotOf(c, true); on[k] = true; sequence[k] = ++trapSequence(); callMode[k] = true; delayed[k] = false; label[k] = -1; names().missing[k] = name; syncNovalue(); }
    // SIGNAL OFF c (signal) or CALL OFF c
    void clear(const char *c, bool signal = true) { optionTrap(c, signal); const int k = slotOf(c, true); on[k] = false; callMode[k] = false; syncNovalue(); }
    // An exception reached the activation: the label to continue at (the trap is turned off), or -1 to let it go on.
    int fire(Variables &vars, std::size_t line, std::exception_ptr e) {
        if (leavesUntrapped(e, this)) return -1;
        if (internal) {   // a RAISE SYNTAX without RETURN in an internal routine is for the top level only
            if (skipsInternalTraps(e)) return -1;
        }
        RaisedCondition raised;
        if (!describeRaised(e, raised)) return -1;
        int use;
        if (predecided >= 0 && predecidedFor == e) {   // taken before the FINALLY clauses ran (beforeFinally)
            use = predecided;
            predecided = -1; predecidedFor = nullptr;
        }
        else {
            predecided = -1; predecidedFor = nullptr;
            use = trapping(raised.name, find(raised.name));
            // a block of the code that called this internal routine catches it: unwound to it (an own trap of the routine wins)
            if (catchAncestor && catchWins(raised.name, CatchKey::of(raised), use)) return -1;
            if (use < 0 || callMode[use]) return -1;    // a CALL ON trap never unwinds (conditions reach it by deliver)
            on[use] = false;
            syncNovalue();
        }
        if (!raised.object) raised.object = lazySyntaxCondition(raised.code, raised.substitutions, raised.frames, raised.line ? raised.line : line);
        else if (raised.propagated) raised.object->sendMessage("PUT", {Value::number(std::to_string(line)), Value::string("POSITION")});
        notePropagated(e, this, false);
        if (auto *lazy = dynamic_cast<LazyCondition *>(raised.object.get()); lazy && !raised.propagated) lazy->taken("SIGNAL", leftActivation(raised));
        has = true;
        name = raised.name;
        instruction = "SIGNAL";
        object = raised.object;
        if (rx::eqLit(name, "SYNTAX") || rx::eqLit(name, "ERROR") || rx::eqLit(name, "FAILURE")) rx::set(vars, "RC", conditionEntry(object, "RC"));
        rx::set(vars, "SIGL", Value::string(std::to_string(line)));
        if (label[use] < 0) {
            SyntaxCondition e("16.1", "Label \"" + missing(use) + "\" not found", false);
            e.substitutions.push_back(Value::string(missing(use)));
            throw e;
        }
        mergeHeldTraps();   // the jump reaches its label (RexxActivation::signalTo, processClauseBoundary)
        return label[use];
    }
    // A condition raised in the running activation without unwinding it (RexxActivation::trap): a SIGNAL ON trap takes
    // it now (thrown to fire); a CALL ON trap queues it for the clause boundary; otherwise it is ignored. Answers
    // whether it was trapped.
    static bool deliver(const std::string &c, const std::shared_ptr<ObjectDispatch> &o) {
        ActivationScope *a = ActivationScope::current();
        if (!a || !a->traps) return false;
        MethodTraps &m = *a->traps;
        // a block of this activation with a clause for it: raised now, to the block (before CALL ON and SIGNAL ON)
        const int use = m.trapping(c, m.find(c));
        if ((m.catches || m.catchAncestor) && m.catchWins(c, CatchKey::of(c, o), use)) throw NotReadyCondition(o, c);
        if (use < 0) return false;
        if (!m.callMode[use]) throw NotReadyCondition(o, c);
        m.enqueue(use, c, o);
        return true;
    }
    // processTraps puts the queue in the order the handlers are called (RexxActivation::orderTraps, trunk r13917, bug
    // #2212, ANSI 8.2.4): HALT, FAILURE, ERROR, NOTREADY, then the others (USER...) - each group in the order raised.
    // (A SIGNAL ON trap is taken at once and never queued here.)
    static int trapGroup(const std::string &name) {
        if (name == "HALT") return 1;
        if (name == "FAILURE") return 2;
        if (name == "ERROR") return 3;
        if (name == "NOTREADY") return 4;
        return 5;
    }
    void orderTraps() {
        if (queue.size() < 2) return;
        std::stable_sort(queue.begin(), queue.end(), [](const Queued &a, const Queued &b) { return trapGroup(a.name) < trapGroup(b.name); });
    }
    // processTraps: a queued condition whose trap is not delayed, if any (its handler is called next).
    bool ready() const {
        for (const Queued &q : queue) if (!delayed[q.slot]) return true;
        return false;
    }
    // Take the next one: RC from its condition object, the trap delayed, and the handler's condition handed over.
    Queued take(Variables &vars) {
        for (auto i = queue.begin(); i != queue.end(); ++i) {
            if (delayed[i->slot]) continue;
            Queued q = *i;
            queue.erase(i);
            Value rc = conditionEntry(q.object, "RC");
            if (!rc.isObject()) rx::set(vars, "RC", rc);
            else if (!dynamic_cast<NilObject *>(rc.object.get())) rx::set(vars, "RC", rc);
            delayed[q.slot] = true;
            inheritNext() = this;
            handing() = Handing{q.name, q.object, true};
            return q;
        }
        throw std::runtime_error("no CALL ON condition is ready");
    }
    void undelay(int slot) { delayed[slot] = false; }
    // CONDITION([option]): the option letter (BUILTIN(CONDITION): a null string or an unknown letter is 40.904).
    static char conditionOption(const std::optional<Value> &arg) {
        if (!arg || arg->isObject()) return 'I';
        const char option = arg->bytes.empty() ? '\0' : static_cast<char>(std::toupper(static_cast<unsigned char>(arg->bytes[0])));
        if (option == '\0' || std::string("ACDEIORS").find(option) == std::string::npos) {
            SyntaxCondition e("40.904", "CONDITION argument 1 must be one of ACDEIORS; found \"" + arg->bytes.str() + "\"", false);
            e.substitutions = {Value::string("CONDITION"), Value::string("1"), Value::string("ACDEIORS"), *arg};
            throw e;
        }
        return option;
    }
    // CONDITION([option]) of this activation.
    Value condition(const std::optional<Value> &arg) {
        const char option = conditionOption(arg);
        switch (option) {
        case 'A': return has ? conditionEntry(object, "ADDITIONAL") : nil();
        case 'O': {   // a copy of the condition object
            if (!has) return nil();
            MessageResult copy = object->sendMessage("COPY", {});
            return copy ? *copy : Value::fromObject(object);
        }
        case 'R': has = false; name.clear(); instruction.clear(); object.reset(); return Value::string(std::string());
        case 'E': {   // the error subcode: what follows the dot of CODE
            if (!has) return Value::string(std::string());
            Value code = conditionEntry(object, "CODE");
            if (code.isObject()) return Value::string(std::string());
            const std::string text = code.bytes.str();
            const std::size_t dot = text.find('.');
            return Value::string(dot == std::string::npos ? std::string() : text.substr(dot + 1));
        }
        case 'C': return Value::string(has ? name : std::string());
        case 'I': return Value::string(has ? instruction : std::string());
        case 'D': {
            if (!has) return Value::string(std::string());
            Value d = conditionEntry(object, "DESCRIPTION");
            return d.isObject() ? Value::string(std::string()) : d;
        }
        case 'S': {
            if (!has) return Value::string(std::string());
            const int k = find(name);
            if (k < 0 || !on[k]) return Value::string("OFF");
            return Value::string(delayed[k] ? "DELAY" : "ON");
        }
        default: return Value::string(std::string());
        }
    }
    // RAISE PROPAGATE: the trapped condition again, to the caller. Any condition but SYNTAX is raised there, as RAISE
    // raises it (one level; a thrown one too, raised now: RexxActivation::raiseExit).
    // It is the same condition object, with DESCRIPTION, ADDITIONAL and RESULT replaced if they are given
    // (RexxInstructionRaise::execute, RexxActivation::raise), so its POSITION and TRACEBACK stay.
    [[noreturn]] void propagate(const std::optional<Value> &description, std::optional<Value> additional,
                                const std::optional<Value> &result, bool returnForm, bool exitKeyword) const;
    // THROW PROPAGATE [DESCRIPTION d] [ADDITIONAL a | ARRAY (...)]: the condition being handled (by a CATCH clause or a
    // trap), raised or thrown, thrown on from here with DESCRIPTION and ADDITIONAL replaced if given
    // (RexxInstructionRaise::throwCondition); none: 98.918.
    [[noreturn]] void throwPropagate(const std::optional<Value> &description, const std::optional<Value> &additional) const {
        if (!has) throw SyntaxCondition("98.918", "No active condition available for PROPAGATE.", false);
        if (description) object->sendMessage("PUT", {*description, Value::string("DESCRIPTION")});
        if (additional) object->sendMessage("PUT", {*additional, Value::string("ADDITIONAL")});
        putLogical(object, "THROWN", true);
        putLogical(object, "PROPAGATED", false);
        if (name == "SYNTAX") { SyntaxCondition e = syntaxConditionOf(object); throw e; }
        throw ThrownCondition{name, object, thrownLevels(this)};
    }
};
// The activation that throws and the ones whose internal routine it is (ThrownCondition::levels).
inline std::vector<const void *> thrownLevels(const MethodTraps *origin) {
    std::vector<const void *> levels;
    for (const MethodTraps *t = origin; t; t = t->internal ? t->caller : nullptr) levels.push_back(t);
    return levels;
}
// A DO / LOOP / SELECT block with CATCH clauses (RFE #31, trunk r13514), while its body, loop control and SELECT CASE
// run: registered on its activation's traps, innermost first. A condition raised there that a clause names is taken
// by the block (the whole block ends; the clause runs; execution goes on after END), before the activation's SIGNAL
// ON and CALL ON traps: the block's C++ catch sees it before the activation's fire, and deliver asks the block first.
// A clause condition: a name (SYNTAX, ERROR, USER X, ANY, ...) and an optional code: SYNTAX n catches every n.m, n.m
// that one; ERROR / FAILURE code is compared with the condition's RC by ==; codeVariable: a simple symbol for the
// code, read from the block's activation when the condition is raised.
struct CatchCondition {
    std::string name;
    std::string code;
    std::string codeVariable;
};
struct CatchBlock {
    MethodTraps &traps;
    Variables &vars;
    std::vector<std::vector<CatchCondition>> clauses;
    CatchBlock *outer;
    bool active = true;
    CatchBlock(MethodTraps &m, Variables &v, std::vector<std::vector<CatchCondition>> c)
        : traps(m), vars(v), clauses(std::move(c)), outer(m.catches) { m.catches = this; m.syncNovalue(); }
    ~CatchBlock() { end(); }
    CatchBlock(const CatchBlock &) = delete;
    CatchBlock &operator=(const CatchBlock &) = delete;
    void end() { if (active) { active = false; traps.catches = outer; traps.syncNovalue(); } }
    bool names(const char *c) const {
        for (const auto &clause : clauses) for (const auto &k : clause) if (k.name == c || k.name == "ANY") return true;
        return false;
    }
    // A code given as a simple symbol: read now, in the block's activation; with no value, its name (no NOVALUE).
    Value codeOf(const CatchCondition &k) const {
        if (k.codeVariable.empty()) return Value::string(k.code);
        if (const Value *v = lookup(vars, k.codeVariable)) return *v;
        return Value::string(k.codeVariable);
    }
    // RexxInstructionCatch::errorNumber: "major" or "major.minor" (1-99, 1-999) as major * 1000 + minor, or -1.
    static long errorNumber(const std::string &text) {
        std::size_t i = 0, digits = 0;
        long major = 0, minor = 0;
        for (; i < text.size() && text[i] >= '0' && text[i] <= '9' && digits < 3; ++i, ++digits) major = major * 10 + (text[i] - '0');
        bool valid = digits > 0 && major >= 1 && major <= 99;
        if (valid && i < text.size()) {
            valid = text[i++] == '.';
            digits = 0;
            for (; i < text.size() && text[i] >= '0' && text[i] <= '9' && digits < 4; ++i, ++digits) minor = minor * 10 + (text[i] - '0');
            valid = valid && digits > 0 && i == text.size() && minor >= 1 && minor <= 999;
        }
        return valid ? major * 1000 + minor : -1;
    }
    // RexxInstructionCatch::sameCode: two strings as ==; a string and an object never; two objects by their "==".
    static bool sameCode(const Value &code, const Value &rc) {
        if (!code.isObject() && !rc.isObject()) return code.bytes.str() == rc.bytes.str();
        if (!code.isObject() || !rc.isObject()) return false;
        Value answer = sendBinary(code, "==", rc);
        return !answer.isObject() && answer.bytes.str() == "1";
    }
    // The clause that takes condition c (RexxInstructionCatch::handles, in clause order), or -1.
    int clauseFor(const std::string &c, const CatchKey &key) const {
        for (std::size_t i = 0; i < clauses.size(); ++i)
            for (const CatchCondition &k : clauses[i]) {
                if (k.name == "ANY") return static_cast<int>(i);
                if (k.name != c) continue;
                if (k.code.empty() && k.codeVariable.empty()) return static_cast<int>(i);
                if (c == "SYNTAX") {
                    if (key.syntaxCode.empty()) return static_cast<int>(i);   // (no condition object yet)
                    const Value want = codeOf(k);
                    if (want.isObject()) continue;
                    const long wanted = errorNumber(want.bytes.str());
                    if (wanted < 0) continue;
                    const std::string &text = key.syntaxCode;
                    const std::size_t point = text.find('.');
                    const long raised = std::strtol(text.c_str(), nullptr, 10) * 1000 +
                                        (point == std::string::npos ? 0 : std::strtol(text.c_str() + point + 1, nullptr, 10));
                    if (wanted % 1000 == 0 ? raised / 1000 == wanted / 1000 : raised == wanted) return static_cast<int>(i);
                }
                else if (key.rc && sameCode(codeOf(k), *key.rc)) return static_cast<int>(i);
            }
        return -1;
    }
    // A condition reached the block (its C++ catch): the clause to run, with the condition information set as a trap
    // sets it but CONDITION('I') = CATCH, and the block ended; or -1 (not this block's: rethrow it).
    int take(std::exception_ptr e, std::size_t line, std::shared_ptr<ObjectDispatch> &object) {
        // a RAISE SYNTAX without RETURN in an internal routine is for the top level only: RexxActivation::raiseExit
        // unwinds the internal routines without looking at their CATCH clauses, as their traps (MethodTraps::fire)
        if (leavesUntrapped(e, &traps)) return -1;
        if (traps.internal) {
            if (skipsInternalTraps(e)) return -1;
        }
        RaisedCondition raised;
        if (!describeRaised(e, raised)) return -1;
        const int clause = clauseFor(raised.name, CatchKey::of(raised));
        if (clause < 0) return -1;
        end();
        notePropagated(e, &traps, true);
        if (!raised.object) raised.object = lazySyntaxCondition(raised.code, raised.substitutions, raised.frames, raised.line ? raised.line : line);
        else if (raised.propagated) raised.object->sendMessage("PUT", {Value::number(std::to_string(line)), Value::string("POSITION")});
        if (auto *lazy = dynamic_cast<LazyCondition *>(raised.object.get())) lazy->taken("CATCH", !raised.propagated && leftActivation(raised));
        else raised.object->sendMessage("PUT", {Value::string("CATCH"), Value::string("INSTRUCTION")});
        traps.has = true;
        traps.name = raised.name;
        traps.instruction = "CATCH";
        traps.object = raised.object;
        if (raised.name == "SYNTAX" || raised.name == "ERROR" || raised.name == "FAILURE") rx::set(vars, "RC", conditionEntry(raised.object, "RC"));
        rx::set(vars, "SIGL", Value::string(std::to_string(line)));
        object = raised.object;
        return clause;
    }
    // CATCH variable = ...: a copy of the condition object (the one CONDITION('O') answers stays as it is)
    static Value copyOf(const std::shared_ptr<ObjectDispatch> &o) {
        MessageResult r = o->sendMessage("COPY", {});
        return r ? *r : nil();
    }
};
// INTERPRET in a running block with CATCH clauses (here, or in the code that called this internal routine): the
// interpreted code runs inside a block with one CATCH clause for all their conditions (each code as its value now), so
// a condition one of them takes ends the interpreted code as it ends the block (RexxActivation::findCatch looks through
// an INTERPRET); the condition comes back and is raised here. "" when there are none.
// The FINALLY clause of a DO, LOOP or SELECT (RFE #31, trunk r13519+). Its code is the lambda code, defined before the
// block; this object, declared before the block too, runs it once whichever way the block is left: at the end (end),
// by a condition or another C++ exception (caught, then end: the exception goes on afterwards), or by a C++ return or
// goto out of the block (RETURN, EXIT, LEAVE / ITERATE of an outer loop, SIGNAL: the destructor, as the result or the
// jump is already decided). The clause's own code cannot leave it (99.951 at translation); an EXIT of an internal
// routine called there is 98.953 when it runs (RexxActivation::checkFinallyExit). A condition raised by the clause
// replaces what was pending.
inline SyntaxCondition finallyExitError(const char *keyword, std::size_t line) {
    SyntaxCondition e("98.953", std::string(keyword) + " must not leave the FINALLY clause on line " + std::to_string(line), false);
    e.substitutions = {Value::string(keyword), Value::string(std::to_string(line))};
    return e;
}
// An EXIT or RAISE ... EXIT of an internal routine while a FINALLY clause of its caller (up to the top-level call) runs:
// 98.953 here, in the routine, where its traps see it (RexxActivation::exitFrom / RaiseInstruction: checkFinallyExit with
// FINALLY_SCOPE_BODY). The routine's own clause cannot contain one (99.951 at translation).
inline void finallyBodyCheck(const char *keyword) {
    const ActivationScope *a = ActivationScope::current();
    if (a && a->finallyRunning) throw finallyExitError(keyword, a->finallyRunning);
}
template <class Code> struct FinallyClause {
    Code &code;
    std::size_t line;
    MethodTraps *traps;
    std::size_t &clauseLine;     // the activation's current line (SIGL, error lines)
    std::size_t pendingLine = 0;
    bool done = false;
    int unwinding;
    std::exception_ptr pending;
    FinallyClause(Code &c, std::size_t l, MethodTraps *t, std::size_t &current)
        : code(c), line(l), traps(t), clauseLine(current), unwinding(std::uncaught_exceptions()) {}
    FinallyClause(const FinallyClause &) = delete;
    FinallyClause &operator=(const FinallyClause &) = delete;
    void run() {
        done = true;
        std::optional<Value> left;
        ActivationScope *scope = ActivationScope::current();
        struct Running {   // (the clause is running: for finallyBodyCheck; given back however it ends)
            ActivationScope *a; std::size_t saved;
            Running(ActivationScope *s, std::size_t l) : a(s), saved(s ? s->finallyRunning : 0) { if (a) a->finallyRunning = l; }
            ~Running() { if (a) a->finallyRunning = saved; }
        } running(scope, line);
        try { left = code(); }
        catch (const MethodExit &) { throw finallyExitError("EXIT", line); }
        // a SIGNAL out of the clause (from the code of an INTERPRET: RexxActivation::signalTo, not for a trap), and a
        // RAISE ... EXIT of an internal routine called there (RaiseInstruction: checkFinallyExit("RAISE", BODY))
        catch (const SignalJump &) { throw finallyExitError("SIGNAL", line); }
        catch (const RaiseToCaller &r) { if (r.exitKeyword) throw finallyExitError("RAISE", line); throw; }
        if (left) throw finallyExitError("EXIT", line);   // (an internal routine's EXIT that returns through its caller)
    }
    // A C++ exception left the block: kept, and the SIGNAL ON trap that will take it, if any, turned off now.
    void caught(std::exception_ptr e) {
        pending = e;
        pendingLine = clauseLine;
        if (traps) traps->beforeFinally(e);
    }
    void end() {
        if (!done) run();
        // what goes on is the instruction's that left the block: its line is SIGL for a SIGNAL ON trap
        if (pending) { std::exception_ptr e = pending; pending = nullptr; clauseLine = pendingLine; std::rethrow_exception(e); }
    }
    ~FinallyClause() noexcept(false) {
        if (!done && std::uncaught_exceptions() == unwinding) run();
    }
};
inline std::string interpretCatchConditions() {
    ActivationScope *a = ActivationScope::current();
    if (!a || !a->traps) return std::string();
    std::string out;
    std::vector<std::string> items;
    auto quoted = [](const std::string &v) {
        std::string q = "'";
        for (char ch : v) { q += ch; if (ch == '\'') q += ch; }
        return q + "'";
    };
    for (const MethodTraps *t = a->traps; t; t = t->catchAncestor)
        for (const CatchBlock *b = t->catches; b; b = b->outer)
            for (const auto &clause : b->clauses)
                for (const CatchCondition &k : clause) {
                    std::string item = k.name;
                    if (!k.code.empty() || !k.codeVariable.empty()) {
                        const Value want = b->codeOf(k);
                        if (want.isObject()) continue;   // (an object code: not written in source)
                        if (k.name == "SYNTAX") {
                            if (CatchBlock::errorNumber(want.bytes.str()) < 0) continue;   // never matches
                            item += " " + want.bytes.str();
                        }
                        else item += " " + quoted(want.bytes.str());
                    }
                    if (std::find(items.begin(), items.end(), item) != items.end()) continue;
                    items.push_back(item);
                    out += (out.empty() ? "" : ", ") + item;
                }
    return out;
}
inline bool MethodTraps::catchesKind(const char *c) const {
    for (const MethodTraps *t = this; t; t = t->catchAncestor)
        for (const CatchBlock *b = t->catches; b; b = b->outer) if (b->names(c)) return true;
    return false;
}
inline const CatchBlock *MethodTraps::findCatch(const std::string &c, const CatchKey &key, const MethodTraps *&owner) const {
    for (const MethodTraps *t = this; t; t = t->catchAncestor)
        for (const CatchBlock *b = t->catches; b; b = b->outer)
            if (b->clauseFor(c, key) >= 0) { owner = t; return b; }
    return nullptr;
}
// ::OPTIONS condition SYNTAX (Activity::checkConditionSyntaxOptions, RexxActivation::handleNovalueEvent and the
// command path): is condition c (object o: its RC for a coded ERROR / FAILURE clause), about to be raised in the running
// activation, a SYNTAX error instead? Yes when its package has the option, no trap of the activation has turned it off,
// and no running CATCH clause (here or in the code that called this internal routine) takes c.
inline bool optionSyntax(unsigned char bit, const char *c, const std::shared_ptr<ObjectDispatch> &o = nullptr) {
    const ActivationScope *a = ActivationScope::current();
    if (!a || !(a->conditionSyntax & bit)) return false;
    if (const MethodTraps *m = a->traps) {
        if (m->syntaxOff & bit) return false;
        if ((m->catches || m->catchAncestor) && m->catching(c, o)) return false;
    }
    return true;
}
// The SYNTAX error of an ::OPTIONS condition SYNTAX: 98.970 ERROR, 98.971 FAILURE (the command and its return code),
// 98.972 LOSTDIGITS (the number), 98.973 NOSTRING (the string value), 98.974 NOTREADY (the stream), from the condition's
// DESCRIPTION (and RC); 98.986 NOVALUE (the variable).
[[noreturn]] inline void raiseOptionSyntax(const std::string &c, const std::shared_ptr<ObjectDispatch> &o) {
    const Value description = o ? conditionEntry(o, "DESCRIPTION") : Value::string(std::string());
    std::string code = "98.974", text = "Stream \"" + description.bytes.str() + "\" is not ready";
    std::vector<Value> subs{description};
    if (c == "ERROR" || c == "FAILURE") {
        const Value rc = conditionEntry(o, "RC");
        code = c == "ERROR" ? "98.970" : "98.971";
        text = "External command \"" + description.bytes.str() + (c == "ERROR" ? "\" ended with return code " : "\" failed with return code ") + rc.bytes.str();
        subs.push_back(rc);
    }
    else if (c == "LOSTDIGITS") { code = "98.972"; text = "Number " + description.bytes.str() + " has more digits than the current precision"; }
    else if (c == "NOSTRING") { code = "98.973"; text = "Object \"" + description.bytes.str() + "\" does not have a string representation"; }
    SyntaxCondition e(code, text, false);
    e.substitutions = std::move(subs);
    throw e;
}
inline unsigned char optionBit(const std::string &c) {
    if (c == "ERROR") return ActivationScope::ERROR_SYNTAX;
    if (c == "FAILURE") return ActivationScope::FAILURE_SYNTAX;
    if (c == "LOSTDIGITS") return ActivationScope::LOSTDIGITS_SYNTAX;
    if (c == "NOSTRING") return ActivationScope::NOSTRING_SYNTAX;
    if (c == "NOTREADY") return ActivationScope::NOTREADY_SYNTAX;
    if (c == "NOVALUE") return ActivationScope::NOVALUE_SYNTAX;
    return 0;
}
// A condition raised inside the interpreter for the running activation (a stream method's NOTREADY, a LOSTDIGITS or
// NOSTRING of the interpreter's arithmetic or string requests): SYNTAX instead when the option says so.
inline void checkOptionSyntax(const std::string &c, const std::shared_ptr<ObjectDispatch> &o) {
    if (const unsigned char bit = optionBit(c)) if (optionSyntax(bit, c.c_str(), o)) raiseOptionSyntax(c, o);
}
// NOVALUE (rx::raiseNoValue): 98.986 under ::OPTIONS NOVALUE SYNTAX.
inline void noValueOption(const std::string &name) {
    if (!optionSyntax(ActivationScope::NOVALUE_SYNTAX, "NOVALUE")) return;
    SyntaxCondition e("98.986", "Reference to unassigned variable \"" + name + "\"", false);
    e.substitutions = {Value::string(name)};
    throw e;
}
inline const bool noValueOptionInstalled = (noValueHook() = &noValueOption, true);
// LOSTDIGITS of native arithmetic (rx::checkLostDigits): 98.972 under ::OPTIONS LOSTDIGITS SYNTAX, else the condition.
inline void lostDigitsOption(const Value &operand) {
    if (optionSyntax(ActivationScope::LOSTDIGITS_SYNTAX, "LOSTDIGITS")) {
        SyntaxCondition e("98.972", "Number " + operand.bytes.str() + " has more digits than the current precision", false);
        e.substitutions = {operand};
        throw e;
    }
    const ActivationScope *a = ActivationScope::current();
    if (a && a->traps && a->traps->lostDigitsOn) raiseLostDigits(operand);
}
inline const bool lostDigitsOptionInstalled = (lostDigitsHook() = &lostDigitsOption, true);
// A trace line of compiled code (rx::traceOutput), as Activity::traceOutput writes one: a TraceObject
// (RexxActivation::createTraceObject: TRACELINE; INTERPRETER and THREAD, the instance's and the activity's numbers, from a
// helper's context, once a thread; INVOCATION 0 and no STACKFRAME, as compiled code has no activation of its own), given
// to .TraceObject~notify, then to the .TRACEOUTPUT target's LINEOUT; with no target, to the console.
inline void traceLineOut(const std::string &line) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    RexxObjectPtr text = temps((RexxObjectPtr)t->NewString(line.data(), line.size()));
    RexxObjectPtr item = text;
    static thread_local RexxObjectPtr interpreterId = NULLOBJECT, threadId = NULLOBJECT;
    if (threadId == NULLOBJECT) {
        if (RexxObjectPtr routine = rxobj::callerContextRoutine(t)) {
            RexxObjectPtr context = temps(t->SendMessage0(routine, "CALL"));
            if (!t->CheckCondition() && context != NULLOBJECT) {
                interpreterId = rxobj::pinRef(t, t->SendMessage0(context, "INTERPRETER"));
                threadId = rxobj::pinRef(t, t->SendMessage0(context, "THREAD"));
            }
            if (t->CheckCondition()) t->ClearCondition();
        }
        if (threadId == NULLOBJECT) { interpreterId = rxobj::pinRef(t, t->WholeNumberToObject(0)); threadId = rxobj::pinRef(t, t->WholeNumberToObject(0)); }
    }
    RexxClassObject cls = t->FindClass("TRACEOBJECT");
    if (t->CheckCondition()) { t->ClearCondition(); cls = NULLOBJECT; }
    if (cls != NULLOBJECT) {
        temps((RexxObjectPtr)cls);
        RexxObjectPtr o = temps(t->SendMessage0(cls, "NEW"));
        if (!t->CheckCondition() && o != NULLOBJECT) {
            auto put = [&](const char *name, RexxObjectPtr value) {
                t->SendMessage2(o, "PUT", value, temps((RexxObjectPtr)t->NewStringFromAsciiz(name)));
            };
            put("TRACELINE", text);
            put("INTERPRETER", interpreterId);
            put("THREAD", threadId);
            put("INVOCATION", temps(t->WholeNumberToObject(0)));
            put("STACKFRAME", t->Nil());
            RexxObjectPtr notify = temps(t->SendMessage0(cls, "NOTIFY"));
            if (notify != NULLOBJECT && notify != t->Nil()) t->SendMessage1(notify, "APPEND", o);
            if (!t->CheckCondition()) item = o;
        }
        if (t->CheckCondition()) t->ClearCondition();
    }
    RexxObjectPtr out = t->DirectoryAt((RexxDirectoryObject)temps((RexxObjectPtr)t->GetLocalEnvironment()), "TRACEOUTPUT");
    if (out != NULLOBJECT && out != t->Nil()) t->SendMessage1(out, "LINEOUT", item);
    else std::fprintf(stderr, "%s\n", line.c_str());
    if (t->CheckCondition()) t->ClearCondition();
}
inline const bool traceLineInstalled = (traceLineHook() = &traceLineOut, true);
// A traced object's characters (RexxObject::stringValue): its OBJECTNAME when that is a string, else its default name.
inline std::string traceObjectString(const Value &v) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    std::vector<rxobj::Arg> conv;
    EnvObject::convert({v}, conv);
    RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
    if (t->IsString(o)) return t->ObjectToStringValue(o);
    RexxObjectPtr name = temps(t->SendMessage0(o, "OBJECTNAME"));
    if (t->CheckCondition()) { t->ClearCondition(); name = NULLOBJECT; }
    if (name != NULLOBJECT && t->IsString(name)) return t->ObjectToStringValue(name);
    RexxObjectPtr fallback = temps(t->SendMessage0(o, "DEFAULTNAME"));
    if (t->CheckCondition()) { t->ClearCondition(); return std::string(); }
    return fallback != NULLOBJECT ? std::string(t->ObjectToStringValue(fallback)) : std::string();
}
inline const bool traceStringInstalled = (traceStringHook() = &traceObjectString, true);
// The entry and end of a method or routine as TRACE shows them (RexxActivation::traceEntry, termination:
// traceEntryOrExit): >I> when its first instruction (after EXPOSE) turned TRACE A, I, L or R on, then <I< when it ends
// (an error too), if the setting then still traces labels. scope: the method's class; nullptr for a routine.
struct InvocationTrace {
    const char *name;
    const char *scope;
    bool entered = false;
    InvocationTrace(const char *n, const char *s) : name(n), scope(s) {}
    InvocationTrace(const InvocationTrace &) = delete;
    InvocationTrace &operator=(const InvocationTrace &) = delete;
    void enter() {
        if (entered || !tracingLabels()) return;
        entered = true;
        line(">I>");
    }
    ~InvocationTrace() {
        if (!entered) return;
        try { if (tracingLabels()) line("<I<"); } catch (...) {}
    }
    void line(const char *prefix) const {
        std::string package;
        {
            RexxThreadContext *t = rxobj::need();
            rxobj::LocalRefs temps(t);
            if (rxobj::libraryPackage() != NULLOBJECT) {
                RexxObjectPtr n = temps(t->SendMessage0(rxobj::libraryPackage(), "NAME"));
                if (t->CheckCondition()) t->ClearCondition();
                else if (n != NULLOBJECT) package = t->ObjectToStringValue(n);
            }
        }
        // (Message_Translations_routine_invocation / method_invocation)
        std::string message = scope ? "Method \"" + std::string(name) + "\" with scope \"" + scope + "\" in package \"" + package + "\"."
                                    : "Routine \"" + std::string(name) + "\" in package \"" + package + "\".";
        traceOutput(std::string("       ") + prefix + " " + message);
    }
};
// The error that an untrapped HALT / NOMETHOD becomes (RexxActivation::raise): 4.1; 97.1 for a NOMETHOD with the object
// and message (ADDITIONAL, DESCRIPTION), else 97.5.
[[noreturn]] inline void untrappedRaiseError(const RaiseToCaller &r) {
    if (rx::eqLit(r.name, "HALT")) {
        SyntaxCondition e("4.1", "Program interrupted with HALT condition", false);
        e.substitutions.push_back(Value::string("HALT"));
        e.frames = r.frames;   // (its location is the RAISE's: Activity::raiseException, location)
        throw e;
    }
    if (r.additional && r.description) {
        SyntaxCondition e("97.1", "does not understand message", false);
        e.substitutions = {*r.additional, *r.description};
        e.frames = r.frames;
        throw e;
    }
    SyntaxCondition e("97.5", "An unhandled NOMETHOD condition has been raised", false);
    e.frames = r.frames;
    throw e;
}
// A RAISE that ended a compiled callee reaches its compiled caller (RexxActivation::raise: the sender's trap). A caller
// that traps the condition with SIGNAL ON (it or ANY) gets it now: it is rethrown, delivered, to the caller's
// MethodTraps; with CALL ON it is queued for the caller's clause boundary. Otherwise HALT is error 4.1 and NOMETHOD
// 97.1 / 97.5, and any other condition is ignored. Unless it unwinds, the call answers the RETURN / EXIT value.
inline std::optional<Value> raisedInCaller(const RaiseToCaller &r) {
    if (ActivationScope *a = ActivationScope::current()) if (a->traps) {
        MethodTraps &m = *a->traps;
        // a running block of the caller with a clause for it takes it first (RFE #31 CATCH)
        const int use = m.trapping(r.name, m.find(r.name));
        if ((m.catches || m.catchAncestor) && m.catchWins(r.name, CatchKey::of(r.name, raisedConditionObject(r)), use)) {
            RaiseToCaller d = r; d.delivered = true; throw d;
        }
        if (use >= 0) {
            if (!m.callMode[use]) { RaiseToCaller d = r; d.delivered = true; throw d; }
            if (m.delayed[use]) return r.result;   // (its handler is running: ignored)
            if (auto o = raisedConditionObject(r)) m.enqueue(use, r.name, o);
            return r.result;
        }
    }
    if (rx::eqLit(r.name, "HALT") || rx::eqLit(r.name, "NOMETHOD")) untrappedRaiseError(r);
    return r.result;
}
// A trapped condition's activation that takes it (RexxActivation::willTrap): a running CATCH clause, or SIGNAL ON /
// CALL ON (it or ANY).
inline bool willTrap(MethodTraps &m, const RaiseToCaller &r) {
    const int use = m.trapping(r.name, m.find(r.name));
    if ((m.catches || m.catchAncestor) && m.catchWins(r.name, CatchKey::of(r.name, raisedConditionObject(r)), use)) return true;
    return use >= 0;
}
// RAISE HALT / NOMETHOD (RexxActivation::raiseBecomesError, trunk r13762, bug #2202): when the activation it is raised in
// (the sender) is not going to trap it, it becomes its error (4.1, 97.1, 97.5) where it is raised, with the blocks still
// active: a CATCH SYNTAX around the RAISE takes it, the FINALLY clauses run as for any error. RAISE ... RETURN is
// raised in this activation's caller: an internal routine's is its caller in the same method (MethodTraps::caller).
// Without RETURN it ends the method, routine or program, internal routines included: the sender is its caller, and the
// error is raised in it once the internal routines in between are left (becomesError: the internal call site).
// The caller is known when it is compiled code that called directly (ActivationScope::directCall) or a compiled
// program's launcher (programMain: it traps nothing). An interpreter caller's traps are not visible: the condition
// goes to it as before (raiseToCaller), and it makes the error there when it does not trap it.
inline void raiseBecomesError(RaiseToCaller &r) {
    if (!rx::eqLit(r.name, "HALT") && !rx::eqLit(r.name, "NOMETHOD")) return;
    ActivationScope *a = ActivationScope::current();
    if (!a) return;
    MethodTraps *here = a->traps;
    const bool internal = here && here->internal;
    MethodTraps *sender = nullptr;
    if (internal && !r.exitForm) sender = here->caller;
    else if (a->programMain) sender = nullptr;
    else if (a->directCall) sender = a->saved ? a->saved->traps : nullptr;
    else return;
    if (sender && willTrap(*sender, r)) return;
    if (internal && r.exitForm) { r.becomesError = true; return; }
    untrappedRaiseError(r);
}
inline Value nativeArrayClass();
[[noreturn]] inline void MethodTraps::propagate(const std::optional<Value> &description, std::optional<Value> additional,
                            const std::optional<Value> &result, bool returnForm, bool exitKeyword) const {
    // no active condition: 98.918 "No active condition available for PROPAGATE." (RaiseInstruction::execute,
    // Error_Execution_propagate; was 93.900 with no substitution, shown as "&1.")
    if (!has) throw SyntaxCondition("98.918", "No active condition available for PROPAGATE.", false);
    const bool syntax = name == "SYNTAX";
    // (an error's ADDITIONAL is an array: the substitutions of its message)
    if (syntax && additional) {
        const std::vector<Value> items = additionalItems(*additional);
        if (!additional->isObject()) additional = messageValue(nativeArrayClass(), "OF", items, false);
    }
    if (exitKeyword) finallyBodyCheck("RAISE");
    auto put = [&](const char *key, const Value &v) { object->sendMessage("PUT", {v, Value::string(key)}); };
    if (description) put("DESCRIPTION", requestString(*description));
    if (additional) put("ADDITIONAL", *additional);
    if (result) put("RESULT", *result);
    auto entry = [&](const char *key) -> std::optional<Value> {
        Value v = conditionEntry(object, key);
        if (v.isObject() && dynamic_cast<NilObject *>(v.object.get())) return std::nullopt;
        return v;
    };
    if (!syntax) {
        MessageResult made = object->sendMessage("COPY", {});   // (made, when it was not yet; the handler's stays)
        RaiseToCaller r;
        r.name = name;
        r.exitForm = !returnForm;
        r.exitKeyword = exitKeyword;
        r.object = made && made->isObject() ? made->object : object;
        putLogical(r.object, "PROPAGATED", true);
        putLogical(r.object, "THROWN", false);
        r.rc = entry("RC"); r.description = entry("DESCRIPTION"); r.additional = entry("ADDITIONAL"); r.result = entry("RESULT");
        if (r.description && !r.description->isObject() && r.description->bytes.empty()) r.description.reset();
        raiseBecomesError(r);
        throw r;
    }
    putLogical(object, "PROPAGATED", true);
    Value code = conditionEntry(object, "CODE");
    // (a RAISE without RETURN: in an internal routine for the top level only, RexxActivation::raiseExit)
    SyntaxCondition again(code.isObject() ? std::string("98.900") : code.bytes.str(), name, !returnForm);
    again.propagated = true;
    // ... whose own traps and CATCH clauses do not take it: it is raised in the caller of the method or program, and
    // with RETURN in the caller of this internal routine
    if (internal) {
        const MethodTraps *left = this;
        if (!returnForm) while (left->internal && left->caller) left = left->caller;
        again.leaving = left;
    }
    Value all = conditionEntry(object, "ADDITIONAL");
    if (all.isObject() && !dynamic_cast<NilObject *>(all.object.get()))
        again.substitutions = additionalItems(all);
    // (the message again, from the substitutions given: Activity::reraiseException)
    if (additional && numericCode(again.code)) {
        std::vector<rxobj::Arg> subs; EnvObject::convert(again.substitutions, subs);
        auto fresh = std::make_shared<EnvObject>(rxobj::conditionObject(again.code, subs));
        put("MESSAGE", conditionEntry(fresh, "MESSAGE"));
    }
    // POSITION: the caller's clause (Activity::reraiseException); a compiled trap that takes it, or an interpreter caller,
    // puts its own
    int levels = 1;
    if (!returnForm) for (const MethodTraps *l = this; l->internal && l->caller; l = l->caller) ++levels;
    const CodeFrame *f = threadState().frames;
    while (f && f->entry) f = f->up;
    const int own = levels;
    for (; f && levels > 0; --levels) f = f->up;
    propagatedPosition() = {};
    if (f && !f->entry) put("POSITION", Value::number(std::to_string(f->table[f->at].line)));
    else {
        // an interpreted caller: its clause, from the lines of the code running now
        auto now = std::make_shared<EnvObject>(rxobj::conditionObject("93.900", {}));
        compiledTraceback((RexxObjectPtr)now->handle, nullptr, true);
        const Value lines = messageValue(conditionEntry(now, "TRACEBACK"), "ALLITEMS", {}, false);
        const std::size_t count = std::strtoull(messageValue(lines, "ITEMS", {}, false).bytes.str().c_str(), nullptr, 10);
        int left = own;
        for (std::size_t i = 1; i <= count; ++i) {
            const std::string line = messageValue(lines, "AT", {Value::number(std::to_string(i))}, false).bytes.str();
            const std::size_t from = line.find_first_not_of(' '), to = from == std::string::npos ? from : line.find_first_not_of("0123456789", from);
            if (to == std::string::npos || to == from || left-- > 0) continue;   // (a native method's line has no number)
            propagatedPosition() = {object, line.substr(from, to - from)};
            put("POSITION", Value::string(propagatedPosition().line));
            break;
        }
        // no Rexx code called it (a compiled program's launcher is none of the program's): there is no clause any more, nor a
        // program (Activity::reraiseException; rx2cpp_uncaught, which shows the error, takes the program away)
        const ActivationScope *a = ActivationScope::current();
        if (!propagatedPosition().object && a && a->programMain) object->sendMessage("REMOVE", {Value::string("POSITION")});
    }
    again.conditionObject = object;
    throw again;
}
// NOSTRING (RexxObject::requestString used STRING): raised in the running activation when it traps it.
inline void raiseNoString(const Value &text, const Value &object) {
    if (optionSyntax(ActivationScope::NOSTRING_SYNTAX, "NOSTRING")) {
        SyntaxCondition e("98.973", "Object \"" + text.bytes.str() + "\" does not have a string representation", false);
        e.substitutions = {text};
        throw e;
    }
    ActivationScope *a = ActivationScope::current();
    if (!a || !a->traps || (a->traps->trapping("NOSTRING", MethodTraps::NOSTRING) < 0 && !a->traps->catchesKind("NOSTRING"))) return;
    RaiseToCaller r;
    r.name = "NOSTRING"; r.description = text; r.additional = object;
    if (auto o = raisedConditionObject(r)) MethodTraps::deliver("NOSTRING", o);
}
inline const bool noStringInstalled = (noStringHook() = &raiseNoString, true);
// .RS of the running activation (RexxActivation::rexxVariable): before any command the symbol's own name ".RS".
inline Value returnStatusValue() {
    ActivationScope *a = ActivationScope::current();
    if (!a || !a->returnStatus) return Value::string(".RS");
    return Value::number(std::to_string(*a->returnStatus));
}
// After a REPLY, the running native method entry takes the locks it runs on from now on (the native package installs
// it): the object's lock for a guarded method (GUARD ON, the entry's compiled-scope lock let go while it waits), and
// the compiled-scope lock when the method ran under its caller's until the reply.
inline void (*&replyLocksHook())(bool) { static void (*hook)(bool) = nullptr; return hook; }
// GUARD in a compiled method (RexxInstructionGuard): the native package installs the hook, which acts on the running
// native method entry: 1 GUARD ON, 0 GUARD OFF (each only when the state changes, as RexxActivation::guardOn / Off),
// 2 wait for a change to the object's compiled variables (the object's lock let go meanwhile when held, then taken back:
// RexxActivation::guardWait).
inline void (*&guardHook())(int) { static void (*hook)(int) = nullptr; return hook; }
inline void guardInstruction(bool on) { if (guardHook()) guardHook()(on ? 1 : 0); }
template <class Test> void guardWhen(bool on, Test &&test) {
    guardInstruction(on);
    while (!test()) {
        if (!guardHook()) throw std::runtime_error("GUARD WHEN outside a native method entry");
        guardHook()(2);
    }
}
// REPLY (RexxActivation::reply). A method that replies runs on an activity of its own from the start: its declaration
// stub (with the method's guard, on the caller's activity, so the object stays locked by the caller until the reply)
// starts it unguarded with a reply box (an interpreter object of the declaration package) as an extra last argument
// and waits on the box. ReplyScope takes the box off the arguments for the method's activation; REPLY sends the box
// its value (the stub returns it to the caller, its lock goes) and a guarded method then takes the object's lock on
// its own activity (waiting while the caller's activity holds it, as interpreted) and runs on. RETURN / EXIT with a
// value after it: 98.936 / 98.937 (afterReply). A second REPLY: 98.935. In an internal routine (or without a box):
// 99.919.
struct ReplyScope {
    std::vector<std::optional<Value>> arguments;
    std::optional<Value> box;
    bool guarded;
    bool replied = false;
    ReplyScope *saved;
    static ReplyScope *&current() { thread_local ReplyScope *c = nullptr; return c; }
    ReplyScope(const std::vector<std::optional<Value>> &args, bool guard) : arguments(args), guarded(guard), saved(current()) {
        if (!arguments.empty()) { box = arguments.back(); arguments.pop_back(); }
        current() = this;
    }
    ~ReplyScope() { current() = saved; }
    ReplyScope(const ReplyScope &) = delete;
    ReplyScope &operator=(const ReplyScope &) = delete;
};
inline void replyInstruction(const std::optional<Value> &value, bool internal) {
    ReplyScope *r = ReplyScope::current();
    if (internal || !r || !r->box) raiseSyntaxCode(Value::number("99.919"), {});
    if (r->replied) raiseSyntaxCode(Value::number("98.935"), {});
    r->replied = true;
    std::vector<Value> args;
    if (value) args.push_back(*value);
    sendMessage(*r->box, "REPLY", args);
    if (replyLocksHook()) replyLocksHook()(r->guarded);
}
inline Value afterReply(Value value, bool exitForm, bool internal) {
    ReplyScope *r = ReplyScope::current();
    if (!internal && r && r->replied) raiseSyntaxCode(Value::number(exitForm ? "98.937" : "98.936"), {});
    return value;
}
// A compiled package routine called by compiled code: a RAISE that ends it reaches this caller (raisedInCaller).
template <class Call> Value runRaising(Call &&call) {
    try { return call(); }
    catch (const RaiseToCaller &r) {
        noResultPending() = false;
        std::optional<Value> v = raisedInCaller(r);
        return v ? *v : noResult();
    }
}
// CONDITION() in an activation that traps nothing: no condition information.
inline Value noCondition(const std::optional<Value> &arg) {
    const char option = MethodTraps::conditionOption(arg);
    if (option == 'A' || option == 'O') return nil();
    return Value::string(std::string());
}
inline Value interpreterVersion() { return Value::string(rxobj::interpreterVersion()); }
// The interpreter's system name (first word of PARSE SOURCE: LINUX, WindowsNT, ...).
inline std::string interpreterSystem() {
    static const std::string name = [] {
        RexxThreadContext *t = rxobj::need();
        static const char source[] = "parse source s .\nreturn s\n";
        RexxRoutineObject r = rxobj::internalRoutine(t, t->NewRoutine("rx2cpp_system", source, sizeof(source) - 1));
        RexxObjectPtr v = r == NULLOBJECT ? NULLOBJECT : t->CallRoutine(r, t->NewArray(0));
        if (t->CheckCondition() || v == NULLOBJECT) { t->ClearCondition(); throw std::runtime_error("cannot read PARSE SOURCE"); }
        return std::string(t->ObjectToStringValue(v));
    }();
    return name;
}
inline Value libraryContext() { static const Value c = Value::fromObject(std::make_shared<LibraryContext>()); return c; }
// .CONTEXT of code from one source file of a combined library (its path: a literal, so one object per access site)
inline Value libraryContext(const char *sourcePath) { return Value::fromObject(std::make_shared<LibraryContext>(sourcePath)); }
inline Value argumentArray(const std::vector<std::optional<Value>> &args);
inline Value selfObject();
// .METHODS / .ROUTINES / .RESOURCES in a native library (RexxActivation::rexxVariable: the package's own table,
// settings.parentCode->getMethods() / getRoutines() / getResources(); the symbol's own name when the package has none).
// The Package methods answer copies (DEFINEDMETHODS, ROUTINES, RESOURCES), so one is taken at the first use and
// answered every time after, as the same object, as interpreted. A package with none has an empty copy: the name.
struct PackageTable { bool taken = false; std::optional<Value> table; };
inline Value packageTable(PackageTable &kept, const char *selector, const char *symbol) {
    if (!kept.taken) {
        RexxThreadContext *t = rxobj::need();
        RexxObjectPtr pkg = rxobj::libraryPackage();
        RexxObjectPtr v = pkg == NULLOBJECT ? NULLOBJECT : t->SendMessage0(pkg, selector);
        if (t->CheckCondition()) { t->ClearCondition(); v = NULLOBJECT; }
        if (v != NULLOBJECT && v != t->Nil()) {
            // (the declaration package also holds rx2cpp's own routines, RX2CPP_MAIN, RX2CPP_TAKE, ...: not the program's)
            RexxObjectPtr indexes = t->SendMessage0(v, "ALLINDEXES");
            if (indexes != NULLOBJECT && !t->CheckCondition() && t->IsArray(indexes)) {
                size_t count = t->ArrayItems((RexxArrayObject)indexes);
                for (size_t i = 1; i <= count; ++i) {
                    RexxObjectPtr index = t->ArrayAt((RexxArrayObject)indexes, i);
                    if (index == NULLOBJECT || !t->IsString(index)) continue;
                    if (std::strncmp(t->StringData((RexxStringObject)index), "RX2CPP_", 7) == 0) {
                        RexxObjectPtr gone = t->SendMessage1(v, "REMOVE", index);
                        if (gone != NULLOBJECT) t->ReleaseLocalReference(gone);
                    }
                    t->ReleaseLocalReference(index);
                }
            }
            if (t->CheckCondition()) t->ClearCondition();
            if (indexes != NULLOBJECT) t->ReleaseLocalReference(indexes);
            RexxObjectPtr n = t->SendMessage0(v, "ITEMS");
            wholenumber_t items = 0;
            if (n == NULLOBJECT || !t->ObjectToWholeNumber(n, &items)) { t->ClearCondition(); items = 0; }
            if (n != NULLOBJECT) t->ReleaseLocalReference(n);
            if (items > 0) kept.table = Value::fromObject(std::make_shared<EnvObject>((void *)rxobj::pinRef(t, v)));
            t->ReleaseLocalReference(v);
        }
        kept.taken = true;
    }
    if (!kept.table) return Value::string(symbol);
    return *kept.table;
}
inline Value packageMethodsSpecial() { static PackageTable k; return packageTable(k, "DEFINEDMETHODS", ".METHODS"); }
inline Value packageRoutinesSpecial() { static PackageTable k; return packageTable(k, "ROUTINES", ".ROUTINES"); }
inline Value packageResourcesSpecial() { static PackageTable k; return packageTable(k, "RESOURCES", ".RESOURCES"); }
// .CONTEXT of a compiled activation (RexxContext, ContextClass.cpp): its NUMERIC settings, arguments, condition, clause
// line, name and variables, read from the activation when they are asked for. As a value (liveContext) it is one object for
// each level, and answers until the level ends (98.981 then). Interpreted code gets a stand-in of the class
// rxobj::standIns makes, whose methods ask this object (RX2CPP_CONTEXT). Claude (Opus 5.6), 2026-12-30.
inline Value realExecutable(bool method, const std::string &scopeClass, const std::string &selector, bool classSide) {
    RexxThreadContext *t = rxobj::need();
    if (method) {
        void *cls = rxobj::findClass(scopeClass);
        if (!cls) return nil();
        Value c = EnvObject::adopt(cls);
        // (a class method: the class object's own, ObjectClass::instanceMethod)
        MessageResult found = c.object->sendMessage(classSide ? "INSTANCEMETHOD" : "METHOD", {Value::string(selector)});
        return found ? *found : nil();
    }
    if (rxobj::libraryPackage() == NULLOBJECT) return nil();
    Value pkg = Value::fromObject(std::make_shared<EnvObject>((void *)rxobj::pinRef(t, rxobj::libraryPackage())));
    MessageResult found = pkg.object->sendMessage("FINDROUTINE", {Value::string(selector)});
    return found ? *found : nil();
}
// The interpreter's Method or Routine of a compiled body with the body's source lines, which the compiled object does
// not have: SOURCE answers them. It is the same interpreter object (its own reference to it), so it is identical to the
// method found by any other way, and every other message, and interpreted code, meet the object itself.
struct SourcedExecutable final : EnvObject {
    const std::vector<std::string> *file;
    BodyLocation *at;
    SourcedExecutable(void *h, const std::vector<std::string> *f, BodyLocation *a) : EnvObject(h), file(f), at(a) {}
    MessageResult sendMessage(const std::string &given, const std::vector<Value> &a) override {
        std::string s = given;
        for (char &c : s) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        if (s != "SOURCE" || !a.empty()) return EnvObject::sendMessage(given, a);
        MessageResult made = envClass("ARRAY").object->sendMessage("NEW", {});
        if (!made) throw std::runtime_error("cannot create an array");
        static std::mutex guard;   // (the location changes: one taking at a time)
        std::vector<std::string> lines;
        { std::lock_guard<std::mutex> l(guard); lines = bodySourceLines(*file, *at); }
        for (const std::string &line : lines) made->object->sendMessage("APPEND", {Value::string(line)});
        return made;
    }
};
inline Value activationExecutable(bool method, const std::string &scopeClass, const std::string &selector, bool classSide) {
    Value real = realExecutable(method, scopeClass, selector, classSide);
    if (!bodySourceHook() || !real.isObject() || !real.object->asEnv()) return real;
    std::string key = std::string(!method ? "R" : classSide ? "C" : "M") + " " + scopeClass + " " + selector;
    for (char &c : key) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    const std::vector<std::string> *file = nullptr;
    BodyLocation *at = nullptr;
    if (!bodySourceHook()(key, file, at)) return real;
    void *own = (void *)rxobj::pinRef(rxobj::need(), (RexxObjectPtr)real.object->asEnv()->handle);
    return Value::fromObject(std::make_shared<SourcedExecutable>(own, file, at));
}
inline RexxObjectPtr compiledStackFrame(RexxThreadContext *t, RexxObjectPtr standIn, const TraceFrame &f, const std::string &line, const std::string &program) {
    const ClauseInfo &who = f.table[-1];
    const std::string body = who.text, scope = body.size() ? std::string(who.text + body.size() + 1) : std::string();
    const char *type = f.label ? "INTERNALCALL" : who.depth == BodyMethod ? "METHOD" : who.depth == BodyProgram ? "PROGRAM" : who.depth == BodyCompile ? "COMPILE" : "ROUTINE";
    const std::string name = f.label ? std::string(f.label) : (who.depth == BodyProgram || who.depth == BodyCompile) && !program.empty() ? program : body;
    const std::string executable = std::string(who.depth != BodyMethod ? "R" : who.line ? "C" : "M") + " " + scope + " " + body;
    rxobj::LocalRefs temps(t);
    auto text = [&](const std::string &s) { return temps((RexxObjectPtr)t->NewString(s.data(), s.size())); };
    std::vector<rxobj::Arg> conv;
    if (f.self && instanceValueHook()) EnvObject::convert({instanceValueHook()(f.self)}, conv);
    static const std::vector<std::optional<Value>> none;
    const Value given = argumentArray(f.args ? *f.args : none);
    EnvObject *list = given.isObject() ? envOf(given.object.get()) : nullptr;
    RexxArrayObject a = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(7));
    t->ArrayPut(a, text(type), 1);
    t->ArrayPut(a, text(name), 2);
    t->ArrayPut(a, text(executable), 3);
    t->ArrayPut(a, !conv.empty() && conv[0].obj ? (RexxObjectPtr)conv[0].obj : t->Nil(), 4);
    t->ArrayPut(a, list ? (RexxObjectPtr)list->handle : temps((RexxObjectPtr)t->NewArray(0)), 5);
    t->ArrayPut(a, temps(t->WholeNumber(f.clause->line)), 6);
    t->ArrayPut(a, text(line), 7);
    return t->SendMessage(standIn, "NEW", a);
}
Value activationStackFrames();
struct ActivationContext final : ObjectDispatch, std::enable_shared_from_this<ActivationContext> {
    Variables *vars = nullptr;
    const std::vector<std::optional<Value>> *args = nullptr;
    const CodeFrame *frame = nullptr;
    MethodTraps *traps = nullptr;
    std::optional<int> *returnStatus = nullptr;
    std::size_t line = 0;
    std::string name;
    std::string scopeClass;          // the method's class ('' for a routine)
    std::string selector;            // the method / routine whose executable this is
    bool method = false, classSide = false;
    Value self = nil();
    bool live = false, ended = false;
    long id = 0;
    std::shared_ptr<EnvObject> standIn;
    std::shared_ptr<EnvObject> helper;   // the context of the INTERPRET string that asked: its settings, while it runs
    static std::mutex &guard() { static std::mutex m; return m; }
    static std::unordered_map<long, std::weak_ptr<ActivationContext>> &all() { static std::unordered_map<long, std::weak_ptr<ActivationContext>> m; return m; }
    ~ActivationContext() override { if (id) { std::lock_guard<std::mutex> l(guard()); all().erase(id); } }
    EnvObject *asEnv() override;
    std::string display() const override { return "a RexxContext"; }
    MessageResult sendMessage(const std::string &given, const std::vector<Value> &a) override {
        std::string s = given;
        for (char &c : s) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
        static const std::unordered_set<std::string> asked = {"DIGITS", "FUZZ", "FORM", "ARGS", "CONDITION", "LINE", "NAME", "RS", "PACKAGE",
            "EXECUTABLE", "VARIABLES", "COPY", "STACKFRAMES", "INVOCATION", "THREAD", "INTERPRETER"};
        if (!asked.count(s) || !a.empty()) return asEnv()->sendMessage(given, a);
        if (s == "COPY") {
            SyntaxCondition e("93.970", "COPY method is not supported for object a RexxContext", false);
            e.substitutions.push_back(Value::string("a RexxContext"));
            throw e;
        }
        if (ended) throw SyntaxCondition("98.981", "Target RexxContext is no longer active", false);
        if (helper && (s == "DIGITS" || s == "FUZZ" || s == "FORM" || s == "LINE" || s == "VARIABLES" || s == "RS")) {
            std::shared_ptr<EnvObject> h = std::move(helper);
            helper.reset();
            try { MessageResult r = h->sendMessage(s, {}); helper = std::move(h); return r; }
            catch (const SyntaxCondition &) {}   // (the string has ended)
        }
        if (s == "DIGITS") return Value::number(std::to_string(vars->numeric.digits));
        if (s == "FUZZ") return Value::number(std::to_string(vars->numeric.fuzz));
        if (s == "FORM") return Value::string(vars->numeric.engineering ? "ENGINEERING" : "SCIENTIFIC");
        if (s == "ARGS") return argumentArray(*args);
        if (s == "CONDITION") {
            if (!traps || !traps->has || !traps->object || traps->object->isNilObject()) return nil();
            MessageResult copy = traps->object->sendMessage("COPY", {});
            return copy ? *copy : Value::fromObject(traps->object);
        }
        if (s == "LINE") return Value::number(std::to_string(live && frame ? frame->table[frame->at].line : line));
        if (s == "NAME") return Value::string(name);
        if (s == "RS") return returnStatus && *returnStatus ? Value::number(std::to_string(**returnStatus)) : nil();
        if (s == "PACKAGE") return libraryContext().object->sendMessage("PACKAGE", {});
        if (s == "EXECUTABLE") return activationExecutable(method, scopeClass, selector, classSide);
        if (s == "VARIABLES") return variableDirectory();
        if (s == "STACKFRAMES") return activationStackFrames();
        throw SyntaxCondition("98.900", ".CONTEXT~" + s + " is not available in compiled code", false);
    }
    // RexxActivation::getAllLocalVariables: a Directory of the variables (a stem by its Stem object), SELF and SUPER
    Value variableDirectory() {
        std::vector<std::pair<std::string, Value>> variables;
        std::unordered_set<std::string> stems;
        forEachVariable(*vars, [&](const std::string &n, const Value &value) {
            const std::size_t dot = n.find('.');
            if (dot == std::string::npos) variables.emplace_back(n, value);
            else stems.insert(n.substr(0, dot + 1));
        });
        vars->exposed.any([&](const char *e, std::size_t len) {
            const std::string n(e, len);
            if (!n.empty() && n.back() == '.') stems.insert(n);
            else if (const Value *v = lookup(*vars, n)) variables.emplace_back(n, *v);
            return false;
        });
        for (const std::string &st : stems) variables.emplace_back(st, stemArg(*vars, st));
        MessageResult d = envClass("DIRECTORY").object->sendMessage("NEW", {});
        if (!d) throw std::runtime_error("cannot create a directory");
        for (const auto &entry : variables) d->object->sendMessage("PUT", {entry.second, Value::string(entry.first)});
        if (method) {
            d->object->sendMessage("PUT", {self, Value::string("SELF")});
            if (void *cls = rxobj::findClass(scopeClass)) {
                Value c = EnvObject::adopt(cls);
                if (MessageResult super = c.object->sendMessage("SUPERCLASS", {})) d->object->sendMessage("PUT", {*super, Value::string("SUPER")});
            }
        }
        return *d;
    }
};
inline Value activationContext(Variables &vars, const std::vector<std::optional<Value>> &arguments, std::size_t line,
                               const std::string &name, const char *scopeClass, const char *selector, bool classSide) {
    auto c = std::make_shared<ActivationContext>();
    c->vars = &vars;
    c->args = &arguments;
    if (ActivationScope *a = ActivationScope::current()) {
        c->traps = a->traps;
        c->returnStatus = &a->returnStatus;
    }
    const CodeFrame *f = threadState().frames;
    while (f && f->entry) f = f->up;   // (asked from a string: RX2CPP_1_CONTEXT's own)
    c->frame = f;
    c->line = line;
    c->name = name;
    c->scopeClass = scopeClass;
    c->selector = selector;
    c->method = *scopeClass != '\0';
    c->classSide = classSide;
    if (c->method) c->self = selfObject();
    return Value::fromObject(c);
}
// The level's context as a value: one object, whatever asks for it. fresh: made for this level just now.
inline Value keptContext(const Value &fresh) {
    auto c = std::dynamic_pointer_cast<ActivationContext>(fresh.object);
    if (!c || !c->frame) return fresh;
    CodeFrame *f = const_cast<CodeFrame *>(c->frame);
    if (f->context) return Value::fromObject(*f->context);
    c->live = true;
    f->context = new std::shared_ptr<ObjectDispatch>(c);
    return fresh;
}
inline Value liveContext(Variables &vars, const std::vector<std::optional<Value>> &arguments, std::size_t line,
                         const std::string &name, const char *scopeClass, const char *selector, bool classSide) {
    return keptContext(activationContext(vars, arguments, line, name, scopeClass, selector, classSide));
}
inline void CodeFrame::contextEnds(CodeFrame *f) {
    std::shared_ptr<ObjectDispatch> *kept = std::exchange(f->context, nullptr);
    if (auto *c = dynamic_cast<ActivationContext *>(kept->get())) {
        c->ended = true;
        c->vars = nullptr; c->args = nullptr; c->frame = nullptr; c->traps = nullptr; c->returnStatus = nullptr;
        c->self = nil(); c->helper.reset();
    }
    delete kept;
}
inline EnvObject *ActivationContext::asEnv() {
    if (standIn) return standIn.get();
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    const rxobj::StandIns &c = rxobj::standIns(t);
    if (c.context == NULLOBJECT) throw std::runtime_error("no RexxContext for interpreted code");
    static std::atomic<long> last{0};
    id = ++last;
    { std::lock_guard<std::mutex> l(guard()); all()[id] = shared_from_this(); }
    RexxObjectPtr made = temps(t->SendMessage1(c.context, "NEW", temps(t->WholeNumber(id))));
    if (made == NULLOBJECT) { t->ClearCondition(); throw std::runtime_error("no RexxContext for interpreted code"); }
    standIn = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, made));
    return standIn.get();
}
// The stack frames of the running code, whichever level's context is asked (Activity::generateStackFrames): as a condition
// object made here has them (compiledTraceback).
inline Value activationStackFrames() {
    auto now = std::make_shared<EnvObject>(rxobj::conditionObject("93.900", {}));
    compiledTraceback((RexxObjectPtr)now->handle, nullptr, true);
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    RexxObjectPtr list = temps(t->DirectoryAt((RexxDirectoryObject)now->handle, "STACKFRAMES"));
    RexxObjectPtr all = list != NULLOBJECT ? temps(t->SendMessage0(list, "ALLITEMS")) : NULLOBJECT;
    if (all == NULLOBJECT || !t->IsArray(all)) { t->ClearCondition(); return nil(); }
    return Value::fromObject(std::make_shared<EnvObject>((void *)rxobj::pinRef(t, all)));
}
// RX2CPP_CONTEXT(what, message): a stand-in asks. what: a context's number, or the executable of a stack frame
// (M, C or R for a method, class method or routine, a blank, the class, a blank, the name).
inline Value standInAnswer(const std::string &what, const std::string &message) {
    if (!what.empty() && std::isdigit(static_cast<unsigned char>(what[0]))) {
        std::shared_ptr<ActivationContext> c;
        {
            std::lock_guard<std::mutex> l(ActivationContext::guard());
            auto it = ActivationContext::all().find(std::strtol(what.c_str(), nullptr, 10));
            if (it != ActivationContext::all().end()) c = it->second.lock();
        }
        if (!c) throw SyntaxCondition("98.981", "Target RexxContext is no longer active", false);
        MessageResult r = c->sendMessage(message, {});
        return r ? *r : nil();
    }
    if (what.size() < 3) return nil();
    const std::size_t blank = what.find(' ', 2);
    if (blank == std::string::npos) return nil();
    return activationExecutable(what[0] != 'R', what.substr(2, blank - 2), what.substr(blank + 1), what[0] == 'C');
}
// The method's own argument list as an interpreter array (omitted arguments stay empty slots): FORWARD's default ARGUMENTS.
inline Value argumentArray(const std::vector<std::optional<Value>> &args) {
    Value array = envClass("ARRAY");
    MessageResult made = array.object->sendMessage("NEW", {Value::string(std::to_string(args.size()))});
    if (!made) throw std::runtime_error("cannot create argument array");
    for (std::size_t i = 0; i < args.size(); ++i)
        if (args[i]) made->object->sendMessage("PUT", {*args[i], Value::string(std::to_string(i + 1))});
    return *made;
}
#endif
// An omitted argument slot (CALL f(,x) / obj~m(,x)).
inline Value omittedArgument() { return Value::fromObject(std::make_shared<EnvObject>(nullptr)); }
inline const bool omittedItemInstalled = (omittedItemHook() = &omittedArgument, true);
// SELF inside a native method is the receiver, as the interpreter sees it.
inline Value selfObject() {
    if (selfObjectHook) if (auto v = selfObjectHook()) return *v;
    void *h = rxobj::selfHandle();
    if (!h) throw std::runtime_error("SELF is not available here");
    return EnvObject::adopt(h);
}
// An environment symbol (.NAME), resolved as PackageClass::findClass does. A class of this package, of a package it
// requires or of the REXX package is fixed once found (the interpreter keeps it in the RexxDotVariable); any other
// name is looked up every time (the package's LOCAL, .local, .environment). Each compiled site keeps its EnvName
// (RX_ENV): the value found is kept with the object it came from, so the same object again is the same value, with no
// conversion and no pin.
struct EnvName {
    std::string name;
    int state = 0;            // 0 not yet resolved, 1 fixed, 2 looked up each time
    Value value;
    void *last = nullptr;     // (2) the object `value` came from, pinned while kept
    // (2) the interpreter epoch (rx_api_epoch.hpp) when `value` was looked up: while it has not moved, nothing can have
    // changed the three directories, and `value` is the answer (an unknown name too: the empty `last`)
    unsigned long epoch = 0;
    bool unknown = false;
    explicit EnvName(std::string n) : name(std::move(n)), value(Value::string(std::string())) {}
};
inline EnvName &envName(const std::string &name) {
    static thread_local std::unordered_map<std::string, std::unique_ptr<EnvName>> *names =
        new std::unordered_map<std::string, std::unique_ptr<EnvName>>;   // (never destroyed: values outlive the interpreter)
    auto &slot = (*names)[name];
    if (!slot) slot = std::make_unique<EnvName>(name);
    return *slot;
}
#ifdef RX2CPP_HOST_API
// A condition the interpreter left pending (a SETMETHOD entry, an UNKNOWN method or a security manager that raised):
// raised in compiled code as the interpreter's, with its condition object.
[[noreturn]] inline void raisePending(RexxThreadContext *t, const std::string &what) {
    std::string code, text;
    rxobj::takePending(t, code, text, "error in " + what);
    SyntaxCondition raised(code, text, false);
    for (const std::string &a : rxobj::lastAdditional()) raised.substitutions.push_back(Value::string(a));
    raised.conditionObject = takeKeptCondition();
    throwRaised(raised);
}
// SecurityManager::callSecurityManager: the message (LOCAL, ENVIRONMENT, STREAM, ...) sent to the manager with its
// Directory of arguments; a result is required (91.999) and must be exactly 0 or 1 (34.903): true, the manager
// handled it (its answer in the RESULT entry).
inline bool askSecurityManager(RexxThreadContext *t, RexxObjectPtr manager, const char *what, RexxDirectoryObject args) {
    std::vector<rxobj::Arg> in(1); in[0].obj = (void *)args;
    rxobj::Result r; std::string code, text;
    struct Asking { bool saved; Asking() : saved(std::exchange(rxobj::securityCallInProgress(), true)) {} ~Asking() { rxobj::securityCallInProgress() = saved; } } asking;
    if (!rxobj::send((void *)manager, what, in, r, code, text)) {
        SyntaxCondition raised(code, text, false);
        for (const std::string &a : rxobj::lastAdditional()) raised.substitutions.push_back(Value::string(a));
        raised.conditionObject = takeKeptCondition();
        throwRaised(raised);
    }
    if (r.kind == 0) {
        SyntaxCondition missing("91.999", std::string("Message \"") + what + "\" did not return a result.", false);
        missing.substitutions.push_back(Value::string(what));
        throw missing;
    }
    std::string answer = r.bytes;
    if (r.kind == 2) { answer = t->ObjectToStringValue((RexxObjectPtr)r.obj); rxobj::release(r.obj); }
    if (answer != "0" && answer != "1") {
        SyntaxCondition bad("34.903", "Authorization return value must be exactly \"0\" or \"1\"; found \"" + answer + "\".", false);
        bad.substitutions.push_back(Value::string(answer));
        throw bad;
    }
    return answer == "1";
}
inline RexxObjectPtr securityResult(RexxThreadContext *t, RexxDirectoryObject args) {
    RexxObjectPtr result = t->DirectoryAt(args, "RESULT");
    if (t->CheckCondition()) raisePending(t, "AT");
    return result;
}
// PackageClass::findClass's search for a name that is not a class, with the package's security manager (manager; secured
// -1: its fields were not found, so the package answers it: PackageClass~findClass): the package LOCAL, the manager's
// LOCAL, .local, its ENVIRONMENT, .environment. SecurityManager::callSecurityManager: LOCAL / ENVIRONMENT sent with a
// Directory holding NAME; a result is required and must be exactly 0 or 1; 1 answers the RESULT entry (none: the
// search goes on). found: the answer is an entry whose value is .nil (the object answered is then NULLOBJECT).
inline RexxObjectPtr securedEnvironmentLookup(RexxThreadContext *t, const std::string &name, int secured, RexxObjectPtr manager, bool &found) {
    found = false;
    if (secured < 0) {
        // (only an entry that is .nil and no entry at all both answer .nil here: .nil it is when a directory has the name)
        RexxObjectPtr r = t->SendMessage1(rxobj::libraryPackage(), "FINDCLASS", (RexxObjectPtr)t->String(name.c_str()));
        if (t->CheckCondition()) raisePending(t, "FINDCLASS");
        if (r != NULLOBJECT && r != t->Nil()) return r;
        rxobj::EnvDirs &d = rxobj::findEnvDirs(t);
        for (RexxDirectoryObject dir : {d.pkg, d.local, d.global}) {
            if (dir == NULLOBJECT) continue;
            RexxObjectPtr has = t->SendMessage1((RexxObjectPtr)dir, "HASINDEX", (RexxObjectPtr)t->String(name.c_str()));
            if (t->CheckCondition()) raisePending(t, "HASINDEX");
            if (has != NULLOBJECT && t->IsString(has) && std::string(t->ObjectToStringValue(has)) == "1") { found = true; break; }
        }
        return NULLOBJECT;
    }
    rxobj::EnvDirs &d = rxobj::findEnvDirs(t);
    auto get = [&](RexxDirectoryObject dir) -> RexxObjectPtr {
        if (dir == NULLOBJECT) return NULLOBJECT;
        RexxObjectPtr o = t->DirectoryAt(dir, name.c_str());
        if (t->CheckCondition()) raisePending(t, "AT");
        return o;
    };
    auto ask = [&](const char *what) -> RexxObjectPtr {
        RexxDirectoryObject args = t->NewDirectory();
        t->DirectoryPut(args, (RexxObjectPtr)t->String(name.c_str()), "NAME");
        return askSecurityManager(t, manager, what, args) ? securityResult(t, args) : NULLOBJECT;
    };
    RexxObjectPtr o = get(d.pkg);
    if (o == NULLOBJECT && manager != NULLOBJECT) o = ask("LOCAL");
    if (o == NULLOBJECT) o = get(d.local);
    if (o == NULLOBJECT && manager != NULLOBJECT) o = ask("ENVIRONMENT");
    if (o == NULLOBJECT) o = get(d.global);
    return o;
}
#endif
// An environment symbol's value (PackageClass::findClass), or none when no source has it (the symbol is then a
// special name's value, or its own name).
inline std::optional<Value> envFind(EnvName &e) {
    if (e.state == 1) return e.value;
    const std::string &name = e.name;
    if (e.state == 0) {
        if (packageClassHook) if (auto v = packageClassHook(name)) { e.value = *v; e.state = 1; return e.value; }
#ifdef RX2CPP_HOST_API
        if (rxobj::bifStatsOn()) rxobj::bifStat("environment symbol first resolved by the interpreter: " + name);
        // (.LOCAL and .ENVIRONMENT are entries of .environment, found as any other: a security manager is asked for them
        // too, as interpreted)
        void *h = rxobj::packageClass(name);
#else
        void *h = (rx::eqLit(name, "LOCAL") || rx::eqLit(name, "ENVIRONMENT")) ? rxobj::environmentObject(name) : rxobj::findClass(name);
#endif
        if (h) { e.value = Value::fromObject(std::make_shared<EnvObject>(h)); e.state = 1; return e.value; }
        e.state = 2;
    }
#ifdef RX2CPP_HOST_API
    if (e.epoch != 0 && e.epoch == rxobj::interpreterEpoch()) {
        rxobj::bifStat("environment symbol kept (epoch)");
        if (e.unknown) return std::nullopt;
        return e.value;
    }
    RexxThreadContext *t = rxobj::need();
    // Kept only when the three directories answer this name from their entries (rxobj::environmentEntriesOnly, asked before the
    // lookup: no SETMETHOD entry or UNKNOWN method, whose value is computed at each read) and the package has no
    // security manager (asked at every lookup, as interpreted). The lookup's calls then run no Rexx code (DirectoryAt
    // of entries, below the string value of a String and the pin table): the epoch read after them is the one the
    // answer belongs to.
    RexxObjectPtr manager = NULLOBJECT;
    const int secured = rxobj::packageSecurityManager(t, rxobj::libraryPackage(), manager);
    const bool keep = secured == 0 && rxobj::environmentEntriesOnly(t, name);
    // (kept: the lookup below runs no Rexx code, so it does not move the epoch either; otherwise every miss would throw
    // away the values other symbols keep, and interleaved symbols would never be answered from the cache)
    std::optional<rxobj::QuietEpoch> quiet;
    if (keep) quiet.emplace();
    rxobj::bifStat(keep ? "environment symbol looked up (kept after)" : "environment symbol looked up (not kept)");
    bool found = false;
    RexxObjectPtr o = secured == 0 ? rxobj::environmentLookup(t, name) : securedEnvironmentLookup(t, name, secured, manager, found);
    if (secured == 0 && t->CheckCondition()) raisePending(t, "AT");
    if (found && o == NULLOBJECT) { e.epoch = 0; e.unknown = false; e.value = nil(); return e.value; }   // (an entry that is .nil)
    auto remember = [&]() { e.epoch = keep ? rxobj::interpreterEpoch() : 0; };
    if (o == NULLOBJECT) { e.unknown = true; remember(); return std::nullopt; }
    e.unknown = false;
    if ((void *)o == e.last) { t->ReleaseLocalReference(o); remember(); return e.value; }
    Value v = Value::string(std::string());
    const char *plainData = nullptr; std::size_t plainLength = 0;
    if (rxobj::plainStringBytes(t, o, plainData, plainLength)) v = Value::string(std::string(plainData, plainLength));
    else if (rxobj::isPlainString(t, o)) {
        // A String entry (.local~v1 = 'a') is a string value in compiled code, as strings are everywhere.
        RexxStringObject so = (RexxStringObject)t->ObjectToString(o);
        v = Value::string(std::string(t->StringData(so), t->StringLength(so)));
        if ((RexxObjectPtr)so != o) t->ReleaseLocalReference((RexxObjectPtr)so);
    }
    else v = Value::fromObject(std::make_shared<EnvObject>((void *)rxobj::pinRef(t, o)));
    void *kept = (void *)rxobj::pinRef(t, o);
    if (e.last) rxobj::unpinRef(t, e.last);
    e.last = kept;
    e.value = v;
    t->ReleaseLocalReference(o);
    e.epoch = keep ? rxobj::interpreterEpoch() : 0;
    return v;
#else
    if (void *entry = rxobj::environmentEntry(name)) return Value::fromObject(std::make_shared<EnvObject>(entry));
    return std::nullopt;
#endif
}
// An unknown environment symbol is its own name (.FOO).
inline Value envValue(EnvName &e) {
    if (e.state == 1) return e.value;
#ifdef RX2CPP_HOST_API
    // (envFind's kept answer, most of the calls: the value alone)
    if (e.state == 2 && e.epoch != 0 && !e.unknown && e.epoch == rxobj::interpreterEpoch() && !rxobj::bifStatsOn()) return e.value;
#endif
    if (auto v = envFind(e)) return std::move(*v);
    return Value::string("." + e.name);
}
// .RS .LINE .CONTEXT .METHODS .RESOURCES .ROUTINES: an environment symbol first, as any (RexxDotVariable::evaluate:
// resolveDotVariable, which asks a security manager too), the activation's special value when no source has it.
template <class F> inline Value envOrSpecial(EnvName &e, F &&special) {
    if (auto v = envFind(e)) return std::move(*v);
    return special();
}
// One environment symbol of the compiled code: its EnvName found once per site and thread.
#define RX_ENV(N) ([]() -> ::rx::Value { static thread_local ::rx::EnvName *_rxE = nullptr; if (!_rxE) _rxE = &::rx::envName(N); return ::rx::envValue(*_rxE); }())
// A special name (.RS, .LINE, ...): the environment symbol of that name first, else SPECIAL (an expression).
#define RX_ENV_SPECIAL(N, ...) ([&]() -> ::rx::Value { static thread_local ::rx::EnvName *_rxE = nullptr; if (!_rxE) _rxE = &::rx::envName(N); return ::rx::envOrSpecial(*_rxE, [&]() -> ::rx::Value { return __VA_ARGS__; }); }())
// .NAME environment symbols resolve to the interpreter's own classes (.ARRAY, .DIRECTORY, .LIST, ...).
inline Value envClass(const std::string &name) { return envValue(envName(name)); }
#ifdef RX2CPP_HOST_API
// .MUTABLEBUFFER in compiled library code. A buffer built and read by compiled code (json.cls: one APPEND per token)
// stays native: APPEND of plain strings, STRING, MAKESTRING and LENGTH run here without crossing to the interpreter.
// Any other message, or handing the buffer to the interpreter, creates the interpreter's own MutableBuffer with the
// same content; from then on this object forwards everything to it, so there is one object with one identity.
struct NativeMutableBuffer final : NativeRefBase, std::enable_shared_from_this<NativeMutableBuffer> {
    std::string data;
    std::optional<Value> real;   // the interpreter MutableBuffer, once created
    explicit NativeMutableBuffer(std::string initial) : data(std::move(initial)) {}
    Value &promote() {
        if (!real) {
            MessageResult made = envClass("MUTABLEBUFFER").object->sendMessage("NEW", {Value::string(data)});
            if (!made || !made->isObject()) throw std::runtime_error(".MutableBuffer~new returned no object");
            real = *made;
            std::string().swap(data);
        }
        return *real;
    }
    void *materialize() override {
        auto *env = rx::envOf(promote().object.get());
        if (!env) throw std::runtime_error("MutableBuffer is not an interpreter object");
        return env->handle;
    }
    static bool plain(const std::vector<Value> &args) {
        for (const Value &a : args) if (a.isObject()) return false;
        return true;
    }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        if (!real) {
            if (rx::eqLit(selector, "APPEND") && !args.empty() && plain(args)) {
                for (const Value &a : args) data.append(a.bytes.data(), a.bytes.size());
                return Value::fromObject(shared_from_this());
            }
            if ((rx::eqLit(selector, "STRING") || rx::eqLit(selector, "MAKESTRING")) && args.empty()) return Value::string(data);
            if (rx::eqLit(selector, "LENGTH") && args.empty()) return Value::string(std::to_string(data.size()));
        }
        return promote().object->sendMessage(selector, args);
    }
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        return promote().object->sendBinary(selector, rhs);
    }
    Value sendUnary(const std::string &selector) override { return promote().object->sendUnary(selector); }
    std::string display() const override {
        if (!real) return data;
        MessageResult text = real->object->sendMessage("STRING", {});
        return text ? text->bytes.str() : std::string();
    }
};
// The .MUTABLEBUFFER class: NEW with plain-string arguments makes a NativeMutableBuffer; everything else is the
// interpreter's class (which is also what the interpreter receives for it).
struct NativeMutableBufferClass final : NativeRefBase {
    static Value interpreterClass() { return envClass("MUTABLEBUFFER"); }
    void *materialize() override {
        auto *env = rx::envOf(interpreterClass().object.get());
        if (!env) throw std::runtime_error(".MutableBuffer is not an interpreter class");
        return env->handle;
    }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        // NEW([string] [, buffersize]): the initial content; the size is only a capacity hint.
        if (rx::eqLit(selector, "NEW") && args.size() <= 2 && NativeMutableBuffer::plain(args)) {
            if (args.size() == 2) {
                const std::string_view n = args[1].bytes.view();
                if (n.empty() || n.find_first_not_of("0123456789") != std::string::npos)
                    return interpreterClass().object->sendMessage(selector, args);   // let the interpreter raise its error
            }
            auto buffer = std::make_shared<NativeMutableBuffer>(args.empty() ? std::string() : args[0].bytes.str());
            if (args.size() == 2) {
                const std::string_view n = args[1].bytes.view();
                buffer->data.reserve(n.size() > 8 ? std::size_t(1) << 26 : std::min<std::size_t>(std::stoull(std::string(n)), std::size_t(1) << 26));
            }
            return Value::fromObject(buffer);
        }
        return interpreterClass().object->sendMessage(selector, args);
    }
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        return interpreterClass().object->sendBinary(selector, rhs);
    }
    std::string display() const override { return "The MutableBuffer class"; }
};
inline Value mutableBufferClass() {
    static thread_local const Value c = Value::fromObject(std::make_shared<NativeMutableBufferClass>());
    return c;
}
// .ARRAY in compiled library code (single dimension). Native while it stays in compiled code: [] []= AT PUT APPEND
// ITEMS SIZE FIRST LAST FIRSTITEM LASTITEM ISEMPTY HASINDEX REMOVE MAKEARRAY ALLITEMS ALLINDEXES ISA CLASS and the
// identity comparisons. Any other message, an index that is not a plain positive whole number, or leaving compiled
// code creates the interpreter's own Array with the same slots and size; from then on this object forwards to it.
// SIZE follows the interpreter: the larger of the NEW size and the highest index used; APPEND uses last item + 1.
struct NativeArrayClass;
inline Value nativeArrayClass();
struct NativeArray final : NativeRefBase, ItemSnapshot, std::enable_shared_from_this<NativeArray> {
    std::vector<std::optional<Value>> slots;   // slots.size() is the Array's SIZE
    std::size_t count = 0;                      // ITEMS
    std::optional<Value> real;
    static constexpr std::size_t maxSlots = std::size_t(1) << 20;
    bool sized = true;                          // .array~new gives no dimension yet (DIMENSION 0); NEW(n) and OF give 1
    explicit NativeArray(std::size_t size = 0, bool withSize = true) : slots(size), sized(withSize) {}
    bool gcFollowed() const override { return true; }
    void gcValues(const std::function<void(const Value &)> &f) const override {
        for (const auto &v : slots) if (v) f(*v);
        if (real) f(*real);
    }
    void gcClear() override {
        std::vector<std::optional<Value>> gone; gone.swap(slots); count = 0;
        std::optional<Value> r; r.swap(real);
    }
    // A positive whole number written plainly (blanks around allowed); anything else is left to the interpreter.
    static bool index(const Value &v, std::size_t &out) {
        if (v.isObject()) return false;
        // its numeric form when it is a plain whole number written in at most 9 characters (a number made by arithmetic
        // has no leading zeros: its characters are not needed)
        const std::uint32_t m = numMeta(v);
        if (m & NumCache::integer) {
            const std::int64_t c = v.bytes.numCache().coef.load(std::memory_order_relaxed);
            if (c <= 0) return false;
            if ((m & NumCache::pending) || v.bytes.size() <= 9) { out = static_cast<std::size_t>(c); return true; }
        }
        const std::string_view s = v.bytes.view();
        std::size_t a = s.find_first_not_of(' '), b = s.find_last_not_of(' ');
        if (a == std::string::npos || b - a + 1 > 9) return false;
        std::size_t n = 0;
        for (std::size_t i = a; i <= b; ++i) {
            if (s[i] < '0' || s[i] > '9') return false;
            n = n * 10 + static_cast<std::size_t>(s[i] - '0');
        }
        if (n == 0) return false;
        out = n;
        return true;
    }
    static bool omitted(const Value &v) {
        auto *e = rx::envOf(v.object.get());
        return e && e->handle == nullptr;
    }
    std::size_t lastIndex() const {
        for (std::size_t i = slots.size(); i > 0; --i) if (slots[i - 1]) return i;
        return 0;
    }
    // [] / []= with a plain index, as sendMessage answers them (rx::indexValue / indexAssign)
    bool indexAt(const Value &ix, const Value *&slot) override {
        std::size_t i = 0;
        if (real || !index(ix, i)) return false;
        slot = i <= slots.size() && slots[i - 1] ? &*slots[i - 1] : nullptr;
        return true;
    }
    bool indexPut(Value &v, const Value &ix) override {
        std::size_t i = 0;
        if (real || omitted(v) || !index(ix, i)) return false;
        if (i > slots.size()) {
            if (i > maxSlots) return false;
            slots.resize(i);
        }
        if (!slots[i - 1]) ++count;
        slots[i - 1] = std::move(v);
        return true;
    }
    bool place(std::size_t i, const Value &v) {      // false: too sparse to keep natively
        if (i > slots.size()) {
            if (i > maxSlots) return false;
            slots.resize(i);
        }
        if (!slots[i - 1]) ++count;
        slots[i - 1] = v;
        return true;
    }
    Value &promote() {
        if (!real) {
            std::vector<Value> values;
            std::vector<bool> holes;
            values.reserve(slots.size());
            for (const auto &s : slots) { values.push_back(s ? *s : Value::string(std::string())); holes.push_back(!s); }
            std::vector<rxobj::Arg> in; EnvObject::convert(values, in);
            for (std::size_t i = 0; i < in.size(); ++i) if (holes[i]) in[i].omitted = true;
            if (slots.empty() && sized) {   // an empty array with a dimension: .array~new(0) (the API's has none)
                MessageResult made = envClass("ARRAY").object->sendMessage("NEW", {Value::string("0")});
                if (!made) throw std::runtime_error("cannot create an array");
                real = *made;
            }
            else real = Value::fromObject(std::make_shared<EnvObject>(rxobj::newArray(slots.size(), in)));
            std::vector<std::optional<Value>>().swap(slots);
            count = 0;
        }
        return *real;
    }
    void *materialize() override { return static_cast<EnvObject *>(promote().object.get())->handle; }
    std::optional<std::vector<Value>> snapshotItems() override {
        if (real) return std::nullopt;
        std::vector<Value> items;
        items.reserve(count);
        for (const auto &s : slots) if (s) items.push_back(*s);
        return items;
    }
    Value self() { return Value::fromObject(shared_from_this()); }
    static Value number(std::size_t n) { return Value::string(std::to_string(n)); }
    Value newArrayOf(std::vector<Value> items) {
        auto a = std::make_shared<NativeArray>(items.size());
        for (std::size_t i = 0; i < items.size(); ++i) a->slots[i] = std::move(items[i]);
        a->count = items.size();
        return Value::fromObject(a);
    }
    MessageResult forward(const std::string &selector, const std::vector<Value> &args) {
        return promote().object->sendMessage(selector, args);
    }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override;
    bool answer(const std::string &selector, const std::vector<Value> &args, MessageResult &result);
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        if (!real && (rx::eqLit(selector, "==") || rx::eqLit(selector, "=") || rx::eqLit(selector, "\\==") || rx::eqLit(selector, "\\=") || rx::eqLit(selector, "<>") || rx::eqLit(selector, "><"))) {
            const bool same = rhs.isObject() && rhs.object.get() == this;
            const bool positive = rx::eqLit(selector, "==") || rx::eqLit(selector, "=");
            return Value::string(same == positive ? "1" : "0");
        }
        return promote().object->sendBinary(selector, rhs);
    }
    Value sendUnary(const std::string &selector) override { return promote().object->sendUnary(selector); }
    std::string display() const override {
        MessageResult text = const_cast<NativeArray *>(this)->forward("STRING", {});
        return text ? text->bytes.str() : std::string();
    }
};
// Object~SEND(name, args...) / SENDWITH(name, array) to a native class object: the message itself, sent to the same
// object (its own methods: a native class has no override of SEND), as RexxObject::sendWith does: the name
// upper-cased, the array's items up to its last one (messageArgCount), holes omitted. A name that is not a plain
// string (a scope override) or an interpreter array is left to the interpreter.
inline bool nativeSendWith(const std::string &s, const std::vector<Value> &a, std::string &sel, std::vector<Value> &args) {
    if (a.empty() || a[0].isObject()) return false;
    if (rx::eqLit(s, "SEND")) args.assign(a.begin() + 1, a.end());
    else if (rx::eqLit(s, "SENDWITH") && a.size() == 2 && a[1].isObject()) {
        auto *arr = dynamic_cast<NativeArray *>(a[1].object.get());
        if (!arr || arr->real) return false;
        std::size_t last = arr->slots.size();
        while (last > 0 && !arr->slots[last - 1]) --last;
        for (std::size_t i = 0; i < last; ++i) args.push_back(arr->slots[i] ? *arr->slots[i] : omittedArgument());
    }
    else return false;
    sel = a[0].bytes.str();
    for (char &c : sel) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    return true;
}
struct NativeArrayClass final : NativeRefBase {
    static Value interpreterClass() { return envClass("ARRAY"); }
    void *materialize() override { return static_cast<EnvObject *>(interpreterClass().object.get())->handle; }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        { std::string sel; std::vector<Value> sent; if (nativeSendWith(selector, args, sel, sent)) return sendMessage(sel, sent); }
        if (rx::eqLit(selector, "NEW")) {
            std::size_t n = 0;
            if (args.empty()) return Value::fromObject(std::make_shared<NativeArray>(0, false));
            if (args.size() == 1 && !args[0].isObject()) {
                const std::string_view s = args[0].bytes.view();
                const std::size_t a = s.find_first_not_of(' ');
                if (a != std::string::npos && s.substr(a, s.find_last_not_of(' ') - a + 1) == "0")
                    return Value::fromObject(std::make_shared<NativeArray>(0));
                if (NativeArray::index(args[0], n) && n <= NativeArray::maxSlots)
                    return Value::fromObject(std::make_shared<NativeArray>(n));
            }
        } else if (rx::eqLit(selector, "OF")) {
            auto a = std::make_shared<NativeArray>(args.size());
            for (std::size_t i = 0; i < args.size(); ++i) {
                if (NativeArray::omitted(args[i])) continue;
                a->slots[i] = args[i];
                ++a->count;
            }
            return Value::fromObject(a);
        }
        return interpreterClass().object->sendMessage(selector, args);
    }
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        return interpreterClass().object->sendBinary(selector, rhs);
    }
    std::string display() const override { return "The Array class"; }
};
// .STEM in compiled library code: NEW gives a native StemObject (it becomes an interpreter stem when it crosses, or on a
// message it does not answer itself); any other message, and the class as an argument, is the interpreter's Stem class.
// An object answered by STRING (rx::stringAnswerOrDefault, trunk r13624: stringAnswerOrNil) that converts as it is:
// an Array or a MutableBuffer (their primitiveMakeString: ArrayClass::toString, the buffer's data), the compiled ones
// and the interpreter's.
inline std::optional<Value> primitiveStringAnswer(const Value &answer) {
    const char *selector = nullptr;
    if (dynamic_cast<NativeArray *>(answer.object.get())) selector = "TOSTRING";
    else if (dynamic_cast<NativeMutableBuffer *>(answer.object.get())) selector = "STRING";
    else if (EnvObject *env = answer.object->asEnv()) {
        if (!env->handle) return std::nullopt;
        RexxThreadContext *t = rxobj::need();
        if (t->IsArray((RexxObjectPtr)env->handle)) selector = "TOSTRING";
        else if (t->IsMutableBuffer((RexxObjectPtr)env->handle)) selector = "STRING";
    }
    if (!selector) return std::nullopt;
    MessageResult m = answer.object->sendMessage(selector, {});
    if (m && !m->isObject()) return *m;
    return std::nullopt;
}
inline const bool primitiveStringAnswerInstalled = (primitiveStringAnswerHook() = &primitiveStringAnswer, true);
struct NativeStemClass final : NativeRefBase {
    static Value interpreterClass() { return envClass("STEM"); }
    void *materialize() override { return static_cast<EnvObject *>(interpreterClass().object.get())->handle; }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        { std::string sel; std::vector<Value> sent; if (nativeSendWith(selector, args, sel, sent)) return sendMessage(sel, sent); }
        if (rx::eqLit(selector, "NEW") && args.size() <= 1 && (args.empty() || !args[0].isObject()))
            return stemClass().object->sendMessage(selector, args);
        return interpreterClass().object->sendMessage(selector, args);
    }
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        return interpreterClass().object->sendBinary(selector, rhs);
    }
    std::string display() const override { return "The Stem class"; }
};
inline Value nativeStemClass() {
    static thread_local const Value c = Value::fromObject(std::make_shared<NativeStemClass>());
    return c;
}
inline Value nativeArrayClass() {
    static thread_local const Value c = Value::fromObject(std::make_shared<NativeArrayClass>());
    return c;
}
// .DIRECTORY in compiled library code. Native while it stays in compiled code: [] []= AT PUT HASINDEX ITEMS ISEMPTY ISA
// CLASS and the identity comparisons, with plain string indexes. Iteration order is the interpreter's hash order, which
// depends on insertion history: ALLINDEXES and ALLITEMS ask it of a scratch interpreter Directory given the same keys
// in the same order (the same history gives the same table; the values play no part), and answer native arrays of the
// native entries in that order. Anything else that shows order (MAKEARRAY, SUPPLIER, DO OVER, ...), REMOVE, any other
// message, or leaving compiled code creates the interpreter's Directory by replaying the first insertions in their
// original order and forwards to it from then on.
struct NativeDirectoryClass;
inline Value nativeDirectoryClass();
inline Value nativeStringTableClass();
struct NativeDirectory final : NativeRefBase, std::enable_shared_from_this<NativeDirectory> {
    // DIRECTORY, or STRINGTABLE (the same string-keyed collection, StringHashCollection, without SETMETHOD entries)
    const char *kind = "DIRECTORY";
    NativeDirectory() = default;
    explicit NativeDirectory(const char *k) : kind(k) {}
    Value classValue() const { return kind[0] == 'D' ? nativeDirectoryClass() : nativeStringTableClass(); }
    std::vector<std::string> order;                       // first-insertion order
    std::unordered_map<std::string, Value> entries;
    std::optional<Value> real;
    std::vector<std::size_t> hashOrder;                   // positions in order, in the interpreter's order (when asked)
    bool gcFollowed() const override { return true; }
    void gcValues(const std::function<void(const Value &)> &f) const override {
        for (const auto &kv : entries) f(kv.second);
        if (real) f(*real);
    }
    void gcClear() override {
        std::unordered_map<std::string, Value> gone; gone.swap(entries);
        order.clear(); hashOrder.clear();
        std::optional<Value> r; r.swap(real);
    }
    // The interpreter's ALLINDEXES order of these keys (no entry is ever removed while native: a new key is what makes
    // it stale).
    const std::vector<std::size_t> &interpreterOrder() {
        if (hashOrder.size() == order.size()) return hashOrder;
        MessageResult made = envClass(kind).object->sendMessage("NEW", {});
        auto *env = made && made->isObject() ? rx::envOf(made->object.get()) : nullptr;
        if (!env) throw std::runtime_error(".Directory~new is not an interpreter object");
        std::vector<rxobj::Arg> in(order.size());
        rxobj::directoryPutAll(env->handle, order, in, kind[0] == 'D');   // (empty strings: only the keys matter)
        std::unordered_map<std::string, std::size_t> position;
        for (std::size_t i = 0; i < order.size(); ++i) position.emplace(order[i], i);
        RexxThreadContext *t = rxobj::need();
        rxobj::LocalRefs temps(t);
        RexxObjectPtr indexes = temps(t->SendMessage0((RexxObjectPtr)env->handle, "ALLINDEXES"));
        if (indexes == NULLOBJECT || t->CheckCondition() || !t->IsArray(indexes)) throw std::runtime_error("Directory ALLINDEXES failed");
        const std::size_t count = t->ArrayItems((RexxArrayObject)indexes);
        std::vector<std::size_t> out;
        out.reserve(count);
        for (std::size_t i = 1; i <= count; ++i) {
            RexxStringObject s = t->ObjectToString(temps(t->ArrayAt((RexxArrayObject)indexes, i)));
            temps((RexxObjectPtr)s);
            auto it = position.find(std::string(t->StringData(s), t->StringLength(s)));
            if (it == position.end()) throw std::runtime_error("Directory ALLINDEXES: unknown index");
            out.push_back(it->second);
        }
        if (out.size() != order.size()) throw std::runtime_error("Directory ALLINDEXES: wrong count");
        hashOrder = std::move(out);
        return hashOrder;
    }
    static Value arrayOf(std::vector<Value> items) {
        auto a = std::make_shared<NativeArray>(items.size());
        for (std::size_t i = 0; i < items.size(); ++i) a->slots[i] = std::move(items[i]);
        a->count = items.size();
        return Value::fromObject(a);
    }
    Value &promote() {
        if (!real) {
            MessageResult made = envClass(kind).object->sendMessage("NEW", {});
            if (!made || !made->isObject()) throw std::runtime_error(".Directory~new returned no object");
            auto *env = rx::envOf(made->object.get());
            if (!env) throw std::runtime_error(".Directory~new is not an interpreter object");
            std::vector<Value> values;
            values.reserve(order.size());
            for (const auto &k : order) values.push_back(entries.at(k));
            std::vector<rxobj::Arg> in; EnvObject::convert(values, in);
            rxobj::directoryPutAll(env->handle, order, in, kind[0] == 'D');
            real = *made;
            std::vector<std::string>().swap(order);
            std::unordered_map<std::string, Value>().swap(entries);
        }
        return *real;
    }
    void *materialize() override { return static_cast<EnvObject *>(promote().object.get())->handle; }
    // Whether a Directory understands the selector itself (a method of Directory or an ancestor), asked once per
    // selector of an interpreter Directory kept for the purpose.
    static bool directoryMethod(const char *kind, const std::string &selector) {
        static std::mutex gate;
        static std::unordered_map<std::string, bool> known;   // kind:selector
        static std::unordered_map<std::string, Value> probes;
        std::lock_guard<std::mutex> g(gate);
        const std::string key = std::string(kind) + ':' + selector;
        auto it = known.find(key);
        if (it != known.end()) return it->second;
        auto p = probes.find(kind);
        if (p == probes.end()) {
            MessageResult made = envClass(kind).object->sendMessage("NEW", {});
            if (!made) return true;
            p = probes.emplace(kind, *made).first;
        }
        MessageResult has = p->second.object->sendMessage("HASMETHOD", {Value::string(selector)});
        const bool yes = !has || has->isObject() || has->bytes.str() != "0";
        known.emplace(key, yes);
        return yes;
    }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        if (real) return real->object->sendMessage(selector, args);
        const std::size_t n = args.size();
        const bool key0 = n >= 1 && !args[n == 2 ? 1 : 0].isObject();
        if ((rx::eqLit(selector, "[]") || rx::eqLit(selector, "AT")) && n == 1 && key0) {
            auto it = entries.find(args[0].bytes.str());
            return it == entries.end() ? nil() : it->second;
        }
        if ((rx::eqLit(selector, "[]=") || rx::eqLit(selector, "PUT")) && n == 2 && key0 && !NativeArray::omitted(args[0])) {
            const std::string k = args[1].bytes.str();
            auto it = entries.find(k);
            if (it == entries.end()) { order.push_back(k); entries.emplace(k, args[0]); }
            else it->second = args[0];
            return std::nullopt;
        }
        if (rx::eqLit(selector, "HASINDEX") && n == 1 && key0) return Value::string(entries.count(args[0].bytes.str()) ? "1" : "0");
        // DirectoryClass::unknown: a message that is no Directory method names an entry: NAME= sets it, NAME answers
        // it (.nil when absent). (d~w1 = x; d~w1)
        if (!selector.empty() && ((n == 0 && selector.back() != '=') || (n == 1 && selector.size() > 1 && selector.back() == '=' &&
                                  !NativeArray::omitted(args[0]))) && !directoryMethod(kind, selector)) {
            if (n == 0) {
                auto it = entries.find(selector);
                return it == entries.end() ? nil() : it->second;
            }
            const std::string k = selector.substr(0, selector.size() - 1);
            auto it = entries.find(k);
            if (it == entries.end()) { order.push_back(k); entries.emplace(k, args[0]); }
            else it->second = args[0];
            return std::nullopt;
        }
        if (rx::eqLit(selector, "ITEMS") && n == 0) return Value::string(std::to_string(entries.size()));
        if (rx::eqLit(selector, "ISEMPTY") && n == 0) return Value::string(entries.empty() ? "1" : "0");
        if ((rx::eqLit(selector, "ALLINDEXES") || rx::eqLit(selector, "ALLITEMS")) && n == 0) {
            const std::vector<std::size_t> &at = interpreterOrder();
            std::vector<Value> items;
            items.reserve(at.size());
            for (std::size_t i : at) items.push_back(rx::eqLit(selector, "ALLINDEXES") ? Value::string(order[i]) : entries.at(order[i]));
            return arrayOf(std::move(items));
        }
        if (rx::eqLit(selector, "CLASS") && n == 0) return classValue();
        if (rx::eqLit(selector, "ISA") && n == 1 && args[0].isObject()) {
            if (args[0].object.get() == classValue().object.get()) return Value::string("1");
            Value cls = envClass(kind);
            if (auto *e = rx::envOf(args[0].object.get()))
                if (e->handle == static_cast<EnvObject *>(cls.object.get())->handle) return Value::string("1");
            return cls.object->sendMessage("ISSUBCLASSOF", args);
        }
        // Collection's UNION (CoreClasses.orx, single_union): a copy of this collection, then each entry of the other's
        // supplier (its interpreter order) whose index the copy lacks, PUT in that order. With both collections native
        // the result is native: its insertion order is the copy's then the PUTs', which interpreterOrder replays.
        if (rx::eqLit(selector, "UNION") && n == 1 && args[0].isObject()) {
            if (auto *other = dynamic_cast<NativeDirectory *>(args[0].object.get()); other && !other->real) {
                auto made = std::make_shared<NativeDirectory>(kind);
                made->order = order; made->entries = entries; made->hashOrder = hashOrder;
                const std::vector<std::size_t> at = other->interpreterOrder();
                for (std::size_t i : at) {
                    const std::string &k = other->order[i];
                    if (!made->entries.count(k)) { made->order.push_back(k); made->entries.emplace(k, other->entries.at(k)); }
                }
                return Value::fromObject(made);
            }
        }
        return promote().object->sendMessage(selector, args);
    }
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        if (!real && (rx::eqLit(selector, "==") || rx::eqLit(selector, "=") || rx::eqLit(selector, "\\==") || rx::eqLit(selector, "\\=") || rx::eqLit(selector, "<>") || rx::eqLit(selector, "><"))) {
            const bool same = rhs.isObject() && rhs.object.get() == this;
            const bool positive = rx::eqLit(selector, "==") || rx::eqLit(selector, "=");
            return Value::string(same == positive ? "1" : "0");
        }
        return promote().object->sendBinary(selector, rhs);
    }
    Value sendUnary(const std::string &selector) override { return promote().object->sendUnary(selector); }
    std::string display() const override {
        MessageResult text = const_cast<NativeDirectory *>(this)->promote().object->sendMessage("STRING", {});
        return text ? text->bytes.str() : std::string();
    }
};
struct NativeDirectoryClass final : NativeRefBase {
    const char *kind;
    explicit NativeDirectoryClass(const char *k) : kind(k) {}
    void *materialize() override { return static_cast<EnvObject *>(envClass(kind).object.get())->handle; }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        { std::string sel; std::vector<Value> sent; if (nativeSendWith(selector, args, sel, sent)) return sendMessage(sel, sent); }
        // Only ~new without arguments: an initial size changes the interpreter's table layout (and order).
        if (rx::eqLit(selector, "NEW") && args.empty()) return Value::fromObject(std::make_shared<NativeDirectory>(kind));
        // MapCollection OF (CoreClasses.orx): a new collection, then for each argument, an array of exactly two items
        // (index, item), PUT(item, index). Native when every argument is a native array of two items whose index is a
        // string; anything else (and every error) is the interpreter's.
        if (rx::eqLit(selector, "OF")) {
            bool plain = true;
            for (const Value &a : args) {
                auto *pair = a.isObject() ? dynamic_cast<NativeArray *>(a.object.get()) : nullptr;
                if (!pair || pair->real || pair->count != 2 || pair->slots.size() < 2 || !pair->slots[0] || !pair->slots[1] ||
                    pair->slots[0]->isObject()) { plain = false; break; }
            }
            if (plain) {
                auto made = std::make_shared<NativeDirectory>(kind);
                for (const Value &a : args) {
                    auto *pair = static_cast<NativeArray *>(a.object.get());
                    made->sendMessage("PUT", {*pair->slots[1], *pair->slots[0]});
                }
                return Value::fromObject(made);
            }
        }
        return envClass(kind).object->sendMessage(selector, args);
    }
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        return envClass(kind).object->sendBinary(selector, rhs);
    }
    std::string display() const override { return kind[0] == 'D' ? "The Directory class" : "The StringTable class"; }
};
inline Value nativeDirectoryClass() {
    static thread_local const Value c = Value::fromObject(std::make_shared<NativeDirectoryClass>("DIRECTORY"));
    return c;
}
inline Value nativeStringTableClass() {
    static thread_local const Value c = Value::fromObject(std::make_shared<NativeDirectoryClass>("STRINGTABLE"));
    return c;
}
inline MessageResult NativeArray::sendMessage(const std::string &selector, const std::vector<Value> &args) {
    if (real) return real->object->sendMessage(selector, args);
    MessageResult out;
    if (answer(selector, args, out)) return out;
    return forward(selector, args);
}
// The messages answered natively (false: the interpreter's Array must answer it). The array part of an instance of a
// compiled .Array subclass (InstanceState::builtin) asks this too, so nothing here may answer with the array itself
// or its class: FILL, CLASS and ISA are the caller's to leave out.
inline bool NativeArray::answer(const std::string &selector, const std::vector<Value> &args, MessageResult &result) {
    std::size_t i = 0;
    const std::size_t n = args.size();
    switch (selector.empty() ? 0 : selector[0]) {
    case '[':
        if (rx::eqLit(selector, "[]") && n == 1 && index(args[0], i))
            { result = i <= slots.size() && slots[i - 1] ? *slots[i - 1] : nil(); return true; }
        if (rx::eqLit(selector, "[]=") && n == 2 && !omitted(args[0]) && index(args[1], i) && place(i, args[0])) { result = std::nullopt; return true; }
        break;
    case 'A':
        if (rx::eqLit(selector, "AT") && n == 1 && index(args[0], i))
            { result = i <= slots.size() && slots[i - 1] ? *slots[i - 1] : nil(); return true; }
        if (rx::eqLit(selector, "APPEND") && n == 1 && !omitted(args[0])) {
            const std::size_t at = lastIndex() + 1;
            if (place(at, args[0])) { result = number(at); return true; }
        }
        if (rx::eqLit(selector, "ALLITEMS") && n == 0) { result = newArrayOf(*snapshotItems()); return true; }
        if (rx::eqLit(selector, "ALLINDEXES") && n == 0) {
            std::vector<Value> ix;
            for (std::size_t k = 0; k < slots.size(); ++k) if (slots[k]) ix.push_back(number(k + 1));
            result = newArrayOf(std::move(ix));
            return true;
        }
        break;
    case 'C':
        if (rx::eqLit(selector, "CLASS") && n == 0) { result = nativeArrayClass(); return true; }
        break;
    case 'D':
        // ArrayClass::deleteRexx / deleteItem / closeGap: past the size, .nil and no change; otherwise the item there
        // (or .nil) is taken out and every later slot moves down one (the size one less)
        if (rx::eqLit(selector, "DELETE") && n == 1 && index(args[0], i)) {
            if (i > slots.size()) { result = nil(); return true; }
            std::optional<Value> out = std::move(slots[i - 1]);
            slots.erase(slots.begin() + static_cast<std::ptrdiff_t>(i - 1));
            if (out) --count;
            result = out ? std::move(*out) : nil();
            return true;
        }
        break;
    case 'F':
        // ArrayClass::fillRexx: every slot of the array's size, the receiver back
        if (rx::eqLit(selector, "FILL") && n == 1 && !omitted(args[0])) {
            for (auto &s : slots) s = args[0];
            count = slots.size();
            result = self();
            return true;
        }
        if (rx::eqLit(selector, "FIRST") && n == 0) {
            for (std::size_t k = 0; k < slots.size(); ++k) if (slots[k]) { result = number(k + 1); return true; }
            { result = nil(); return true; }
        }
        if (rx::eqLit(selector, "FIRSTITEM") && n == 0) {
            for (const auto &s : slots) if (s) { result = *s; return true; }
            { result = nil(); return true; }
        }
        break;
    case 'H':
        if (rx::eqLit(selector, "HASINDEX") && n == 1 && index(args[0], i))
            { result = Value::string(i <= slots.size() && slots[i - 1] ? "1" : "0"); return true; }
        break;
    case 'I':
        if (rx::eqLit(selector, "ITEMS") && n == 0) { result = number(count); return true; }
        if (rx::eqLit(selector, "ISEMPTY") && n == 0) { result = Value::string(count == 0 ? "1" : "0"); return true; }
        if (rx::eqLit(selector, "ISA") && n == 1 && args[0].isObject()) {
            if (dynamic_cast<NativeArrayClass *>(args[0].object.get())) { result = Value::string("1"); return true; }
            // An Array instance: isA(c) is c == .Array or .Array~isSubclassOf(c) (no promotion needed).
            Value cls = NativeArrayClass::interpreterClass();
            if (auto *e = rx::envOf(args[0].object.get()))
                if (e->handle == static_cast<EnvObject *>(cls.object.get())->handle) { result = Value::string("1"); return true; }
            result = cls.object->sendMessage("ISSUBCLASSOF", args);
            return true;
        }
        break;
    case 'L':
        if (rx::eqLit(selector, "LAST") && n == 0) { const std::size_t l = lastIndex(); result = l ? number(l) : nil(); return true; }
        if (rx::eqLit(selector, "LASTITEM") && n == 0) { const std::size_t l = lastIndex(); result = l ? *slots[l - 1] : nil(); return true; }
        break;
    case 'M':
        if (rx::eqLit(selector, "MAKEARRAY") && n == 0) { result = newArrayOf(*snapshotItems()); return true; }
        break;
    case 'P':
        if (rx::eqLit(selector, "PUT") && n == 2 && !omitted(args[0]) && index(args[1], i) && place(i, args[0])) { result = std::nullopt; return true; }
        break;
    case 'R':
        if (rx::eqLit(selector, "REMOVE") && n == 1 && index(args[0], i)) {
            if (i > slots.size() || !slots[i - 1]) { result = nil(); return true; }
            Value out = std::move(*slots[i - 1]);
            slots[i - 1].reset();
            --count;
            result = std::move(out);
            return true;
        }
        break;
    case 'S':
        if (rx::eqLit(selector, "SIZE") && n == 0) { result = number(slots.size()); return true; }
        break;
    default: break;
    }
    return false;
}
#endif
#ifdef RX2CPP_HOST_API
// A CALL of an external program merges the program's public routines and classes into the calling activation's package
// (RexxActivation::callExternalRexx: mergeRequired). The helper that made the call got them (its package): they go on
// to the library package, as a package of them added to it (PackageClass::addPackage merges the same way: new names
// only). merged: how many the helper had already passed on. Answers whether there was anything new to pass on.
inline bool mergeExternalCall(RexxThreadContext *t, RexxRoutineObject helper, std::size_t &merged) {
    if (rxobj::libraryPackage() == NULLOBJECT) return false;
    rxobj::LocalRefs temps(t);
    RexxObjectPtr package = temps(t->SendMessage0((RexxObjectPtr)helper, "PACKAGE"));
    if (t->CheckCondition() || package == NULLOBJECT) { t->ClearCondition(); return true; }
    RexxObjectPtr routines = temps(t->SendMessage0(package, "IMPORTEDROUTINES"));
    RexxObjectPtr classes = temps(t->SendMessage0(package, "IMPORTEDCLASSES"));
    if (t->CheckCondition() || routines == NULLOBJECT || classes == NULLOBJECT) { t->ClearCondition(); return true; }
    auto items = [&](RexxObjectPtr o) {
        RexxObjectPtr n = temps(t->SendMessage0(o, "ITEMS"));
        wholenumber_t v = 0;
        if (n != NULLOBJECT) t->WholeNumber(n, &v);
        return static_cast<std::size_t>(v);
    };
    const std::size_t now = items(routines) + items(classes);
    if (now == merged) return false;
    merged = now;
    static thread_local RexxRoutineObject merge = NULLOBJECT;
    if (merge == NULLOBJECT) {
        const char *source =
            "use arg rx2cppLibrary, rx2cppRoutines, rx2cppClasses\n"
            "rx2cppMerged = .package~new('rx2cpp_external_call', .array~new)\n"
            "do rx2cppName over rx2cppRoutines~allIndexes; rx2cppMerged~addPublicRoutine(rx2cppName, rx2cppRoutines[rx2cppName]); end\n"
            "do rx2cppName over rx2cppClasses~allIndexes; rx2cppMerged~addPublicClass(rx2cppName, rx2cppClasses[rx2cppName]); end\n"
            "rx2cppLibrary~addPackage(rx2cppMerged)\n";
        merge = rxobj::internalRoutine(t, t->NewRoutine("rx2cpp_merge", source, std::strlen(source)));
        if (merge == NULLOBJECT) return true;
        rxobj::pinRef(t, (RexxObjectPtr)merge);
    }
    RexxArrayObject args = (RexxArrayObject)temps((RexxObjectPtr)t->ArrayOfThree(rxobj::libraryPackage(), routines, classes));
    temps(t->CallRoutine(merge, args));
    if (t->CheckCondition()) t->ClearCondition();
    return true;
}
// rxmath natively. A call of RxCalcPi / Sqrt / Exp / Log / Log10 / SinH / CosH / TanH / Power / Sin / Cos / Tan / Cotan /
// ArcSin / ArcCos / ArcTan that the interpreter would run in the rxmath library is computed here: rxmath.cpp's own code
// (NumericFormatter, TrigFormatter: the same libm calls, its pi as a long double literal in the same expressions), its
// argument conversions (NativeActivation: a number to double through strtod of its digits, as NumberString::doubleValue;
// the precision a positive whole number) and DoubleToObjectWithPrecision (NumberString::newInstanceFromDouble: "nan",
// "+infinity", "-infinity", else "%.*g" at min(16, precision) + 2 digits rounded to precision, shown with precision as
// its digits, always in SCIENTIFIC form: the native routine's frame is pushed before it is given its caller
// (newNativeActivation(activity), then accessCallerContext), so the global settings it creates numbers under are the
// defaults, whatever the caller's NUMERIC FORM). Precision omitted: the caller's NUMERIC DIGITS (GetContextDigits, which
// does ask the caller), at most 16.
// Resolution, checked at every call as RexxActivation::externalCall makes it, the routine found must be rxmath's own
// (rxmath loaded, its LibraryPackage::resolveRoutine): the library package's routine of that name (PackageClass::
// findRoutine: its own and imported ones; ::REQUIRES 'rxmath' LIBRARY merges rxmath's in), or with none there and no
// macro of that name first in the macrospace (RexxQueryMacro, RXMACRO_SEARCH_BEFORE), the native routine the
// interpreter would call (PackageManager::getLoadedRoutine: the loaded libraries' table, then the registered functions).
// Not followed: a function exit (RXOFNC / RXFNC) installed by the host that loaded the interpreter, which it asks only
// when the package has no routine of that name. Anything else goes to the interpreter as before: an object, an omitted number, a
// number given as "nan" / "+infinity" / "-infinity" or not a number, a precision that is not plain digits, a units
// option that is not D / R / G, too many arguments (its errors), a locale whose radix is not '.', an interpreter without
// those functions. Claude (Opus 5.5), 2026-11-06.
namespace rxmath_port {
enum Fn { Pi, Sqrt, Exp, Log, Log10, SinH, CosH, TanH, Power, Sin, Cos, Tan, Cotan, ArcSin, ArcCos, ArcTan, Count, None };
inline Fn fnOf(std::string_view n) {
    if (n.size() < 8 || n.compare(0, 6, "RXCALC") != 0) return None;
    static const char *names[Count] = {"PI", "SQRT", "EXP", "LOG", "LOG10", "SINH", "COSH", "TANH", "POWER", "SIN", "COS",
                                       "TAN", "COTAN", "ARCSIN", "ARCCOS", "ARCTAN"};
    const std::string_view rest = n.substr(6);
    for (int i = 0; i < Count; ++i) if (rest == names[i]) return static_cast<Fn>(i);
    return None;
}
inline const char *upperName(Fn f) {
    static const char *upper[Count] = {"RXCALCPI", "RXCALCSQRT", "RXCALCEXP", "RXCALCLOG", "RXCALCLOG10", "RXCALCSINH",
        "RXCALCCOSH", "RXCALCTANH", "RXCALCPOWER", "RXCALCSIN", "RXCALCCOS", "RXCALCTAN", "RXCALCCOTAN", "RXCALCARCSIN",
        "RXCALCARCCOS", "RXCALCARCTAN"};
    return upper[f];
}
// the interpreter functions the resolution check calls (exported by librexx; absent: rxmath stays in the interpreter)
struct Interp {
    using FindRoutine = void *(*)(void *package, void *name);   // PackageClass::findRoutine
    using LoadedRoutine = void *(*)(void *name);                // PackageManager::getLoadedRoutine (static)
    using GetLibrary = void *(*)(void *name);                   // PackageManager::getLibrary (static)
    using ResolveRoutine = void *(*)(void *library, void *name);   // LibraryPackage::resolveRoutine
    using QueryMacro = RexxReturnCode (*)(const char *, unsigned short *);   // RexxQueryMacro
    FindRoutine findRoutine = nullptr; LoadedRoutine loadedRoutine = nullptr; GetLibrary getLibrary = nullptr;
    ResolveRoutine resolveRoutine = nullptr; QueryMacro queryMacro = nullptr;
    bool usable = false;
    RexxObjectPtr libraryName = NULLOBJECT;   // "rxmath"
    RexxObjectPtr names[Count] = {};          // "RXCALCSIN", ... (upper case, as callNativeRoutine looks them up)
    void *routines[Count] = {};               // rxmath's routine objects, once found
    bool resolved = false;
    std::unordered_map<std::string, RexxObjectPtr> otherNames;   // other names called, as interpreter strings
    std::unordered_map<std::string, void *> declaredRoutines;      // a declared name's routine as first found
};
inline Interp &interp(RexxThreadContext *t) {
    static Interp i;
    static bool tried = false;
    if (tried) return i;
    tried = true;
    i.findRoutine = reinterpret_cast<Interp::FindRoutine>(dlsym(RTLD_DEFAULT, "_ZN12PackageClass11findRoutineEP10RexxString"));
    i.loadedRoutine = reinterpret_cast<Interp::LoadedRoutine>(dlsym(RTLD_DEFAULT, "_ZN14PackageManager16getLoadedRoutineEP10RexxString"));
    i.getLibrary = reinterpret_cast<Interp::GetLibrary>(dlsym(RTLD_DEFAULT, "_ZN14PackageManager10getLibraryEP10RexxString"));
    i.resolveRoutine = reinterpret_cast<Interp::ResolveRoutine>(dlsym(RTLD_DEFAULT, "_ZN14LibraryPackage14resolveRoutineEP10RexxString"));
    i.queryMacro = reinterpret_cast<Interp::QueryMacro>(dlsym(RTLD_DEFAULT, "RexxQueryMacro"));
    if (!i.findRoutine || !i.loadedRoutine || !i.getLibrary || !i.resolveRoutine || !i.queryMacro) return i;
    i.libraryName = rxobj::pinRef(t, (RexxObjectPtr)t->String("rxmath"));
    for (int k = 0; k < Count; ++k) i.names[k] = rxobj::pinRef(t, (RexxObjectPtr)t->String(upperName(static_cast<Fn>(k))));
    i.usable = i.libraryName != NULLOBJECT;
    return i;
}
// Which of rxmath's routines the interpreter would run for a call of this name now (None: not one of them). The name as
// called (upper case): an RxCalc name, or any other a package routine stands for, such as an alias declared ::ROUTINE
// rxf_atan EXTERNAL "LIBRARY rxmath RxCalcArcTan" (PackageManager::resolveRoutine gives the declaration rxmath's own
// routine object). (Under the kernel lock, as all compiled code runs: the caches need no other.)
inline Fn resolveRxmath(RexxThreadContext *t, std::string_view called) {
    Interp &i = interp(t);
    static const bool dbg = std::getenv("RX2CPP_RXMATH_DEBUG") != nullptr;
    auto no = [&](const char *why) { if (dbg) std::fprintf(stderr, "rxmath %.*s: %s\n", static_cast<int>(called.size()), called.data(), why); return None; };
    if (!i.usable) return no("unusable");
    if (rxobj::libraryPackage() == NULLOBJECT) return no("no package");
    if (!i.resolved) {
        void *library = i.getLibrary(reinterpret_cast<void *>(i.libraryName));
        if (!library) return no("no library");
        for (int k = 0; k < Count; ++k) i.routines[k] = i.resolveRoutine(library, reinterpret_cast<void *>(i.names[k]));
        i.resolved = true;
    }
    const Fn named = fnOf(called);
    void *name = nullptr;
    if (named != None) name = reinterpret_cast<void *>(i.names[named]);
    else {
        auto it = i.otherNames.find(std::string(called));
        if (it == i.otherNames.end()) {
            if (i.otherNames.size() > 4096) return no("too many names");
            it = i.otherNames.emplace(std::string(called), rxobj::pinRef(t, (RexxObjectPtr)t->String(std::string(called).c_str()))).first;
        }
        name = reinterpret_cast<void *>(it->second);
    }
    // step 2: a routine of the package, its own or imported (::REQUIRES 'rxmath' LIBRARY merges rxmath's routines in:
    // PackageClass::mergeLibrary), runs whatever it is
    if (void *found = i.findRoutine(reinterpret_cast<void *>(rxobj::libraryPackage()), name)) {
        for (int k = 0; k < Count; ++k) if (i.routines[k] && found == i.routines[k]) return static_cast<Fn>(k);
        return no("another package routine");
    }
    if (named == None) return no("not a package routine");
    // step 3: the macrospace first, then the libraries' table (rxmath's names only)
    unsigned short position = 0;
    if (i.queryMacro(upperName(named), &position) == 0 && position == RXMACRO_SEARCH_BEFORE) return no("macro");
    if (!i.routines[named] || i.loadedRoutine(name) != i.routines[named]) return no("another routine");
    return named;
}
// A routine the package declares ::ROUTINE name EXTERNAL "LIBRARY rxmath RxCalcX" (declared: that string, from the
// compiler): rxmath's RxCalcX, which the interpreter finds first (a routine of the package's own; it keeps the object
// its declaration made, restored from the library's image, so it is not rxmath's object itself: the string says which).
// The library must be rxmath by that name (the one this code is) and loaded; the routine must still be the one found the
// first time (none put in its place since).
inline Fn declaredRxmath(RexxThreadContext *t, std::string_view called, const char *declared) {
    Interp &i = interp(t);
    if (!i.usable || rxobj::libraryPackage() == NULLOBJECT) return None;
    std::vector<std::string> words;
    {
        std::string w;
        for (const char *c = declared; ; ++c) {
            if (*c == '\0' || *c == ' ' || *c == '\t') { if (!w.empty()) words.push_back(std::move(w)); w.clear(); if (*c == '\0') break; }
            else w += *c;
        }
    }
    if (words.size() < 2 || words.size() > 3 || words[1] != "rxmath") return None;
    std::string library = words[0];
    for (char &c : library) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    if (library != "LIBRARY") return None;
    std::string entry = words.size() == 3 ? words[2] : std::string(called);
    for (char &c : entry) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    const Fn f = fnOf(entry);
    if (f == None || !i.getLibrary(reinterpret_cast<void *>(i.libraryName))) return None;
    auto it = i.otherNames.find(std::string(called));
    if (it == i.otherNames.end()) {
        if (i.otherNames.size() > 4096) return None;
        it = i.otherNames.emplace(std::string(called), rxobj::pinRef(t, (RexxObjectPtr)t->String(std::string(called).c_str()))).first;
    }
    void *found = i.findRoutine(reinterpret_cast<void *>(rxobj::libraryPackage()), reinterpret_cast<void *>(it->second));
    if (!found) return None;
    auto seen = i.declaredRoutines.emplace(std::string(called), found).first;
    return seen->second == found ? f : None;
}
// NativeActivation's double argument: NumberString::doubleValue, strtod of the number's string value, which for a string
// is the string itself as written (RexxString::numberString keeps it): ' 4 ' is 4, '- 2' (a Rexx number) is 0, strtod
// stopping at the blank. nullopt: not a number here (the interpreter's: nan / infinity strings, its error).
inline std::optional<double> doubleArg(const Value &v) {
    RexxDecimal d; const char *err = nullptr;
    if (!tryParseRexxDecimal(v, d, err)) return std::nullopt;
    return std::strtod(v.bytes.str().c_str(), nullptr);
}
// OPTIONAL_positive_wholenumber_t, plain digits only (the value the interpreter converts them to); nullopt otherwise
inline std::optional<std::int64_t> precisionArg(const Value &v) {
    const std::string_view s = v.bytes.view();
    if (s.empty() || s.size() > 18 || s.find_first_not_of("0123456789") != std::string_view::npos) return std::nullopt;
    const std::int64_t n = std::stoll(std::string(s));
    if (n < 1) return std::nullopt;
    return n;
}
// DoubleToObjectWithPrecision
inline Value format(double x, std::int64_t precision) {
    if (std::isnan(x)) return Value::string("nan");
    if (x == +HUGE_VAL) return Value::string("+infinity");
    if (x == -HUGE_VAL) return Value::string("-infinity");
    char text[32];
    std::snprintf(text, sizeof(text), "%.*g", static_cast<int>(std::min<std::int64_t>(16, precision)) + 2, x);
    RexxDecimal d; const char *err = nullptr;
    if (!tryParseRexxDecimal(Value::string(text), d, err)) return Value::string(text);
    ActivationNumeric shown;
    shown.digits = static_cast<std::size_t>(precision);
    shown.fuzz = 0;
    shown.engineering = false;
    roundRexx(d, shown);
    return Value::string(formatRexxDecimal(d, shown));
}
constexpr long double pi = 3.14159265358979323846l;   // rxmath.cpp's pi
enum Trig { SINE = 0, TANGENT = 1, COTANGENT = 2, COSINE = 3, MAXTRIG = 3 };
enum Arc { ARCSINE = 0, ARCCOSINE = 1, ARCTANGENT = 2 };
enum Units { DEGREES, RADIANS, GRADES };
// TrigFormatter::evaluate
inline double evaluate(double angle, int function, Units units) {
    double nsi = 1., nco = 1., result = 0.;
    switch (units) {
    case DEGREES:
        nsi = (angle < 0.) ? -1. : 1.;
        angle = std::fmod(std::fabs(angle), 360.);
        if (angle <= 45.) angle = angle * pi / 180.;
        else if (angle < 135.) { angle = (90. - angle) * pi / 180.; function = MAXTRIG - function; nco = nsi; nsi = 1.; }
        else if (angle <= 225.) { angle = (180. - angle) * pi / 180.; nco = -1.; }
        else if (angle < 315.) { angle = (angle - 270.) * pi / 180.; function = MAXTRIG - function; nco = -nsi; nsi = 1.; }
        else angle = (angle - 360.) * pi / 180.;
        break;
    case GRADES:
        nsi = (angle < 0.) ? -1. : 1.;
        angle = std::fmod(std::fabs(angle), 400.);
        if (angle <= 50.) angle = angle * pi / 200.;
        else if (angle < 150.) { angle = (100. - angle) * pi / 200.; function = MAXTRIG - function; nco = nsi; nsi = 1.; }
        else if (angle <= 250.) { angle = (200. - angle) * pi / 200.; nco = -1.; }
        else if (angle < 350.) { angle = (angle - 300.) * pi / 200.; function = MAXTRIG - function; nco = -nsi; nsi = 1.; }
        else angle = (angle - 400.) * pi / 200.;
        break;
    case RADIANS: break;
    }
    switch (function) {
    case SINE: result = nsi * std::sin(angle); break;
    case COSINE: result = nco * std::cos(angle); break;
    case TANGENT: result = nsi * nco * std::tan(angle); break;
    case COTANGENT: result = nsi * nco / std::tan(angle); break;
    }
    return result;
}
// TrigFormatter::evaluateArc
inline double evaluateArc(double x, int function, Units units) {
    double angle = 0.;
    switch (function) {
    case ARCSINE: angle = std::asin(x); break;
    case ARCCOSINE: angle = std::acos(x); break;
    case ARCTANGENT: angle = std::atan(x); break;
    }
    if (units == DEGREES) angle = angle * 180. / pi;
    else if (units == GRADES) angle = angle * 200. / pi;
    return angle;
}
// The call, when every argument is one this code converts as the interpreter would; nullopt: the interpreter's.
inline std::optional<Value> call(Fn f, const std::vector<std::optional<Value>> &args, const ActivationNumeric &caller) {
    for (const auto &a : args) if (a && a->isObject()) return std::nullopt;
    if (*localeconv()->decimal_point != '.') return std::nullopt;
    const std::size_t maxArgs = f == Pi ? 1 : (f == Power || f >= Sin) ? 3 : 2;
    if (args.size() > maxArgs) return std::nullopt;
    const std::size_t numbers = f == Pi ? 0 : f == Power ? 2 : 1;
    double x[2] = {0., 0.};
    for (std::size_t k = 0; k < numbers; ++k) {
        if (k >= args.size() || !args[k]) return std::nullopt;
        auto v = doubleArg(*args[k]);
        if (!v) return std::nullopt;
        x[k] = *v;
    }
    std::int64_t precision = static_cast<std::int64_t>(caller.digits);   // GetContextDigits
    if (numbers < args.size() && args[numbers]) {
        auto p = precisionArg(*args[numbers]);
        if (!p) return std::nullopt;
        precision = *p;
    }
    if (precision > 16) precision = 16;   // MAX_PRECISION
    Units units = DEGREES;
    if (f >= Sin && args.size() > 2 && args[2]) {
        const std::string_view u = args[2]->bytes.view();
        const char c = u.empty() ? '\0' : u[0];
        if (c == 'D' || c == 'd') units = DEGREES;
        else if (c == 'R' || c == 'r') units = RADIANS;
        else if (c == 'G' || c == 'g') units = GRADES;
        else return std::nullopt;   // (the interpreter's error 88.916)
    }
    double r = 0.;
    switch (f) {
    case Pi: return format(static_cast<double>(pi), precision);
    case Sqrt: r = std::sqrt(x[0]); break;
    case Exp: r = std::exp(x[0]); break;
    case Log: r = x[0] < 0.0 ? std::nan("") : std::log(x[0]); break;
    case Log10: r = x[0] < 0.0 ? std::nan("") : std::log10(x[0]); break;
    case SinH: r = std::sinh(x[0]); break;
    case CosH: r = std::cosh(x[0]); break;
    case TanH: r = std::tanh(x[0]); break;
    case Power: r = std::pow(x[0], x[1]); break;
    case Sin: r = evaluate(x[0], SINE, units); break;
    case Cos: r = evaluate(x[0], COSINE, units); break;
    case Tan: r = evaluate(x[0], TANGENT, units); break;
    case Cotan: r = evaluate(x[0], COTANGENT, units); break;
    case ArcSin: r = (x[0] < -1.0 || x[0] > 1.0) ? std::nan("") : evaluateArc(x[0], ARCSINE, units); break;
    case ArcCos: r = (x[0] < -1.0 || x[0] > 1.0) ? std::nan("") : evaluateArc(x[0], ARCCOSINE, units); break;
    case ArcTan: r = evaluateArc(x[0], ARCTANGENT, units); break;
    default: return std::nullopt;
    }
    return format(r, precision);
}
}  // namespace rxmath_port
// CALL / function call of a routine only the interpreter can resolve (rexxutil SysXxx, external .rex routines), run in a
// small interpreter routine under the caller's NUMERIC settings. An argument that names a stem the callee filled
// (SysFileTree spec, 'files.', ...) is copied back into the caller's compiled variables, as the interpreter would leave it.
// dynamicName: CALL (expression), the routine name computed at run time (passed as one more argument).
// mergeImports false: the routine is one the package declares ::ROUTINE ... EXTERNAL "LIBRARY ...". The interpreter resolves
// it as a package routine and merges nothing after it (mergeRequired is CALL of an external program only), so the helper's
// imports are not looked at.
// failed: an error, in EnvObject::sendError (interpreterCall throws it, with nothing left to destroy).
inline MessageResult interpreterCallMade(Variables &vars, const std::string &name, const std::vector<std::optional<Value>> &args,
                                         const std::optional<Value> &dynamicName, bool mergeImports, const char *declared, bool &failed) {
    RexxThreadContext *t = rxobj::need();
    // rxmath, when the call would run it (a function call, which the library lane makes in the dynamic form, or CALL;
    // by an RxCalc name or a name declared for one). A name computed at run time is taken as written only when it is in
    // upper case already (the interpreter looks a package routine up in upper case, the call by the name as given).
    if (!dynamicName || !dynamicName->isObject()) {
        const std::string_view called = dynamicName ? dynamicName->bytes.view() : std::string_view(name);
        const bool plain = !called.empty() && called.size() <= 64 && called[0] != '(' &&
                           std::none_of(called.begin(), called.end(), [](char c) { return std::islower(static_cast<unsigned char>(c)) != 0; });
        if (plain) {
            const rxmath_port::Fn f = declared ? rxmath_port::declaredRxmath(t, called, declared) : rxmath_port::resolveRxmath(t, called);
            if (f != rxmath_port::None)
                if (auto r = rxmath_port::call(f, args, vars.numeric)) return MessageResult(std::move(*r));
        }
    }
    rxobj::LocalRefs temps(t);
    if (rxobj::bifStatsOn()) rxobj::bifStat("CALL " + name + (dynamicName && !dynamicName->isObject() ? " " + dynamicName->bytes.str() : std::string()));
    // The stem copy-back below is needed only when an argument may name a stem (a string ending in '.', or an object,
    // whose string value the helper reads); without one the helper is the call alone.
    bool stemArgs = false;
    auto mayNameStem = [](const Value &a) {
        if (a.isObject()) return true;
        if (a.bytes.numCache().meta.load(std::memory_order_acquire) & NumCache::pending) return false;   // a number: no '.' at the end
        const std::string &s = a.bytes.str();
        return !s.empty() && s.back() == '.';
    };
    for (const auto &a : args) if (a && mayNameStem(*a)) stemArgs = true;
    if (dynamicName && mayNameStem(*dynamicName)) stemArgs = true;   // (the routine name is an argument of the helper too)
    // A stem the caller has, named by an argument ('S.'): the callee works on it in place (SysStemSort, SysStemInsert,
    // SysFileTree into an existing stem, ...), as interpreted it would on the caller's own stem. The compiled stem is
    // bound to a stem object shared with the interpreter (stemArg, stemHandle) and passed to the helper, which makes it
    // its own variable of that name (USE ARG); no copy back for it after the call.
    std::vector<std::pair<std::string, void *>> sharedStems;
    if (stemArgs) {
        auto stemName = [](const std::string &s) {   // a plain stem name: a symbol, one period, at the end
            if (s.size() < 2 || s.back() != '.') return std::string();
            std::string u;
            for (std::size_t i = 0; i + 1 < s.size(); ++i) {
                const unsigned char c = static_cast<unsigned char>(s[i]);
                if (!(std::isalnum(c) || c == '_' || c == '!' || c == '?')) return std::string();
                u += static_cast<char>(std::toupper(c));
            }
            if (std::isdigit(static_cast<unsigned char>(u[0]))) return std::string();
            return u + '.';
        };
        for (const auto &a : args) {
            if (!a || a->isObject()) continue;
            const std::string name = stemName(a->bytes.str());
            if (name.empty()) continue;
            bool have = boundStem(vars, name) != nullptr || lookup(vars, name) != nullptr;
            if (!have) {
                const Variables &owner = variableOwner(vars, name);
                for (const auto &e : owner)
                    if (e.first.size() > name.size() && e.first.compare(0, name.size(), name) == 0) { have = true; break; }
            }
            if (!have) continue;
            bool seen = false;
            for (const auto &s : sharedStems) if (s.first == name) seen = true;
            if (seen) continue;
            Value obj = stemArg(vars, name);
            auto *so = dynamic_cast<StemObject *>(obj.object.get());
            if (!so) continue;
            sharedStems.emplace_back(name, EnvObject::stemHandle(*so));
        }
    }
    // One helper per call shape (NUMERIC settings, routine, which arguments are present, stem copy-back): looked up by
    // the shape, its source written only the first time.
    std::string key;
    key.reserve(name.size() + args.size() + 24);
    key += std::to_string(vars.numeric.digits); key += ','; key += std::to_string(vars.numeric.fuzz);
    key += vars.numeric.engineering ? 'E' : 'S'; key += stemArgs ? '.' : '-'; key += dynamicName ? '(' : ' ';
    key += sharedStems.empty() ? ' ' : 'U';
    for (const auto &a : args) key += a ? 'a' : '_';
    key += name;
    struct Helper { RexxRoutineObject routine; std::size_t merged; };
    static thread_local std::unordered_map<std::string, Helper> cache;
    auto it = cache.find(key);
    if (it == cache.end()) {
        std::string call = dynamicName ? "call (arg(" + std::to_string(args.size() + 1) + ")) " : "call " + name + " ";
        for (std::size_t i = 0; i < args.size(); ++i) {
            if (i) call += ",";
            if (args[i]) call += "arg(" + std::to_string(i + 1) + ")";
        }
        // End the clause explicitly: a trailing omitted argument leaves a final comma, which at the end of a line would
        // continue the clause into the next one (f(a,) has 2 arguments, the second omitted).
        call += ";";
        // shared stems: (name, stem) pairs after the arguments, each made the helper's variable of that name
        const std::string shared = sharedStems.empty() ? std::string() :
            "do rx2cppJ = " + std::to_string(args.size() + (dynamicName ? 1 : 0) + 1) +
            " to arg() by 2; interpret 'use arg' copies(',', rx2cppJ) arg(rx2cppJ); end\n";
        std::string source =
            "numeric digits " + std::to_string(vars.numeric.digits) + "; numeric fuzz " + std::to_string(vars.numeric.fuzz) +
            "; numeric form " + (vars.numeric.engineering ? "engineering" : "scientific") + "\n" + shared + call +
            "\nout = .array~new; if var('RESULT') then out[1] = result\n";
        if (stemArgs)
            source += "do i = 1 to " + std::to_string(args.size() + (dynamicName ? 1 : 0)) + "; if \\arg(i, 'E') then iterate; a = arg(i)\n"
                      "  if \\a~isA(.string) then iterate; if right(a, 1) \\== '.' | symbol(a) \\== 'VAR' then iterate\n"
                      "  interpret 'st =' a; if st~isA(.stem) then out~append(.array~of(translate(a), st))\n"
                      "end\n";
        source += "return out\n";
        RexxRoutineObject made = rxobj::packageRoutine(t, "rx2cpp_call", source);
        if (made == NULLOBJECT) throw std::runtime_error("cannot create interpreter call for " + name);
        rxobj::pinRef(t, (RexxObjectPtr)made);
        it = cache.emplace(key, Helper{made, 0}).first;
    }
    RexxRoutineObject routine = it->second.routine;
    const std::size_t base = args.size() + (dynamicName ? 1 : 0);
    RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(base + 2 * sharedStems.size()));
    for (std::size_t k = 0; k < sharedStems.size(); ++k) {
        t->ArrayPut(arr, temps((RexxObjectPtr)t->NewStringFromAsciiz(sharedStems[k].first.c_str())), base + 2 * k + 1);
        t->ArrayPut(arr, (RexxObjectPtr)sharedStems[k].second, base + 2 * k + 2);
    }
    std::vector<rxobj::Arg> conv;
    for (std::size_t i = 0; i < args.size(); ++i) {
        if (!args[i]) continue;
        conv.clear(); EnvObject::convert({*args[i]}, conv);
        RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
        t->ArrayPut(arr, o, i + 1);
    }
    if (dynamicName) {
        conv.clear(); EnvObject::convert({*dynamicName}, conv);
        t->ArrayPut(arr, conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size())), args.size() + 1);
    }
    RexxObjectPtr r = temps(t->CallRoutine(routine, arr));
    if (t->CheckCondition()) {
        std::string code, text;
        rxobj::takePending(t, code, text, "error in " + name);
        EnvObject::sendError().code = std::move(code); EnvObject::sendError().text = std::move(text);
        failed = true;
        return std::nullopt;
    }
    // The merge looks at the helper's imports after every call (five interpreter sends) until a call that ended normally
    // found nothing new: from then on that routine name, resolved the same way each time (a routine of the package or one
    // it imports, a library routine, or the same external program with the same public routines and classes), is not
    // looked at again. Kept per helper and routine name (a dynamic CALL's name is its value).
    if (mergeImports) {
        static thread_local std::unordered_set<std::string> settled;
        const std::string *settledKey = &key;
        std::string withName;
        if (dynamicName) { withName = key; withName += '\0'; withName += dynamicName->bytes.str(); settledKey = &withName; }
        if (settled.find(*settledKey) == settled.end() && !mergeExternalCall(t, routine, it->second.merged))
            settled.insert(*settledKey);
    }
    if (r == NULLOBJECT) return std::nullopt;
    RexxArrayObject out = (RexxArrayObject)r;
    auto text = [&](RexxObjectPtr o) { RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(o)); return std::string(t->StringData(so), t->StringLength(so)); };
    auto valueOf = [&](RexxObjectPtr o) -> Value {
        if (o == t->Nil()) return nil();
        if (rxobj::isPlainString(t, o)) return Value::string(text(o));
        return EnvObject::adopt((void *)rxobj::pinRef(t, o));
    };
    const std::size_t n = t->ArraySize(out);
    for (std::size_t i = 2; i <= n; ++i) {
        RexxArrayObject pair = (RexxArrayObject)temps(t->ArrayAt(out, i));
        const std::string stem = text(t->ArrayAt(pair, 1));
        RexxObjectPtr st = temps(t->ArrayAt(pair, 2));
        bool inPlace = false;
        for (const auto &s : sharedStems) if (s.first == stem) inPlace = true;
        if (inPlace) continue;   // (the caller's own stem object: already changed)
        resetStem(vars, stem);
        RexxArrayObject tails = (RexxArrayObject)temps(t->SendMessage0(st, "ALLINDEXES"));
        const std::size_t m = tails ? t->ArraySize(tails) : 0;
        for (std::size_t k = 1; k <= m; ++k) {
            RexxObjectPtr tail = temps(t->ArrayAt(tails, k));
            RexxObjectPtr v = temps(t->SendMessage1(st, "[]", tail));
            set(vars, stem + text(tail), valueOf(v));
        }
    }
    RexxObjectPtr res = temps(t->ArrayAt(out, 1));
    if (res == NULLOBJECT) return std::nullopt;
    return valueOf(res);
}
inline MessageResult interpreterCall(Variables &vars, const std::string &name, const std::vector<std::optional<Value>> &args,
                                     const std::optional<Value> &dynamicName = std::nullopt, bool mergeImports = true,
                                     const char *declared = nullptr) {
    {
        bool failed = false;
        MessageResult answer = interpreterCallMade(vars, name, args, dynamicName, mergeImports, declared, failed);
        if (!failed) return answer;
    }
    EnvObject::throwCallError();
}
// ADDRESS environment command: the interpreter that loaded this library runs the command with its own environment
// handlers (same shell, same output, same RC); RC is then set in the compiled method's variables.
// Not yet: ERROR / FAILURE conditions for a SIGNAL ON / CALL ON trap in the compiled method.
// ADDRESS environment command WITH ...: one redirection of the command (INPUT, OUTPUT, ERROR), evaluated by the compiled
// clause. kind: 0 not given, 'N' NORMAL, 'S' STEM (value: the stem, bound to a stem object the interpreter shares),
// 'T' STREAM (value: the stream name), 'U' USING (value: the object). mode: 0, 'R' REPLACE, 'A' APPEND (OUTPUT, ERROR).
struct CommandIo {
    char kind = 0;
    char mode = 0;
    Value value = Value::string(std::string());
};
// traced: the clause as TRACE shows it. A command that fails is traced here (RexxActivation::command: the clause, the
// command, RC), with the clause's own line, text and indentation; the helper then runs with TRACE OFF. Without it the
// interpreter traces the helper's clause.
inline void interpreterCommand(Variables &vars, const Value &environment, const Value &command, const CommandIo *io = nullptr,
                               const CommandTrace *traced = nullptr) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    if (rxobj::bifStatsOn()) rxobj::bifStat("ADDRESS " + environment.bytes.str());
    // ERROR / FAILURE: when the activation traps them, the helper does too (CALL ON: the command completes, RC is set,
    // and its condition comes back), so the interpreter decides which one a command raises (FAILURE untrapped: ERROR).
    const int mode = MethodTraps::commandConditionMode() & 7;
    // WITH: the helper's ADDRESS VALUE gives the environment that redirection for its one command (a Stem object USING
    // redirects as STEM does: rexxref ADDRESS), with the redirection objects as arguments 5 to 7.
    std::string with;
    if (io) {
        static const char *const names[3] = {" input", " output", " error"};
        for (int k = 0; k < 3; ++k) {
            if (!io[k].kind) continue;
            with += names[k];
            if (io[k].mode == 'R') with += " replace";
            else if (io[k].mode == 'A') with += " append";
            const std::string arg = "(arg(" + std::to_string(5 + k) + "))";
            switch (io[k].kind) {
            case 'N': with += " normal"; break;
            case 'T': with += " stream " + arg; break;
            default: with += " using " + arg; break;   // 'S' (the stem object) and 'U'
            }
        }
        if (!with.empty()) with = " with" + with;
    }
    // A command handler other than a shell (HOSTEMU's EXECIO ... STEM, a registered subcommand handler) reads and sets
    // the variables of the activation it runs in (RexxVariablePool), the helper's: the compiled variables go in first
    // (stems bound to stem objects the interpreter shares, the others by value) and the helper's come back after.
    // The shells (sh, bash, ..., PATH, the default) run a process and touch no variable: nothing is carried for them.
    std::string envName = environment.isObject() ? std::string("?") : environment.bytes.str();
    for (char &c : envName) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    static const char *const shells[] = {"", "SYSTEM", "COMMAND", "SH", "BASH", "BSH", "CSH", "KSH", "TCSH", "ZSH", "PATH", "CMD"};
    bool carry = true;
    for (const char *shell : shells) if (envName == shell) carry = false;
    std::vector<std::pair<std::string, Value>> carried;
    if (carry) {
        std::unordered_set<std::string> stems;
        forEachVariable(vars, [&](const std::string &n, const Value &v) {
            const std::size_t dot = n.find('.');
            if (dot == std::string::npos) carried.emplace_back(n, v);
            else stems.insert(n.substr(0, dot + 1));
        });
        vars.exposed.any([&](const char *e, std::size_t len) {
            const std::string n(e, len);
            if (!n.empty() && n.back() == '.') stems.insert(n);
            else if (const Value *v = lookup(vars, n)) carried.emplace_back(n, *v);
            return false;
        });
        for (const std::string &st : stems) carried.emplace_back(st, stemArg(vars, st));
    }
    static thread_local std::unordered_map<std::string, RexxRoutineObject> routines;
    RexxRoutineObject &routine = routines[std::to_string(mode) + (carry ? "v" : "-") + with];
    if (routine == NULLOBJECT) {
        // (the activation's TRACE setting: TRACE OFF keeps a failing command quiet, as interpreted)
        std::string source = "use arg rx2cppEnvironment, rx2cppCommand, rx2cppTrace, rx2cppContext\ntrace value rx2cppTrace\nrx2cppQueue = .array~new\n";
        if (mode & 1) source += "call on error name rx2cppQueued\n";
        if (mode & 2) source += "call on failure name rx2cppQueued\n";
        if (mode & 4) source += "call on any name rx2cppQueued\n";
        // (.RS through the caller-context routine: the helper's own, with no environment symbol to look up)
        if (carry)   // (a stem object assigned to a stem name: that variable is the shared stem)
            source += "do rx2cppI = 1 to arg(8)~items; call value arg(8)[rx2cppI], arg(9)[rx2cppI]; end; drop rx2cppI\n";
        source += "address value rx2cppEnvironment" + with + "\nrx2cppCommand\n";
        if (carry)
            source += "rx2cppVariables = .nil; if rx2cppContext == .nil then rx2cppVariables = .context~variables; "
                      "else rx2cppVariables = rx2cppContext~call~variables\n"
                      "if rx2cppContext == .nil then return .array~of(rc, rx2cppQueue, .context~rs, rx2cppVariables)\n"
                      "return .array~of(rc, rx2cppQueue, rx2cppContext~call~rs, rx2cppVariables)\n";
        source += "if rx2cppContext == .nil then return .array~of(rc, rx2cppQueue, .context~rs)\n"
                  "return .array~of(rc, rx2cppQueue, rx2cppContext~call~rs)\n"
                  "rx2cppQueued: if rx2cppQueue~append(condition('O')) > 0 then nop\nreturn\n";
        routine = rxobj::helperRoutine(t, t->NewRoutine("rx2cpp_address", source.c_str(), source.size()));
        if (routine == NULLOBJECT) throw std::runtime_error("cannot create interpreter ADDRESS helper");
        rxobj::pinRef(t, (RexxObjectPtr)routine);
    }
    std::vector<rxobj::Arg> conv;
    RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(carry ? 9 : with.empty() ? 4 : 7));
    if (carry) {
        RexxArrayObject names = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(carried.size()));
        RexxArrayObject values = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(carried.size()));
        std::size_t k = 0;
        for (const auto &nv : carried) {
            ++k;
            t->ArrayPut(names, temps((RexxObjectPtr)t->NewString(nv.first.data(), nv.first.size())), k);
            conv.clear(); EnvObject::convert({nv.second}, conv);   // (a stem: the interpreter's stem object it is bound to)
            RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
            t->ArrayPut(values, o, k);
        }
        t->ArrayPut(arr, (RexxObjectPtr)names, 8);
        t->ArrayPut(arr, (RexxObjectPtr)values, 9);
    }
    {
        RexxObjectPtr context = rxobj::callerContextRoutine(t);
        t->ArrayPut(arr, context != NULLOBJECT ? context : t->Nil(), 4);
    }
    if (!with.empty())
        for (int k = 0; k < 3; ++k) {
            if (io[k].kind != 'S' && io[k].kind != 'T' && io[k].kind != 'U') continue;
            conv.clear(); EnvObject::convert({io[k].value}, conv);   // (a stem: the interpreter's stem object it is bound to)
            RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
            t->ArrayPut(arr, o, 5 + k);
        }
    std::size_t index = 0;
    // TRACE: a command clause of compiled code is traced here (the helper's own clauses never are: its TRACE is O).
    // C, A and R trace it before it runs, with its value (RexxInstructionCommand::execute); E an ERROR, N, E and F a
    // FAILURE after it (RexxActivation::command), then its RC when it is a number other than 0 and the clause was traced.
    const char tracing = traceLetter();
    const bool traceHere = traced != nullptr;
    const Value trace = Value::string(traceHere ? std::string("O") : traceSetting());
    bool instructionTraced = false;
    if (traceHere && tracingCommands()) {   // (the clause: rx::traceCommand, before the command was evaluated)
        traceValueLine(command, traced->depth);
        instructionTraced = true;
    }
    for (const Value *v : {&environment, &command, &trace}) {
        conv.clear(); EnvObject::convert({*v}, conv);
        RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
        t->ArrayPut(arr, o, ++index);
    }
    RexxObjectPtr r = temps(t->CallRoutine(routine, arr));
    if (t->CheckCondition()) {
        std::string code, text;
        rxobj::takePending(t, code, text, "error in ADDRESS");
        SyntaxCondition raised(code, text, false);
        for (const std::string &a : rxobj::lastAdditional()) raised.substitutions.push_back(Value::string(a));
        raised.conditionObject = takeKeptCondition();
        throwRaised(raised);
    }
    if (r == NULLOBJECT || !t->IsArray(r)) throw std::runtime_error("ADDRESS helper returned no RC");
    RexxObjectPtr rc = temps(t->ArrayAt((RexxArrayObject)r, 1));
    if (rc == NULLOBJECT) throw std::runtime_error("ADDRESS helper returned no RC");
    RexxStringObject rs = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(rc));
    // (RC is whatever the handler answered: a string, or any object of a handler written in Rexx)
    if (rxobj::isPlainString(t, rc)) set(vars, "RC", Value::string(std::string(t->StringData(rs), t->StringLength(rs))));
    else set(vars, "RC", rc == t->Nil() ? nil() : EnvObject::adopt((void *)rxobj::pinRef(t, rc)));
    // .RS of this activation: the command's return status, as the helper saw it
    std::int64_t returnStatus = 0;
    if (RexxObjectPtr status = temps(t->ArrayAt((RexxArrayObject)r, 3))) {
        if (!t->ObjectToInt64(status, &returnStatus)) returnStatus = 0;
        else if (ActivationScope *a = ActivationScope::current()) a->returnStatus = static_cast<int>(returnStatus);
    }
    // (before the condition is raised)
    if (traceHere) {
        if ((returnStatus == 1 && tracing == 'E') || (returnStatus == -1 && (tracing == 'N' || tracing == 'E' || tracing == 'F'))) {
            traceClauseLine(*traced);
            traceValueLine(command, traced->depth);
            instructionTraced = true;
        }
        std::int64_t rcNumber = 0;
        if (instructionTraced && t->ObjectToInt64(rc, &rcNumber) && rcNumber != 0)
            traceValueLine(Value::string("RC(" + std::string(t->StringData(rs), t->StringLength(rs)) + ")"), traced->depth, "+++");
    }
    // the variables the handler left: set, dropped, new stems copied in (stems carried in were shared: already changed)
    if (carry) if (RexxObjectPtr left = temps(t->ArrayAt((RexxArrayObject)r, 4))) if (t->IsDirectory(left)) {
        RexxDirectoryObject dir = (RexxDirectoryObject)left;
        auto text = [&](RexxObjectPtr o) { RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(o)); return std::string(t->StringData(so), t->StringLength(so)); };
        auto valueOf = [&](RexxObjectPtr o) -> Value {
            if (o == t->Nil()) return nil();
            if (rxobj::isPlainString(t, o)) return Value::string(text(o));
            return EnvObject::adopt((void *)rxobj::pinRef(t, o));
        };
        std::unordered_set<std::string> present;
        RexxArrayObject names = (RexxArrayObject)temps(t->SendMessage0((RexxObjectPtr)dir, "ALLINDEXES"));
        const std::size_t m = names ? t->ArraySize(names) : 0;
        for (std::size_t k = 1; k <= m; ++k) {
            RexxObjectPtr nameObj = temps(t->ArrayAt(names, k));
            if (nameObj == NULLOBJECT) continue;
            const std::string n = text(nameObj);
            present.insert(n);
            if (n.compare(0, 6, "RX2CPP") == 0 || n == "RC") continue;   // (RC: the command's, set above)
            RexxObjectPtr v = temps(t->DirectoryAt(dir, n.c_str()));
            if (!n.empty() && n.back() == '.') {
                bool shared = false;
                for (const auto &nv : carried) if (nv.first == n) shared = true;
                if (shared || v == NULLOBJECT) continue;
                resetStem(vars, n);
                RexxArrayObject tails = (RexxArrayObject)temps(t->SendMessage0(v, "ALLINDEXES"));
                const std::size_t tn = tails ? t->ArraySize(tails) : 0;
                for (std::size_t j = 1; j <= tn; ++j) {
                    RexxObjectPtr tail = temps(t->ArrayAt(tails, j));
                    set(vars, n + text(tail), valueOf(temps(t->SendMessage1(v, "[]", tail))));
                }
            }
            else if (v != NULLOBJECT) set(vars, n, valueOf(v));
        }
        for (const auto &nv : carried)
            if (nv.first.back() != '.' && nv.first != "RC" && present.find(nv.first) == present.end()) drop(vars, nv.first);
    }
    // the command's condition, raised in this activation (SIGNAL ON: now; CALL ON: at the clause boundary)
    RexxObjectPtr queued = temps(t->ArrayAt((RexxArrayObject)r, 2));
    if (queued != NULLOBJECT && t->IsArray(queued)) {
        const std::size_t n = t->ArrayItems((RexxArrayObject)queued);
        for (std::size_t i = 1; i <= n; ++i) {
            RexxObjectPtr cond = temps(t->ArrayAt((RexxArrayObject)queued, i));
            if (cond == NULLOBJECT) continue;
            RexxObjectPtr nameObj = temps(t->DirectoryAt((RexxDirectoryObject)cond, "CONDITION"));
            const std::string conditionName = nameObj != NULLOBJECT && t->IsString(nameObj) ? t->ObjectToStringValue(nameObj) : std::string("ERROR");
            compiledTraceback(cond, nullptr);   // (POSITION and the like: the compiled clause's, not the helper's)
            auto object = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond));
            checkOptionSyntax(conditionName, object);   // (FAILURE first: an untrapped one came back as ERROR)
            const int use = [&] { ActivationScope *a = ActivationScope::current(); return a && a->traps ? a->traps->trapping(conditionName, a->traps->find(conditionName)) : -1; }();
            if (use >= 0 && !ActivationScope::current()->traps->callMode[use])
                object->sendMessage("PUT", {Value::string("SIGNAL"), Value::string("INSTRUCTION")});
            MethodTraps::deliver(conditionName, object);
        }
    }
}
// SAY in a native library: the line goes to the interpreter's .OUTPUT (~SAY), as interpreted SAY output does, so a
// redirected .OUTPUT (a Monitor on a stream, ...) receives it and the order with interpreted output is kept.
inline void hostSay(const std::string &line) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    RexxDirectoryObject local = (RexxDirectoryObject)temps((RexxObjectPtr)t->GetLocalEnvironment());
    RexxObjectPtr stream = local ? t->DirectoryAt(local, "OUTPUT") : NULLOBJECT;
    if (stream == NULLOBJECT || stream == t->Nil()) { std::fwrite(line.data(), 1, line.size(), stdout); std::fputc('\n', stdout); return; }
    temps(t->SendMessage1(stream, "SAY", temps((RexxObjectPtr)t->NewString(line.data(), line.size()))));
    if (t->CheckCondition()) {
        std::string code, text;
        rxobj::takePending(t, code, text, std::string("error in SAY"));
        SyntaxCondition raised(code, text, false);
        for (const std::string &a : rxobj::lastAdditional()) raised.substitutions.push_back(Value::string(a));
        raised.conditionObject = takeKeptCondition();
        throwRaised(raised);
    }
}
inline const bool hostSayInstalled = (sayHook() = &hostSay, true);
inline void promoteStem(StemObject &st) { (void)EnvObject::stemHandle(st); }
inline bool dropRemoteElement(ObjectDispatch &remote, const std::string &tail) {
    EnvObject *env = remote.asEnv();
    RexxThreadContext *t = rxobj::need();
    return env && env->handle && t->IsStem((RexxObjectPtr)env->handle) && EnvObject::dropStemElement(t, (RexxStemObject)env->handle, tail);
}
inline const bool stemDropInstalled = (StemObject::dropHook() = &dropRemoteElement, true);
inline const bool stemPromoteInstalled = (StemObject::promoteHook() = &promoteStem, true);
inline bool foreignStem(const Value &v) {
    auto *e = v.isObject() ? rx::envOf(v.object.get()) : nullptr;
    return e && rxobj::need()->IsStem((RexxObjectPtr)e->handle);
}
inline const bool foreignStemInstalled = (StemObject::foreignStemHook() = &foreignStem, true);
// Runs one small interpreter helper (source, arguments); a condition it raises is re-raised in the compiled code as is.
inline RexxObjectPtr interpreterHelper(RexxThreadContext *t, rxobj::LocalRefs &temps, RexxRoutineObject &routine,
                                       const char *name, const char *source, const std::vector<Value> &args) {
    if (routine == NULLOBJECT) {
        // (the collection helper is the compiled code's machinery, not its code: no security manager is asked for it)
        RexxRoutineObject made = t->NewRoutine(name, source, std::strlen(source));
        routine = std::strcmp(name, "rx2cpp_gc") == 0 ? rxobj::internalRoutine(t, made) : rxobj::helperRoutine(t, made);
        if (routine == NULLOBJECT) throw std::runtime_error(std::string("cannot create interpreter helper ") + name);
        rxobj::pinRef(t, (RexxObjectPtr)routine);
    }
    std::vector<rxobj::Arg> conv;
    RexxArrayObject arr = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size()));
    std::size_t index = 0;
    for (const Value &v : args) {
        conv.clear(); EnvObject::convert({v}, conv);
        RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
        t->ArrayPut(arr, o, ++index);
    }
    RexxObjectPtr r = temps(t->CallRoutine(routine, arr));
    if (t->CheckCondition()) {
        std::string code, text;
        rxobj::takePending(t, code, text, std::string("error in ") + name);
        SyntaxCondition raised(code, text, false);
        for (const std::string &a : rxobj::lastAdditional()) raised.substitutions.push_back(Value::string(a));
        raised.conditionObject = takeKeptCondition();
        throwRaised(raised);
    }
    return r;
}
// PARSE PULL / PULL (linein false): the interpreter's current external data queue, standard input when it is empty;
// PARSE LINEIN (linein true): standard input. As interpreted, read by the interpreter.
inline Value interpreterParseSource(bool linein) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    static thread_local RexxRoutineObject pull = NULLOBJECT, line = NULLOBJECT;
    RexxObjectPtr r = linein ? interpreterHelper(t, temps, line, "rx2cpp_linein", "parse linein rx2cppLine\nreturn rx2cppLine\n", {})
                             : interpreterHelper(t, temps, pull, "rx2cpp_pull", "parse pull rx2cppLine\nreturn rx2cppLine\n", {});
    if (r == NULLOBJECT) return Value::string(std::string());
    RexxStringObject rs = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(r));
    return Value::string(std::string(t->StringData(rs), t->StringLength(rs)));
}
// PUSH (lifo) / QUEUE: one line onto the interpreter's current external data queue.
inline void interpreterQueue(bool lifo, const Value &line) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    static thread_local RexxRoutineObject push = NULLOBJECT, queue = NULLOBJECT;
    if (lifo) interpreterHelper(t, temps, push, "rx2cpp_push", "push arg(1)\nreturn\n", {line});
    else interpreterHelper(t, temps, queue, "rx2cpp_queue", "queue arg(1)\nreturn\n", {line});
}
// CALL ON NOTREADY of a stream built-in of an INTERPRET string (interpretStateBif): raised in the string, whose clause
// boundary the handler runs at, and not queued for the compiled clause's.
inline std::vector<std::shared_ptr<EnvObject>> *&notReadyTaker() {
    static thread_local std::vector<std::shared_ptr<EnvObject>> *taker = nullptr;
    return taker;
}
// A message sent by a small interpreter routine (mode bits: 1 SIGNAL ON NOTREADY, 2 NOSTRING, 4 LOSTDIGITS, 8 CALL ON
// NOTREADY, 16 SIGNAL ON NOMETHOD). A condition the interpreter raises inside it lands in that Rexx activation, as interpreted it lands in the
// method's own activation; trapped there, it goes to the running compiled activation's trap (NotReadyCondition), or -
// CALL ON - the send completes and the condition is queued for the compiled activation's clause boundary.
inline std::optional<Value> trappedSend(const Value &target, const std::string &selector, const std::vector<Value> &args, int mode) {
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    static thread_local RexxRoutineObject helpers[32] = {};
    RexxArrayObject list = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size()));
    std::vector<rxobj::Arg> conv;
    for (std::size_t i = 0; i < args.size(); ++i) {
        const Value &v = args[i];
        if (v.isObject()) if (auto *e = rx::envOf(v.object.get())) if (e->handle == nullptr) continue;   // omitted
        conv.clear(); EnvObject::convert({v}, conv);
        t->ArrayPut(list, conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size())), i + 1);
    }
    const std::vector<Value> helperArgs{target, Value::string(selector), EnvObject::adopt((void *)rxobj::pinRef(t, (RexxObjectPtr)list))};
    static const char body[] = "rx2cppMsg = .message~new(rx2cppTarget, rx2cppMessage, 'A', rx2cppArgs)\nrx2cppMsg~send\n"
                               "if rx2cppMsg~hasResult then return .array~of(rx2cppMsg~result)\nreturn .array~new(0)\n"
                               "rx2cppCondition: return .array~of(.nil, condition('O'))\n";
    static const char queuedBody[] = "rx2cppMsg = .message~new(rx2cppTarget, rx2cppMessage, 'A', rx2cppArgs)\nrx2cppMsg~send\n"
                                     "rx2cppOut = .array~new(3); rx2cppOut[3] = rx2cppQueue\n"
                                     "if rx2cppMsg~hasResult then rx2cppOut[1] = rx2cppMsg~result\nreturn rx2cppOut\n"
                                     "rx2cppCondition: return .array~of(.nil, condition('O'))\n"
                                     "rx2cppQueued: if rx2cppQueue~append(condition('O')) > 0 then nop\nreturn\n";
    mode &= 31;
    std::string source = "use arg rx2cppTarget, rx2cppMessage, rx2cppArgs\n";
    if (mode & 8) source += "rx2cppQueue = .array~new\ncall on notready name rx2cppQueued\n";
    else if (mode & 1) source += "signal on notready name rx2cppCondition\n";
    if (mode & 2) source += "signal on nostring name rx2cppCondition\n";
    if (mode & 4) source += "signal on lostdigits name rx2cppCondition\n";
    if (mode & 16) source += "signal on nomethod name rx2cppCondition\n";
    source += (mode & 8) ? queuedBody : body;
    const std::string helperName = "rx2cpp_send_" + std::to_string(mode);
    RexxObjectPtr r = interpreterHelper(t, temps, helpers[mode], helperName.c_str(), source.c_str(), helperArgs);
    if (r == NULLOBJECT) return std::nullopt;
    RexxArrayObject out = (RexxArrayObject)r;
    if (t->ArraySize(out) >= 2) {
        RexxObjectPtr cond = temps(t->ArrayAt(out, 2));
        if (cond != NULLOBJECT && cond != t->Nil()) {
            RexxObjectPtr name = temps(t->DirectoryAt((RexxDirectoryObject)cond, "CONDITION"));
            std::string conditionName = name != NULLOBJECT && t->IsString(name) ? t->ObjectToStringValue(name) : std::string("NOTREADY");
            compiledTraceback(cond, nullptr);   // (POSITION and the like: the compiled clause's, not the helper's)
            auto object = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond));
            checkOptionSyntax(conditionName, object);
            throw NotReadyCondition(object, conditionName);
        }
    }
    if (t->ArraySize(out) >= 3) if (RexxObjectPtr queued = temps(t->ArrayAt(out, 3))) if (t->IsArray(queued)) {
        const std::size_t n = t->ArrayItems((RexxArrayObject)queued);
        for (std::size_t i = 1; i <= n; ++i)
            if (RexxObjectPtr cond = temps(t->ArrayAt((RexxArrayObject)queued, i)))
            {
                auto object = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond));
                if (notReadyTaker()) notReadyTaker()->push_back(std::move(object));
                else MethodTraps::deliver("NOTREADY", std::move(object));
            }
    }
    if (t->ArraySize(out) == 0) return std::nullopt;
    RexxObjectPtr res = temps(t->ArrayAt(out, 1));
    if (res == NULLOBJECT) return std::nullopt;
    if (rxobj::isPlainString(t, res)) {
        RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(res));
        return Value::string(std::string(t->StringData(so), t->StringLength(so)));
    }
    return EnvObject::adopt((void *)rxobj::pinRef(t, res));
}
// A built-in function with an object among its arguments while the running activation takes NOSTRING (a trap, a CATCH
// clause, ::OPTIONS NOSTRING SYNTAX): the interpreter's own built-in asks each argument for its string or number, in its
// order, in a small routine that traps the condition, which then goes to the compiled activation's trap as trappedSend's
// does. nullopt: NOSTRING is not taken here (the ordinary call, where it is ignored).
inline std::optional<Value> trappedBif(const Variables &vars, const std::string &name, const std::vector<std::optional<Value>> &args) {
    if (!(MethodTraps::interpreterConditionMode() & 2)) return std::nullopt;
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    std::string source = "numeric digits " + std::to_string(vars.numeric.digits) + "\nnumeric fuzz " + std::to_string(vars.numeric.fuzz) +
                         "\nnumeric form " + (vars.numeric.engineering ? "engineering" : "scientific") +
                         "\nsignal on nostring name rx2cppCondition\nreturn .array~of(" + name + "(";
    for (std::size_t i = 0; i < args.size(); ++i) {
        if (i) source += ',';
        if (args[i]) source += "arg(" + std::to_string(i + 1) + ")";
    }
    source += "))\nrx2cppCondition: return .array~of(.nil, condition('O'))\n";
    static thread_local std::unordered_map<std::string, RexxRoutineObject> routines;
    std::vector<Value> given;
    for (const auto &a : args) given.push_back(a ? *a : Value::string(std::string()));
    RexxObjectPtr r = interpreterHelper(t, temps, routines.try_emplace(source, (RexxRoutineObject)NULLOBJECT).first->second,
                                        "rx2cpp_bif", source.c_str(), given);
    if (r == NULLOBJECT) throw std::runtime_error("BIF " + name + ": no result");
    RexxArrayObject out = (RexxArrayObject)r;
    if (t->ArraySize(out) >= 2) if (RexxObjectPtr cond = temps(t->ArrayAt(out, 2))) {
        compiledTraceback(cond, nullptr);   // (POSITION and the like: the compiled clause's, not the helper's)
        auto object = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond));
        checkOptionSyntax("NOSTRING", object);
        throw NotReadyCondition(object, "NOSTRING");
    }
    RexxObjectPtr res = temps(t->ArrayAt(out, 1));
    if (res == NULLOBJECT || res == t->Nil()) return nil();
    if (rxobj::isPlainString(t, res)) {
        RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(res));
        return Value::string(std::string(t->StringData(so), t->StringLength(so)));
    }
    return EnvObject::adopt((void *)rxobj::pinRef(t, res));
}
// DO ... OVER's arrays (rx::OverItems): item i of an Array (not of an instance of a subclass, which is asked for its
// array as any other object is). 0: not an array; -1: no item from i on; 1: the item; 2: a hole (.nil).
inline int overElement(const Value &v, std::size_t i, Value &out) {
    if (auto *own = dynamic_cast<NativeArray *>(v.object.get()); own && !own->real) {
        std::size_t last = own->slots.size();
        while (last > 0 && !own->slots[last - 1]) --last;
        if (i > last) return -1;
        out = own->slots[i - 1] ? *own->slots[i - 1] : nil();
        return own->slots[i - 1] ? 1 : 2;
    }
    void *h = nullptr;
    if (auto *e = rx::envOf(v.object.get())) h = e->handle;
    else if (auto *n = dynamic_cast<NativeArray *>(v.object.get())) h = n->materialize();
    if (!h) return 0;
    RexxThreadContext *t = rxobj::need();
    if (!t->IsArray((RexxObjectPtr)h)) return 0;
    RexxArrayObject a = (RexxArrayObject)h;
    std::size_t last = t->ArraySize(a);
    RexxObjectPtr item = NULLOBJECT;
    if (i <= last && (item = t->ArrayAt(a, i)) == NULLOBJECT)
        while (last > i && t->ArrayAt(a, last) == NULLOBJECT) --last;
    if (i > last || (i == last && item == NULLOBJECT)) return -1;
    if (item == NULLOBJECT) { out = nil(); return 2; }
    if (rxobj::isPlainString(t, item)) {
        RexxStringObject so = (RexxStringObject)t->ObjectToString(item);
        out = Value::string(std::string(t->StringData(so), t->StringLength(so)));
        if ((RexxObjectPtr)so != item) t->ReleaseLocalReference((RexxObjectPtr)so);
    }
    else if (item == t->Nil()) out = nil();
    else out = EnvObject::adopt((void *)rxobj::pinRef(t, item));
    t->ReleaseLocalReference(item);
    return 1;
}
inline const bool overElementInstalled = (overElementHook() = &overElement, true);
inline const bool loopSupplierInstalled = (loopSupplierHook() = [](const Value &v) {
    const Value is = messageValue(v, "ISA", {envClass("SUPPLIER")}, false);
    return !is.isObject() && is.bytes == "1";
}, true);
// One stream method of a stream BIF: through trappedSend always (NOTREADY must not reach an interpreted caller).
inline Value streamSend(const Value &stream, const std::string &selector, const std::vector<Value> &args) {
    auto r = trappedSend(stream, selector, args, MethodTraps::interpreterConditionMode());
    return r ? *r : Value::string(std::string());
}
// Message sends of compiled code to interpreter objects while the activation traps interpreter-raised conditions.
inline std::optional<std::optional<Value>> trappedEnvSend(void *handle, const std::string &selector, const std::vector<Value> &args) {
    const int mode = MethodTraps::interpreterConditionMode();
    if (threadState().askingString && (rx::eqLit(selector, "MAKESTRING") || rx::eqLit(selector, "MAKEARRAY"))) return std::nullopt;
    if ((mode & 15) == 0) return std::nullopt;   // (NOMETHOD alone needs no helper: raiseNoMethod, after the send)
    RexxThreadContext *t = rxobj::need();
    const Value target = EnvObject::adopt((void *)rxobj::pinRef(t, (RexxObjectPtr)handle));
    return std::optional<std::optional<Value>>(trappedSend(target, selector, args, mode));
}
inline const bool trappedSendInstalled = (trappedSendHook() = &trappedEnvSend, true);
// A message nobody understands (RexxObject::processUnknown, reportNomethod): NOMETHOD, when the activation that sent it
// traps it (a method that ended with FORWARD is not there any more: its caller), else error 97.1; 97.2 and the like for a
// private or package method. The interpreter, asked by a native activation, made the error; when it is this message's own
// (not one of a method that ran: the object has none of that name) the interpreter makes the condition object too, for
// the same message, looked for from .Object on so that nothing can run.
inline void raiseNoMethod(void *handle, const std::string &selector, const std::vector<Value> &args, const std::string &code) {
    if (threadState().askingString && (rx::eqLit(selector, "MAKESTRING") || rx::eqLit(selector, "MAKEARRAY"))) return;
    ActivationScope *a = ActivationScope::current();
    while (a && a->forwarding) a = a->directCall ? a->saved : nullptr;
    if (!a || !a->traps) return;
    MethodTraps &m = *a->traps;
    if (m.trapping("NOMETHOD", MethodTraps::NOMETHOD) < 0 && !m.catchesKind("NOMETHOD")) return;
    const bool super = selector.compare(0, 12, "RX2CPP_SUPER") == 0;
    const std::vector<std::string> &told = rxobj::lastAdditional();
    if (told.size() < 2) return;
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    std::string name = selector;
    // sent by the program with SENDWITH or SEND of the object, or with SEND of a message object: that method is in the
    // traceback (a FORWARD's SENDWITH is not)
    const char *sender = nullptr;
    if (super || rx::eqLit(selector, "SENDWITH") || rx::eqLit(selector, "SEND")) {
        const bool forwarded = threadState().frames && threadState().frames->forwards;
        static thread_local RexxClassObject messageClass = NULLOBJECT;
        if (messageClass == NULLOBJECT) messageClass = (RexxClassObject)rxobj::pinRef(t, (RexxObjectPtr)t->FindClass("MESSAGE"));
        if (!super && t->IsInstanceOf((RexxObjectPtr)handle, messageClass)) {
            RexxObjectPtr target = args.empty() ? temps(t->SendMessage0((RexxObjectPtr)handle, "TARGET")) : NULLOBJECT;
            RexxObjectPtr message = temps(t->SendMessage0((RexxObjectPtr)handle, "MESSAGENAME"));
            if (t->CheckCondition()) t->ClearCondition();
            if (target == NULLOBJECT || message == NULLOBJECT) return;
            handle = (void *)target;
            name = t->ObjectToStringValue(message);
            sender = "Message";
        }
        else {
            if (!args.empty()) name = args[0].isObject() ? told[1] : args[0].bytes.str();   // (an array: the name and a scope)
            if (!super && !forwarded) sender = "Object";
        }
    }
    for (char &c : name) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
    if (told[1] != name) return;
    const bool scoped = !args.empty() && args[0].isObject();
    if (code == "97.1" && !super && !scoped && t->HasMethod((RexxObjectPtr)handle, name.c_str())) return;
    static thread_local RexxRoutineObject helper = NULLOBJECT;
    static const char source[] = "use arg rx2cppTarget, rx2cppMessage, rx2cppUnknown\nsignal on nomethod name rx2cppMissing\n"
                                 "if rx2cppUnknown then rx2cppMessage = .array~of(rx2cppMessage, .object)\n"
                                 ".message~new(rx2cppTarget, rx2cppMessage)~send\nreturn .nil\nrx2cppMissing: return condition('O')\n";
    const std::shared_ptr<ObjectDispatch> error = takeKeptCondition();   // (kept: the helper's own errors must not replace it)
    RexxObjectPtr c = interpreterHelper(t, temps, helper, "rx2cpp_nomethod", source,
        {EnvObject::adopt((void *)rxobj::pinRef(t, (RexxObjectPtr)handle)), Value::string(name), Value::string(code == "97.1" ? "1" : "0")});
    if (c == NULLOBJECT || c == t->Nil()) {
        if (auto *e = rx::envOf(error.get())) rxobj::keptCondition() = (void *)rxobj::pinRef(t, (RexxObjectPtr)e->handle);
        return;
    }
    compiledTraceback(c, nullptr);
    if (sender) {
        RexxObjectPtr lines = temps(t->DirectoryAt((RexxDirectoryObject)c, "TRACEBACK"));
        const std::string line = "       *-* Compiled method \"" + selector + "\" with scope \"" + sender + "\".";
        if (lines != NULLOBJECT) temps(t->SendMessage2(lines, "INSERT", temps((RexxObjectPtr)t->NewString(line.data(), line.size())), t->Nil()));
        if (t->CheckCondition()) t->ClearCondition();
    }
    throw NotReadyCondition(std::make_shared<EnvObject>((void *)rxobj::pinRef(t, c)), "NOMETHOD");
}
inline const bool noMethodInstalled = (noMethodHook() = &raiseNoMethod, true);
// Memory pressure from compiled strings (rx::notePressure): the interpreter collects, as GC('F') does. Interpreted, the
// same churn would also have pushed the objects made just before it out of the interpreter's save stack (a push-through
// stack of the last 10 new objects, which the collector treats as live); a few throwaway objects do that first.
inline void interpreterCollect() {
    static const bool trace = std::getenv("RX2CPP_GC_TRACE") != nullptr;
    if (trace) std::fprintf(stderr, "rx2cpp: collect requested (%s)\n", rxobj::current ? "running" : "no context");
    if (!rxobj::current) return;
    RexxThreadContext *t = rxobj::current;
    rxobj::LocalRefs temps(t);
    static thread_local RexxRoutineObject gc = NULLOBJECT;
    (void)interpreterHelper(t, temps, gc, "rx2cpp_gc", "do 12; rx2cppJunk = .object~new; end\ncall gc 'F'\n", {});
}
inline const bool collectInstalled = (collectHook() = &interpreterCollect, true);
// INTERPRET in a compiled method or routine. The interpreter runs the string as a method of SELF (a routine where there is
// no SELF) created in the library's package, with this activation's arguments, its NUMERIC settings and a copy of every
// variable it can see (stems are shared: they become interpreter stems both sides use). Afterwards the variables come
// back (new, changed and DROPped ones) with the NUMERIC settings. A RETURN or EXIT in the string ends this activation:
// the answer is then the value to return (no value: rx::noResult()), otherwise nullopt.
inline std::atomic<unsigned long> &interpretCounter() { static std::atomic<unsigned long> n{0}; return n; }
// INTERPRET data must not contain labels (47.1, a translation error: nothing of the string runs). A label is a symbol
// followed by ':' where a clause starts (after ';', a line end that is not a continuation, or another label).
// (the clause at fault, first in the traceback at the INTERPRET's line; kept for good: an error's text, once per clause)
inline const ClauseInfo *interpretFaultClause(std::string_view src, std::size_t from, std::size_t line) {
    static std::mutex lock;
    using Table = std::array<ClauseInfo, 2>;   // (whose it is, then the clause)
    static std::map<std::pair<std::size_t, std::string>, Table> *known = new std::map<std::pair<std::size_t, std::string>, Table>;
    std::size_t to = from;
    char quote = 0;
    for (; to < src.size() && src[to] != '\n'; ++to) {
        if (quote) { if (src[to] == quote) quote = 0; }
        else if (src[to] == '\'' || src[to] == '"') quote = src[to];
        else if (src[to] == ';') { ++to; break; }
    }
    std::lock_guard<std::mutex> g(lock);
    auto it = known->try_emplace({line, std::string(src.substr(from, to - from))}).first;
    it->second = {ClauseInfo{0u, BodyCompile, "\0"}, ClauseInfo{static_cast<unsigned>(line), 0, it->first.second.c_str()}};
    return &it->second[1];
}
struct InterpretFault {   // (its frame: without indentation, the INTERPRET's clause keeps its own)
    ThreadState &t = threadState();
    int indent = t.traceIndent;
    CodeFrame frame;
    explicit InterpretFault(const ClauseInfo *clause) : frame(clause) { if (frame.up) frame.up->base = indent; t.traceIndent = 0; }
    ~InterpretFault() { t.traceIndent = indent; }
};
inline void interpretLabelCheck(std::string_view src, std::size_t line) {
    std::size_t clauseFrom = std::string_view::npos;   // (where the clause began: an IF, not what follows its THEN)
    auto symbolChar = [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == '.' || c == '_' || c == '!' || c == '?'; };
    bool clauseStart = true, continued = false;
    std::size_t i = 0, n = src.size();
    while (i < n) {
        const char c = src[i];
        if (c == ' ' || c == '\t' || c == '\r') { ++i; continue; }
        if (c == '\n') { if (!continued) { clauseStart = true; clauseFrom = std::string_view::npos; } continued = false; ++i; continue; }
        if (c == '/' && i + 1 < n && src[i + 1] == '*') {          // nested comments
            int depth = 0;
            while (i < n) {
                if (src[i] == '/' && i + 1 < n && src[i + 1] == '*') { ++depth; i += 2; }
                else if (src[i] == '*' && i + 1 < n && src[i + 1] == '/') { i += 2; if (--depth == 0) break; }
                else ++i;
            }
            continue;
        }
        if (c == '-' && i + 1 < n && src[i + 1] == '-') { while (i < n && src[i] != '\n') ++i; continue; }
        continued = false;
        if (c == ';') { clauseStart = true; clauseFrom = std::string_view::npos; ++i; continue; }
        if (clauseFrom == std::string_view::npos) clauseFrom = i;
        if (c == '\'' || c == '"') {
            ++i;
            while (i < n) { if (src[i] == c) { if (i + 1 < n && src[i + 1] == c) { i += 2; continue; } ++i; break; } ++i; }
            clauseStart = false;
            continue;
        }
        if (symbolChar(c)) {
            const std::size_t first = i;
            while (i < n && symbolChar(src[i])) ++i;
            if (clauseStart) {
                std::size_t k = i;
                while (k < n && (src[k] == ' ' || src[k] == '\t')) ++k;
                if (k < n && src[k] == ':' && !(k + 1 < n && src[k + 1] == ':')) {
                    std::string label(src.substr(first, i - first));
                    for (char &ch : label) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
                    const InterpretFault fault(interpretFaultClause(src, clauseFrom, line));
                    SyntaxCondition e("47.1", "INTERPRET data must not contain labels; found \"" + label + "\"", false);
                    e.substitutions.push_back(Value::string(label));
                    throw e;
                }
                std::string word(src.substr(first, i - first));
                for (char &ch : word) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
                // FORWARD is not allowed in INTERPRET data (99.923); the code runs here as a method, where it would be
                const bool assigns = k < n && (src[k] == '=' || src[k] == ':');
                if (word == "FORWARD" && !assigns) {
                    const InterpretFault fault(interpretFaultClause(src, clauseFrom, line));
                    throw SyntaxCondition("99.923", "INTERPRET data must not contain FORWARD", false);
                }
                // after THEN, ELSE and OTHERWISE a clause starts
                if (!assigns && (word == "THEN" || word == "ELSE" || word == "OTHERWISE")) continue;
            }
            else {
                std::string word(src.substr(first, i - first));
                for (char &ch : word) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
                if (word == "THEN" || word == "ELSE" || word == "OTHERWISE") { clauseStart = true; continue; }
            }
            clauseStart = false;
            continue;
        }
        if (c == ',') {   // a comma that ends the line continues the clause
            std::size_t k = i + 1;
            while (k < n && (src[k] == ' ' || src[k] == '\t' || src[k] == '\r')) ++k;
            continued = k >= n || src[k] == '\n';
        }
        clauseStart = false;
        ++i;
    }
}
// The variables an INTERPRET string can reach, read from its text: every symbol that can name a variable (a simple
// symbol, a stem, the stem and the tail symbols of a compound), whatever its place in the clause, so a keyword, a method
// name or a constant tail only adds a name. Nothing (std::nullopt: every variable goes) when the string can reach
// variables it does not name: a CALL, a SIGNAL (both may run a label of the method, which works on all the level's
// variables), an INTERPRET, DROP, EXPOSE, PROCEDURE, GUARD, .CONTEXT, a directive, a function call that is not a
// built-in function or is one the method has a label for, or one of VALUE, SYMBOL, VAR. (A built-in function comes
// before a ::ROUTINE of the same name, and the string has no labels of its own: interpretLabelCheck.) RC, SIGL and RESULT always go: commands, traps and the
// helper set them. Claude (Opus 5.5), 2026-12-11.
// rolled: src is a loop's text (InterpretLoop), whose INTERPRETs hand over what their strings name (interpretRoll).
inline std::optional<std::unordered_set<std::string>> interpretUsedSymbols(std::string_view src,
                                                                          const std::vector<std::pair<std::string, int>> *labels,
                                                                          bool rolled = false) {
    static const std::unordered_set<std::string> builtins = {
        "ABBREV", "ABS", "ADDRESS", "ARG", "B2X", "BEEP", "BITAND", "BITOR", "BITXOR", "C2D", "C2X", "CENTER", "CENTRE",
        "CHANGESTR", "CHARIN", "CHAROUT", "CHARS", "COMPARE", "CONDITION", "COPIES", "COUNTSTR", "D2C", "D2X", "DATATYPE",
        "DATE", "DELSTR", "DELWORD", "DIGITS", "DIRECTORY", "ENDLOCAL", "ERRORTEXT", "FILESPEC", "FORM", "FORMAT", "FUZZ",
        "INSERT", "LASTPOS", "LEFT", "LENGTH", "LINEIN", "LINEOUT", "LINES", "LOWER", "MAX", "MIN", "OVERLAY", "POS",
        "QUALIFY", "QUEUED", "RANDOM", "REVERSE", "RIGHT", "RXFUNCADD", "RXFUNCDROP", "RXFUNCQUERY", "RXQUEUE",
        "SETLOCAL", "SIGN", "SOURCELINE", "SPACE", "STREAM", "STRIP", "SUBSTR", "SUBWORD", "TIME", "TRACE", "TRANSLATE",
        "TRUNC", "UPPER", "USERID", "VERIFY", "WORD", "WORDINDEX", "WORDLENGTH", "WORDPOS", "WORDS", "X2B", "X2C", "X2D",
        "XRANGE"};
    static const std::unordered_set<std::string> reaching = {
        "CALL", "SIGNAL", "INTERPRET", "DROP", "EXPOSE", "PROCEDURE", "GUARD"};
    auto symbolChar = [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == '.' || c == '_' || c == '!' || c == '?'; };
    auto upper = [](std::string_view s) {
        std::string u(s);
        for (char &ch : u) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
        return u;
    };
    std::unordered_set<std::string> used = {"RC", "SIGL", "RESULT"};
    auto addSimple = [&](const std::string &s) {
        if (!s.empty() && !std::isdigit(static_cast<unsigned char>(s[0]))) used.insert(s);
    };
    std::size_t i = 0;
    const std::size_t n = src.size();
    bool message = false;   // the next symbol names a message (after ~ or ~~), not a variable or a function
    while (i < n) {
        const char c = src[i];
        if (c == ' ' || c == '\t' || c == '\r' || c == '\n') { ++i; continue; }
        if (c == '/' && i + 1 < n && src[i + 1] == '*') {          // nested comments
            int depth = 0;
            while (i < n) {
                if (src[i] == '/' && i + 1 < n && src[i + 1] == '*') { ++depth; i += 2; }
                else if (src[i] == '*' && i + 1 < n && src[i + 1] == '/') { i += 2; if (--depth == 0) break; }
                else ++i;
            }
            continue;
        }
        if (c == '-' && i + 1 < n && src[i + 1] == '-') { while (i < n && src[i] != '\n') ++i; continue; }
        if (c == '~') { message = true; ++i; continue; }
        const bool named = message;
        message = false;
        if (c == ':' && i + 1 < n && src[i + 1] == ':') return std::nullopt;   // a directive
        if (c == '\'' || c == '"') {
            ++i;
            while (i < n) { if (src[i] == c) { if (i + 1 < n && src[i + 1] == c) { i += 2; continue; } ++i; break; } ++i; }
            // a hex or binary string's suffix, then: a string followed by '(' is a function call by name
            if (i < n && (src[i] == 'x' || src[i] == 'X' || src[i] == 'b' || src[i] == 'B') && !(i + 1 < n && symbolChar(src[i + 1]))) ++i;
            else if (i < n && src[i] == '(' && !named) return std::nullopt;
            continue;
        }
        if (symbolChar(c)) {
            const std::size_t first = i;
            while (i < n && symbolChar(src[i])) ++i;
            const std::string word = upper(src.substr(first, i - first));
            if (named) continue;   // a message name (its arguments are read as they come)
            if (word[0] == '.') {   // an environment symbol or a number: .CONTEXT reaches the variables
                if (word == ".CONTEXT") return std::nullopt;
                continue;
            }
            if (std::isdigit(static_cast<unsigned char>(word[0]))) {   // a number (with an exponent's sign: 1E+5)
                if (i < n && (src[i] == '+' || src[i] == '-') && (word.back() == 'E') && i + 1 < n && std::isdigit(static_cast<unsigned char>(src[i + 1]))) {
                    ++i;
                    while (i < n && symbolChar(src[i])) ++i;
                }
                continue;
            }
            if (rolled && (word == "INTERPRET" || word == "RX2CPP_ROLL" || word.compare(0, 7, "RX2CPPL") == 0)) continue;
            if (word == "CALL") {   // (CALL of a built-in function: as its function call)
                std::size_t k = i;
                while (k < n && (src[k] == ' ' || src[k] == '\t')) ++k;
                const std::size_t from = k;
                while (k < n && symbolChar(src[k])) ++k;
                const std::string called = upper(src.substr(from, k - from));
                bool own = builtins.count(called) != 0 && !(k < n && src[k] == '(');
                if (own && labels) for (const auto &l : *labels) if (l.first == called) own = false;
                if (own) { i = k; continue; }
            }
            if (reaching.count(word)) return std::nullopt;
            if (i < n && src[i] == '(') {   // a function call
                if (!builtins.count(word)) return std::nullopt;
                if (labels) for (const auto &l : *labels) if (l.first == word) return std::nullopt;   // (a label of the method first)
                continue;
            }
            const std::size_t dot = word.find('.');
            if (dot == std::string::npos) { used.insert(word); continue; }
            used.insert(word.substr(0, dot + 1));   // the stem, then each tail symbol that can be a variable
            std::size_t from = dot + 1;
            while (from < word.size()) {
                std::size_t next = word.find('.', from);
                if (next == std::string::npos) next = word.size();
                addSimple(word.substr(from, next - from));
                from = next + 1;
            }
            continue;
        }
        ++i;
    }
    return used;
}
// The built-in functions that work on what their activation keeps: its stream table, its clock, its RANDOM seed. An
// INTERPRET shares them with the code around it, but the helper is an activation of its own (LINEIN in a string read line 1
// again at every INTERPRET, TIME('E') had no start, a seed was not known). So a string's calls of them go to compiled code's
// (RX2CPP_0_name, RX2CPP_1_name: interpretStateBif, on the level's state). Only the name is changed, by a prefix that
// compiledTraceback takes off again; 0: the first clock call of a clause of the string, which gets a new time stamp.
// Not changed: a message name, a label of the method (it comes first), a command (its text is shown by a trace of its
// failure), and the stream functions of a string that sets a trap (NOTREADY is for the string's own trap then: trapping).
// SOURCELINE is the program's, not the helper's, and so are .CONTEXT~NAME, ~PACKAGE and ~EXECUTABLE (InterpretSite):
// these become RX2CPP_1_CONTEXT('.context~name'), the text as written. Any other use of .CONTEXT is the helper's own context,
// which has the level's arguments, NUMERIC settings, line and variables. CONDITION() and .CONTEXT~CONDITION are the level's
// too (an INTERPRET shares its condition information), once the string has trapped none itself.
// Claude (Opus 5.6), 2026-12-26, 2026-12-28.
inline bool interpretStateName(std::string_view upper, bool trapping = false) {
    static const std::unordered_set<std::string_view> names = {"TIME", "DATE", "RANDOM", "SOURCELINE", "CONDITION"},
        streams = {"LINEIN", "LINEOUT", "LINES", "CHARIN", "CHAROUT", "CHARS", "STREAM"};
    return names.count(upper) != 0 || (!trapping && streams.count(upper) != 0);
}
inline std::optional<std::string> interpretStateCalls(std::string_view src, const std::vector<std::pair<std::string, int>> *labels, bool trapping = false) {
    static const std::unordered_set<std::string> keywords = {"CALL", "DO", "DROP", "ELSE", "EXIT", "IF", "INTERPRET", "ITERATE", "LEAVE", "LOOP",
        "NOP", "NUMERIC", "OPTIONS", "OTHERWISE", "PARSE", "PUSH", "QUEUE", "RAISE", "REPLY", "RETURN", "SAY", "SELECT", "THEN", "THROW", "WHEN", "END", "CATCH", "FINALLY"};
    auto symbolChar = [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == '.' || c == '_' || c == '!' || c == '?'; };
    auto upper = [](std::string_view s) { std::string u(s); for (char &ch : u) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch))); return u; };
    const std::size_t n = src.size();
    std::string out;
    std::size_t copied = 0, i = 0;
    bool start = true, command = false, stamped = false, message = false, afterCall = false;
    std::string verb;   // CALL or SIGNAL, when it began the clause
    auto isLabel = [&](const std::string &w) { if (labels) for (const auto &l : *labels) if (l.first == w) return true; return false; };
    auto put = [&](std::size_t at, const std::string &word, bool quoted = false) {
        const bool clock = word == "TIME" || word == "DATE";
        out.append(src.substr(copied, at - copied));
        out += clock && !stamped ? (quoted ? "RX2CPP_0_" : "rx2cpp_0_") : (quoted ? "RX2CPP_1_" : "rx2cpp_1_");
        copied = at;
        if (clock) stamped = true;
    };
    while (i < n) {
        const char c = src[i];
        if (c == ' ' || c == '\t' || c == '\r') { ++i; continue; }
        if (c == '/' && i + 1 < n && src[i + 1] == '*') {
            int depth = 0;
            while (i < n) {
                if (src[i] == '/' && i + 1 < n && src[i + 1] == '*') { ++depth; i += 2; }
                else if (src[i] == '*' && i + 1 < n && src[i + 1] == '/') { i += 2; if (--depth == 0) break; }
                else ++i;
            }
            continue;
        }
        if (c == '-' && i + 1 < n && src[i + 1] == '-') { while (i < n && src[i] != '\n') ++i; continue; }
        if (c == ';' || c == '\n') {   // (a line that ends with a comma or a minus goes on)
            bool goesOn = false;
            if (c == '\n') { std::size_t k = i; while (k > 0 && (src[k - 1] == ' ' || src[k - 1] == '\t' || src[k - 1] == '\r')) --k; goesOn = k > 0 && (src[k - 1] == ',' || src[k - 1] == '-'); }
            if (!goesOn) { start = true; command = stamped = message = afterCall = false; verb.clear(); }
            ++i;
            continue;
        }
        const bool first = start, named = message, called = afterCall;
        start = message = afterCall = false;
        if (c == '~') { message = true; ++i; continue; }
        if (c == '\'' || c == '"') {
            const std::size_t open = i++;
            while (i < n) { if (src[i] == c) { if (i + 1 < n && src[i + 1] == c) { i += 2; continue; } ++i; break; } ++i; }
            const std::string word(src.substr(open + 1, i > open + 1 ? i - open - 2 : 0));
            if (first) command = !(i < n && src[i] == '~');
            // (a name in quotes: the built-in's in capitals, and no label is looked for)
            else if (!command && !named && interpretStateName(word, trapping) && ((i < n && src[i] == '(') || called)) put(open + 1, word, true);
            continue;
        }
        if (!symbolChar(c)) { if (first) command = true; ++i; continue; }
        const std::size_t from = i;
        while (i < n && symbolChar(src[i])) ++i;
        const std::string word = upper(src.substr(from, i - from));
        std::size_t k = i;
        while (k < n && (src[k] == ' ' || src[k] == '\t')) ++k;
        const char next = k < n ? src[k] : ';', after = k + 1 < n ? src[k + 1] : ';';
        if (first) {
            const bool assigns = (next == '=' && after != '=') || (after == '=' && std::strchr("+-*/%|&", next)) || (k + 2 < n && src[k + 2] == '=' && next == after && std::strchr("/|&*", next));
            if (assigns || next == '~' || next == '[') continue;
            if (word == "THEN" || word == "ELSE" || word == "OTHERWISE") { start = true; continue; }
            if (word == "CATCH" && !trapping) return interpretStateCalls(src, labels, true);   // (it may take NOTREADY)
            if (word == "CALL" || word == "SIGNAL") verb = word;
            afterCall = word == "CALL";
            command = !keywords.count(word) && !verb.size();
            continue;
        }
        if (named) continue;
        if (!trapping && verb.size() && word == "ON" && (called || verb == "SIGNAL")) return interpretStateCalls(src, labels, true);
        if (!called && !(i < n && src[i] == '(') && (word == "THEN" || word == "ELSE")) { start = true; stamped = command = false; verb.clear(); continue; }
        if (word == ".CONTEXT" && !command && (next != '~' || after == '~')) {   // (a value: the level's own context)
            out.append(src.substr(copied, from - copied));
            out += "rx2cpp_1_context('"; out.append(src.substr(from, i - from)); out += "')";
            copied = i;
            continue;
        }
        if (word == ".CONTEXT" && !command) {
            std::size_t e = k + 1;
            while (e < n && (src[e] == ' ' || src[e] == '\t')) ++e;
            const std::size_t m = e;
            while (e < n && symbolChar(src[e])) ++e;
            const std::string what = upper(src.substr(m, e - m));
            if ((what == "STACKFRAMES" || what == "NAME" || what == "PACKAGE" || what == "EXECUTABLE" || what == "CONDITION") && !(e < n && src[e] == '(')) {
                out.append(src.substr(copied, from - copied));
                out += "rx2cpp_1_context('"; out.append(src.substr(from, e - from)); out += "')";
                copied = i = e;
            }
            continue;
        }
        if (command || !interpretStateName(word, trapping) || isLabel(word)) continue;
        if ((i < n && src[i] == '(') || called) put(from, word);
    }
    if (out.empty()) return std::nullopt;
    out.append(src.substr(copied));
    return out;
}
// Does the interpreter know FINALLY (trunk r13519+)? Asked once: a routine with a FINALLY clause translates or not.
inline bool interpreterHasFinally(RexxThreadContext *t) {
    static int known = -1;
    if (known >= 0) return known == 1;
    RexxObjectPtr routineClass = t->FindClass("ROUTINE");
    RexxArrayObject args = t->ArrayOfTwo((RexxObjectPtr)t->String("RX2CPP.FINALLY"), (RexxObjectPtr)t->String("do; nop; finally; nop; end"));
    RexxObjectPtr made = t->SendMessage(routineClass, "NEW", args);
    known = t->CheckCondition() ? 0 : (made != NULLOBJECT ? 1 : 0);
    if (t->CheckCondition()) t->ClearCondition();
    return known == 1;
}
// SIGNAL ON / OFF and CALL OFF clauses of an INTERPRET string, in order: they change the trap settings of the
// activation the string runs in (RexxActivation::trapOn / trapOff: INTERPRET runs in the activation itself). The
// string runs in a helper here, so they are read from its clauses and applied when it has run (applyInterpretTraps).
// A clause is found at its start (after ';', a line end that does not continue, THEN, ELSE, OTHERWISE or a label;
// a THEN, ELSE or OTHERWISE that is a variable's name is taken as the keyword: a SIGNAL clause after it is still found).
// CALL ON too: its handler is a label of the method (every label of a method with INTERPRET is an internal routine,
// RxStream~methodBodyCalls, and every such method dispatches CALL ON handlers, methodBodyCallOn), else a routine called
// by name (MethodTraps::setCallNamed). Which of them ran, and in what order, the string says: interpretMarkTraps puts a call
// of RX2CPP_TRAP before each (all of them count when it could not: an interpreter without FINALLY).
struct InterpretTrapClause { bool signal, on; std::string condition, label; std::size_t from = 0, to = 0; };
inline std::vector<InterpretTrapClause> interpretTrapClauses(std::string_view src) {
    std::vector<InterpretTrapClause> out;
    std::vector<std::string> clause;   // upper-cased symbols; a literal string as itself, marked by a leading '\''
    bool continued = false;
    std::size_t from = 0, to = 0;   // the clause's text, first token to last
    auto token = [&](std::size_t first, std::size_t end) { if (clause.size() <= 1) from = first; to = end; };
    auto finish = [&] {
        std::size_t k = 0;
        while (k + 1 < clause.size() && clause[k + 1] == ":") k += 2;   // labels
        if (clause.size() >= k + 3 && (clause[k] == "SIGNAL" || clause[k] == "CALL") && (clause[k + 1] == "ON" || clause[k + 1] == "OFF")) {
            InterpretTrapClause c{clause[k] == "SIGNAL", clause[k + 1] == "ON", clause[k + 2], std::string(), from, to};
            std::size_t at = k + 3;
            if (c.condition == "USER" && at < clause.size()) { c.condition += " " + clause[at]; c.label = clause[at]; ++at; }
            else c.label = c.condition;
            if (at + 1 < clause.size() && clause[at] == "NAME") {
                const std::string &l = clause[at + 1];
                c.label = !l.empty() && l[0] == '\'' ? l.substr(1) : l;
            }
            static const std::unordered_set<std::string> known{"ANY", "ERROR", "FAILURE", "HALT", "LOSTDIGITS", "NOMETHOD",
                                                               "NOSTRING", "NOTREADY", "NOVALUE", "SYNTAX"};
            if (known.count(c.condition) || c.condition.rfind("USER ", 0) == 0) out.push_back(std::move(c));
        }
        clause.clear();
    };
    auto symbolChar = [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == '.' || c == '_' || c == '!' || c == '?'; };
    std::size_t i = 0;
    const std::size_t n = src.size();
    while (i < n) {
        const char c = src[i];
        if (c == ' ' || c == '\t' || c == '\r') { ++i; continue; }
        if (c == '\n') { if (!continued) finish(); continued = false; ++i; continue; }
        if (c == '/' && i + 1 < n && src[i + 1] == '*') {
            int depth = 0;
            while (i < n) {
                if (src[i] == '/' && i + 1 < n && src[i + 1] == '*') { ++depth; i += 2; }
                else if (src[i] == '*' && i + 1 < n && src[i + 1] == '/') { i += 2; if (--depth == 0) break; }
                else ++i;
            }
            continue;
        }
        if (c == '-' && i + 1 < n && src[i + 1] == '-') { while (i < n && src[i] != '\n') ++i; continue; }
        continued = false;
        if (c == ';') { finish(); ++i; continue; }
        const std::size_t first = i;
        if (c == ',') { continued = true; clause.push_back(","); ++i; token(first, i); continue; }
        if (c == '\'' || c == '"') {
            std::string text("\'");
            ++i;
            while (i < n) {
                if (src[i] == c) { if (i + 1 < n && src[i + 1] == c) { text += c; i += 2; continue; } ++i; break; }
                text += src[i++];
            }
            clause.push_back(std::move(text));
            token(first, i);
            continue;
        }
        if (symbolChar(c)) {
            std::string word;
            while (i < n && symbolChar(src[i])) word += static_cast<char>(std::toupper(static_cast<unsigned char>(src[i++])));
            // THEN, ELSE and OTHERWISE end the clause before them (IF ... THEN SIGNAL ON ...): the next one starts after
            if (word == "THEN" || word == "ELSE" || word == "OTHERWISE") { finish(); continue; }
            clause.push_back(std::move(word));
            token(first, i);
            continue;
        }
        clause.push_back(std::string(1, c));
        ++i;
        token(first, i);
    }
    finish();
    return out;
}
// The labels of the method or routine an INTERPRET is in (its trap-loop indexes), for the SIGNAL ON of the string.
using InterpretLabels = std::vector<std::pair<std::string, int>>;
inline std::optional<std::string> interpretMarkTraps(std::string_view src) {
    const std::vector<InterpretTrapClause> clauses = interpretTrapClauses(src);
    if (clauses.empty()) return std::nullopt;
    std::string out;
    std::size_t at = 0;
    for (std::size_t k = 0; k < clauses.size(); ++k) {
        out.append(src.substr(at, clauses[k].from - at));
        out += "do; if RX2CPP_TRAP(" + std::to_string(k) + ") then nop; ";
        out.append(src.substr(clauses[k].from, clauses[k].to - clauses[k].from));
        out += "; end";
        at = clauses[k].to;
    }
    out.append(src.substr(at));
    return out;
}
inline void applyInterpretTraps(std::string_view src, const InterpretLabels *labels, const std::vector<int> *ran) {
    ActivationScope *a = ActivationScope::current();
    MethodTraps *m = a ? a->traps : nullptr;
    if (!m) return;
    const std::vector<InterpretTrapClause> clauses = interpretTrapClauses(src);
    for (std::size_t k = 0, n = ran ? ran->size() : clauses.size(); k < n; ++k) {
        const std::size_t which = ran ? static_cast<std::size_t>((*ran)[k]) : k;
        if (which >= clauses.size()) continue;
        const InterpretTrapClause &c = clauses[which];
        if (!c.on) { m->clear(c.condition.c_str(), c.signal); continue; }
        int target = -1;
        if (labels) for (const auto &l : *labels) if (l.first == c.label) { target = l.second; break; }
        if (!c.signal) {
            if (target >= 0) m->setCall(c.condition.c_str(), target);
            else m->setCallNamed(c.condition.c_str(), c.label);
            continue;
        }
        if (target >= 0) m->set(c.condition.c_str(), target);
        else m->setMissing(c.condition.c_str(), c.label);
    }
}
// The trap clauses of the string that ran since the last time, to the level: when the string calls a routine of the method
// (which inherits the level's traps: RexxActivation INTERNALCALL) and when it ends.
template <class Frame> inline void applyStringTraps(Frame &frame) {
    if (frame.text.empty() || frame.trapsApplied >= frame.traps.size()) return;
    const std::vector<int> ran(frame.traps.begin() + static_cast<std::ptrdiff_t>(frame.trapsApplied), frame.traps.end());
    frame.trapsApplied = frame.traps.size();
    applyInterpretTraps(frame.text, frame.labels, &ran);
}
// CALL label / label(...) / SIGNAL label in an INTERPRET string, to a label of the method or routine the INTERPRET is in
// (RexxActivation::interpret: the string's code is the activation's, its labels the activation's). The string runs in a
// helper here, so every label of the method becomes a stub label of the helper's code that calls RX2CPP_ICALL:
//   reached by CALL or as a function (its frame is an INTERNALCALL): the compiled internal routine runs through
//     InterpretCall, with the helper's variables, NUMERIC settings and the call's arguments, in this C++ call: inside a
//     FINALLY clause, the clause's rules apply to it as to a CALL written there (98.953 for an EXIT);
//   reached by SIGNAL (the helper's own frame): the helper ends, and the method goes on at the label (SignalJump).
// The callback returns the routine's value, std::nullopt for none, or throws MethodExit for an EXIT.
using InterpretCall = std::function<std::optional<Value>(int, const std::vector<std::optional<Value>> &)>;
// Where an INTERPRET is written: the lines of its source file (SOURCELINE) and its activation's .CONTEXT, for a string that
// asks. file: the source file's name when the library has several (.CONTEXT~PACKAGE), else nullptr.
struct InterpretSite {
    Value (*sourceLine)(const std::vector<std::string> &, const std::vector<std::optional<Value>> &);   // rx::sourceLineBif
    const std::vector<std::string> &(*lines)(int);
    int id;
    const char *file;
    const void *maker;
    Value (*make)(const void *);
    template <class F> InterpretSite(const F &context, Value (*s)(const std::vector<std::string> &, const std::vector<std::optional<Value>> &),
                                        const std::vector<std::string> &(*l)(int), int n, const char *f)
        : sourceLine(s), lines(l), id(n), file(f), maker(&context), make([](const void *m) -> Value { return (*static_cast<const F *>(m))(); }) {}
};
struct InterpretFrame {
    std::string key;
    Variables *vars;
    const InterpretLabels *labels;
    const InterpretCall *call;
    RexxObjectPtr self;
    std::optional<std::optional<Value>> exit;   // an EXIT in a routine the string called
    std::exception_ptr pending;                 // a RAISE ... EXIT there (RaiseToCaller): it ends the string, then goes on
    const std::function<void()> *boundary = nullptr;   // the compiled level's clause boundary: its CALL ON handlers run
    struct InterpretLoop *loop = nullptr;       // a loop that runs in the helper (rollLoop)
    struct InterpretPlain *plain = nullptr;     // a plain string (interpretPlainly)
    std::vector<int> traps;                     // the trap clauses the string ran (RX2CPP_TRAP)
    std::size_t trapsApplied = 0;               // how many of them the level has (applyStringTraps)
    std::string_view text;                      // the string, when its trap clauses are marked
    int nesting = 0, deeper = 0;                // the blocks round the string in the helper; those of its own round the clause that calls
    const InterpretSite *site = nullptr;
    struct InterpretShared *shared = nullptr;   // the exposed variables it shares (InterpretShared)
    static std::vector<InterpretFrame *> &stack() { static thread_local std::vector<InterpretFrame *> s; return s; }
    InterpretFrame(std::string k, Variables *v, const InterpretLabels *l, const InterpretCall *c, RexxObjectPtr s)
        : key(std::move(k)), vars(v), labels(l), call(c), self(s) { stack().push_back(this); }
    ~InterpretFrame() { stack().pop_back(); }
    InterpretFrame(const InterpretFrame &) = delete;
    InterpretFrame &operator=(const InterpretFrame &) = delete;
};
// The exposed variables of the level that an INTERPRET string can reach. The string has them in the helper, and a method it
// calls has them in the object: one variable, as interpreted ('count = count + 1; self~report'). So each is reached by a
// variable reference of the helper: its value goes to the object when the string's code enters compiled code, and the
// object's comes back when that returns (InterpretShare, at the native entries). last: the object both had last, kept alive
// by the directory `in`; a variable that still has it was not assigned since. A stem is its stem object, which both have:
// only another one (S. = value, DROP S.) is handed over.
struct InterpretShared {
    struct One { std::string name; RexxVariableReferenceObject reference; RexxObjectPtr last; };
    Variables &vars;
    RexxDirectoryObject in;
    std::vector<std::string> names;
    std::vector<One> all;
    InterpretShared *outer;
    static InterpretShared *&innermost() { static thread_local InterpretShared *s = nullptr; return s; }
    InterpretShared(Variables &v, RexxDirectoryObject d) : vars(v), in(d), outer(innermost()) { innermost() = this; }
    ~InterpretShared() { innermost() = outer; for (One &o : all) rxobj::unpinRef(rxobj::need(), (void *)o.reference); }
    InterpretShared(const InterpretShared &) = delete;
    InterpretShared &operator=(const InterpretShared &) = delete;
    void add(RexxCallContext *context, const std::string &name, RexxObjectPtr last) {
        RexxThreadContext *t = context->threadContext;
        RexxVariableReferenceObject r = context->GetContextVariableReference(name.c_str());
        if (r == NULLOBJECT) return;
        all.push_back({name, (RexxVariableReferenceObject)rxobj::pinRef(t, (RexxObjectPtr)r), last});
    }
    void toObject(RexxThreadContext *t) {
        rxobj::LocalRefs temps(t);
        for (One &o : all) {
            RexxObjectPtr item = temps(t->VariableReferenceValue(o.reference));
            if (item == NULLOBJECT || item == o.last) continue;
            if (o.name.back() == '.') { keep(t, o, item); assignStem(vars, o.name, EnvObject::adopt((void *)rxobj::pinRef(t, item))); continue; }
            const bool plain = rxobj::isPlainString(t, item);
            // (a variable without a value answers its name)
            if (plain && t->StringLength((RexxStringObject)item) == o.name.size() && o.name.compare(0, std::string::npos, t->StringData((RexxStringObject)item), o.name.size()) == 0) { drop(vars, o.name); o.last = NULLOBJECT; continue; }
            keep(t, o, item);
            if (plain) {
                RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(item));
                set(vars, o.name, Value::string(std::string(t->StringData(so), t->StringLength(so))));
            }
            else set(vars, o.name, EnvObject::adopt((void *)rxobj::pinRef(t, item)));
        }
    }
    void toHelper(RexxThreadContext *t) {
        rxobj::LocalRefs temps(t);
        std::vector<rxobj::Arg> conv;
        for (One &o : all) {
            std::optional<Value> stem;
            if (o.name.back() == '.') stem.emplace(stemArg(vars, o.name));   // (a dropped one: a new, empty stem)
            const Value *v = stem ? &*stem : lookup(vars, o.name);
            if (!v) { if (o.last != NULLOBJECT) dropInHelper(t, temps, o); continue; }
            if (o.last != NULLOBJECT && !v->isObject() && rxobj::isPlainString(t, o.last)) {   // (unchanged: nothing to do)
                RexxStringObject so = (RexxStringObject)o.last;
                if (t->StringLength(so) == v->bytes.size() && std::memcmp(t->StringData(so), v->bytes.data(), v->bytes.size()) == 0) continue;
            }
            conv.clear(); EnvObject::convert({*v}, conv);
            RexxObjectPtr item = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
            if (item == o.last) continue;
            keep(t, o, item);
            t->SetVariableReferenceValue(o.reference, item);
        }
    }
    // A variable a method dropped: the API has no DROP for a reference, but DROP of a variable reference argument drops
    // the variable itself (RexxVariable is one for both).
    void dropInHelper(RexxThreadContext *t, rxobj::LocalRefs &temps, One &o) {
        static thread_local RexxRoutineObject helper = NULLOBJECT;
        static const char source[] = "use arg >rx2cppVariable\ndrop rx2cppVariable\n";
        if (helper == NULLOBJECT) {
            helper = rxobj::helperRoutine(t, t->NewRoutine("rx2cpp_drop", source, sizeof(source) - 1));
            if (helper == NULLOBJECT) { t->ClearCondition(); return; }   // (called from a destructor: nothing may be thrown)
            rxobj::pinRef(t, (RexxObjectPtr)helper);
        }
        RexxArrayObject args = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(1));
        t->ArrayPut(args, (RexxObjectPtr)o.reference, 1);
        temps(t->CallRoutine(helper, args));
        if (t->CheckCondition()) t->ClearCondition();
        t->DirectoryRemove(in, o.name.c_str());
        o.last = NULLOBJECT;
    }
    void keep(RexxThreadContext *t, One &o, RexxObjectPtr item) { t->DirectoryPut(in, item, o.name.c_str()); o.last = item; }
};
// At a native entry from the interpreter, after its rxobj::Scope: see InterpretShared.
struct InterpretShare {
    InterpretShared *shared = InterpretShared::innermost();
    InterpretShare() {
        if (!shared || shared->all.empty()) { shared = nullptr; return; }
        shared->toObject(rxobj::need());
    }
    ~InterpretShare() { if (shared) shared->toHelper(rxobj::need()); }
    InterpretShare(const InterpretShare &) = delete;
    InterpretShare &operator=(const InterpretShare &) = delete;
};
// RX2CPP_TRAP(n): the string runs its n-th trap clause next.
inline void interpretTrapRuns(int n) { if (!InterpretFrame::stack().empty()) InterpretFrame::stack().back()->traps.push_back(n); }
// RX2CPP_SHARE(key): the helper makes the references, its variables set.
inline void interpretShareNames(RexxCallContext *context, const char *key) {
    rxobj::Scope scope(context->threadContext);
    for (auto it = InterpretFrame::stack().rbegin(); it != InterpretFrame::stack().rend(); ++it)
        if ((*it)->key == key && (*it)->shared) {
            InterpretShared &s = *(*it)->shared;
            for (const std::string &n : s.names) s.add(context, n, context->threadContext->DirectoryAt(s.in, n.c_str()));
            return;
        }
}
// A loop that runs in the helper together with its INTERPRETs (Tom Dyer's design, 2026-12-26: detect the conditions and
// roll the loop into the same code), instead of one trip to the interpreter for every pass. The translator writes the
// loop's text (rules/LoopRoll.cls) when every clause of its body is one the interpreter runs just as compiled code does;
// rollLoop decides at the loop's start; and RX2CPP_ROLL looks at each string before it runs: one that could leave the
// loop's level (EXIT, SIGNAL, a CALL, a trap, ...) is not run there. The loop then ends, and the compiled loop goes on in
// that pass, at that clause, with the string as it was evaluated.
struct InterpretLoop {
    const char *text;                                       // the loop, '\1' where the key goes
    std::vector<std::pair<const char *, Value>> given;      // BY, TO and FOR as the DO clause evaluated them
    std::uint64_t passes = 0;                               // passes begun
    int at = 0;                                             // the clause of the body to go on at (0: the loop has ended)
    Value string = Value::string(std::string());            // and its string
    bool left = false;                                      // by LEAVE
    const std::unordered_set<std::string> *used = nullptr;  // the variables the text names
    std::vector<std::string> *names = nullptr;              // those handed over, also by a string that names more
    std::unordered_set<std::string> handed{};
    std::string last{}; bool lastSafe = false;              // the last string found safe
    std::string lastCalls{};                                // with its calls of interpretStateCalls (empty: none)
    InterpretLoop(const char *t, std::vector<std::pair<const char *, Value>> g) : text(t), given(std::move(g)) {}
    InterpretLoop(const InterpretLoop &) = delete;
    InterpretLoop &operator=(const InterpretLoop &) = delete;
};
// Is there such a variable (a stem: itself, or a compound variable of it)? What forEachVariable and the exposed names say
// for one name, without a walk through the pool.
inline bool interpretVisible(Variables &vars, const std::string &name) {
    if (name.empty() || name.back() != '.') return lookup(vars, name) != nullptr;
    if (vars.isExposed(name)) return true;
    if (std::optional<Value> *f = frameEntry(vars, name)) { if (*f) return true; }
    else if (vars.find(name) != vars.end()) return true;
    for (const auto &kv : vars) if (kv.first.size() > name.size() && kv.first.compare(0, name.size(), name) == 0) return true;
    return false;
}
// The variables an INTERPRET string sees (this pool's and the exposed ones, a stem by its stem object).
inline std::vector<std::string> interpretVisibleNames(Variables &vars) {
    std::vector<std::string> names;
    std::unordered_set<std::string> stems;
    forEachVariable(vars, [&](const std::string &name, const Value &) {
        const std::size_t dot = name.find('.');
        if (dot == std::string::npos) names.push_back(name);
        else stems.insert(name.substr(0, dot + 1));
    });
    vars.exposed.any([&](const char *e, std::size_t len) {
        const std::string n(e, len);
        if (!n.empty() && n.back() == '.') stems.insert(n);
        else if (lookup(vars, n)) names.push_back(n);
        return false;
    });
    for (const std::string &st : stems) { (void)stemArg(vars, st); names.push_back(st); }
    return names;
}
// The interpreter's variables (a ~VARIABLES directory) into the pool: each one set, the visible ones it lacks dropped.
inline std::vector<std::string> interpretImportVariables(RexxThreadContext *t, rxobj::LocalRefs &temps, Variables &vars,
                                                         RexxObjectPtr after, const std::vector<std::string> &before) {
    std::unordered_set<std::string> seen;
    RexxObjectPtr indexes = temps(t->SendMessage0(after, "ALLINDEXES"));
    const std::size_t count = t->ArrayItems((RexxArrayObject)indexes);
    for (std::size_t i = 1; i <= count; ++i) {
        RexxObjectPtr nameObj = temps(t->ArrayAt((RexxArrayObject)indexes, i));
        const std::string name = t->ObjectToStringValue(nameObj);
        RexxObjectPtr item = temps(t->SendMessage1(after, "AT", nameObj));
        // (the bytes, not a C string: a value may hold '00'x)
        Value v = rxobj::isPlainString(t, item) ? [&] { RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(item));
                                                        return Value::string(std::string(t->StringData(so), t->StringLength(so))); }()
                                                 : EnvObject::adopt((void *)rxobj::pinRef(t, item));
        seen.insert(name);
        if (!name.empty() && name.back() == '.') assignStem(vars, name, std::move(v));
        else set(vars, name, std::move(v));
    }
    for (const std::string &n : before) if (!seen.count(n)) drop(vars, n);
    return std::vector<std::string>(seen.begin(), seen.end());
}
// RX2CPP_ICALL(key, label): a stub label of an INTERPRET string reached. Answers '1' (a result, left in .local[key.R]),
// '0' (no result), 'E' (an EXIT: the string ends, InterpretFrame::exit), or 'S' (reached by SIGNAL).
inline RexxObjectPtr interpretCallback(RexxCallContext *context, const char *key, const char *label, const char *how) {
    InterpretFrame *frame = nullptr;
    for (auto it = InterpretFrame::stack().rbegin(); it != InterpretFrame::stack().rend(); ++it)
        if ((*it)->key == key) { frame = *it; break; }
    // label '01'x: a CALL ON trap of the compiled level took a condition raised in the string; its handler runs now, at
    // the string's clause boundary, as RexxActivation::processTraps calls it (it ran after the whole string)
    const bool boundaryCall = label[0] == '\x01' && label[1] == 0;
    if (!frame || (boundaryCall ? !frame->boundary : (!frame->call || !frame->labels))) throw std::runtime_error("RX2CPP_ICALL outside its INTERPRET");
    RexxThreadContext *t = context->threadContext;
    rxobj::Scope scope(t, frame->self);
    const CodeFrame entryFrame(nullptr, "RX2CPP_ICALL");
    rxobj::LocalRefs temps(t);
    RexxObjectPtr caller = (RexxObjectPtr)context->GetCallerContext();
    // How was the stub label reached? The first frame is RX2CPP_ICALL's own, the second the stub's level. Reached by SIGNAL
    // that level is RX2CPP_BODY, which the helper's main level called (the third frame: a ROUTINE or METHOD); reached by CALL
    // it is a level of its own, called by the string (INTERPRET) or by a routine of the helper. (Not by its name: BODY has
    // none any more once a trap of the string has fired.)
    if (!boundaryCall && !(how && *how == 'C')) {
        RexxObjectPtr frames = temps(t->SendMessage0(caller, "STACKFRAMES"));
        RexxObjectPtr all = frames != NULLOBJECT ? temps(t->SendMessage0(frames, "ALLITEMS")) : NULLOBJECT;
        auto typeOf = [&](std::size_t k) -> std::string {
            RexxObjectPtr f = all != NULLOBJECT && t->ArrayItems((RexxArrayObject)all) >= k ? temps(t->ArrayAt((RexxArrayObject)all, k)) : NULLOBJECT;
            RexxObjectPtr type = f != NULLOBJECT ? temps(t->SendMessage0(f, "TYPE")) : NULLOBJECT;
            return type != NULLOBJECT ? std::string(t->ObjectToStringValue(type)) : std::string();
        };
        const bool called = typeOf(2) == "INTERNALCALL" && typeOf(3) != "ROUTINE" && typeOf(3) != "METHOD";
        if (t->CheckCondition()) t->ClearCondition();
        if (!called) return (RexxObjectPtr)context->String("S");
        frame->deeper = 0;
        if (typeOf(3) == "INTERPRET") {
            RexxObjectPtr line = temps(t->SendMessage0(temps(t->ArrayAt((RexxArrayObject)all, 3)), "TRACELINE"));
            const std::string clause = line != NULLOBJECT ? t->ObjectToStringValue(line) : "";
            const std::size_t star = clause.find(" *-* "), from = star == std::string::npos ? star : clause.find_first_not_of(' ', star + 5);
            if (from != std::string::npos) frame->deeper = std::max(0, static_cast<int>((from - star - 5) / 2) - frame->nesting);
            if (t->CheckCondition()) t->ClearCondition();
        }
        if (how && *how == 'Q') return (RexxObjectPtr)context->String("C");
    }
    applyStringTraps(*frame);
    int entry = -1;
    if (!boundaryCall) {
        for (const auto &l : *frame->labels) if (l.first == label) { entry = l.second; break; }
        if (entry < 0) throw std::runtime_error(std::string("RX2CPP_ICALL: no label ") + label);
    }
    Variables &vars = *frame->vars;
    // the string's variables and NUMERIC settings so far are the routine's (an internal routine shares them)
    const std::vector<std::string> before = interpretVisibleNames(vars);
    const std::vector<std::string> imported = interpretImportVariables(t, temps, vars, temps(t->SendMessage0(caller, "VARIABLES")), before);
    vars.numeric.digits = std::stoul(t->ObjectToStringValue(temps(t->SendMessage0(caller, "DIGITS"))));
    vars.numeric.fuzz = std::stoul(t->ObjectToStringValue(temps(t->SendMessage0(caller, "FUZZ"))));
    vars.numeric.engineering = std::string(t->ObjectToStringValue(temps(t->SendMessage0(caller, "FORM")))) == "ENGINEERING";
    std::vector<std::optional<Value>> args;
    RexxArrayObject given = (RexxArrayObject)temps(t->SendMessage0(caller, "ARGS"));
    const std::size_t n = given != NULLOBJECT ? t->ArraySize(given) : 0;
    for (std::size_t i = 1; i <= n; ++i) {
        RexxObjectPtr item = temps(t->ArrayAt(given, i));
        if (item == NULLOBJECT) args.emplace_back(std::nullopt);
        else if (rxobj::isPlainString(t, item)) {
            RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(item));
            args.emplace_back(Value::string(std::string(t->StringData(so), t->StringLength(so))));
        }
        else args.emplace_back(EnvObject::adopt((void *)rxobj::pinRef(t, item)));
    }
    std::optional<Value> result;
    std::string answer;
    try {
        if (boundaryCall) {
            RexxObjectPtr cond = temps(t->SendMessage0(caller, "CONDITION"));
            if (t->CheckCondition()) t->ClearCondition();
            else if (cond != NULLOBJECT && cond != t->Nil()) {
                RexxObjectPtr nameObj = temps(t->DirectoryAt((RexxDirectoryObject)cond, "CONDITION"));
                const std::string conditionName = nameObj != NULLOBJECT && t->IsString(nameObj) ? t->ObjectToStringValue(nameObj) : std::string("NOTREADY");
                MethodTraps::deliver(conditionName, std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond)));
                (*frame->boundary)();
            }
            answer = "0";
        }
        else {
            // a handler of a CALL ON trap of the string's (its stub's activation has the trap's condition): the routine
            // gets it as its condition information (RexxActivation::processTraps), so does a CALL after a condition the
            // string trapped (an internal call inherits its caller's conditionObj); otherwise the level's
            RexxObjectPtr cond = temps(t->SendMessage0(caller, "CONDITION"));
            if (t->CheckCondition()) t->ClearCondition();
            else if (cond != NULLOBJECT && cond != t->Nil() && t->IsDirectory(cond)) {
                RexxObjectPtr nameObj = temps(t->DirectoryAt((RexxDirectoryObject)cond, "CONDITION"));
                RexxObjectPtr how = temps(t->DirectoryAt((RexxDirectoryObject)cond, "INSTRUCTION"));
                if (nameObj != NULLOBJECT && t->IsString(nameObj)) {
                    MethodTraps::Handing h;
                    h.name = t->ObjectToStringValue(nameObj);
                    h.object = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond));
                    h.active = true;
                    if (how != NULLOBJECT && t->IsString(how)) h.instruction = t->ObjectToStringValue(how);
                    MethodTraps::handing() = std::move(h);
                }
            }
            struct Deeper { ThreadState &t; int by; Deeper(ThreadState &s, int n) : t(s), by(n) { t.traceIndent += by; } ~Deeper() { t.traceIndent -= by; } } deeper(threadState(), frame->deeper);
            result = (*frame->call)(entry, args); answer = result ? "1" : "0";
            // (a condition the routine raised to this level, RAISE ... RETURN, waits for the clause boundary: the
            // string's CALL has ended, so it is here)
            if (frame->boundary) (*frame->boundary)();
        }
    }
    catch (const MethodExit &e) { frame->exit.emplace(e.value); answer = "E"; }
    catch (const RaiseToCaller &) { frame->pending = std::current_exception(); answer = "E"; }
    // a RAISE SYNTAX without RETURN in the routine: it ends the string's level too (raiseExit), past BODY's CATCH clause
    catch (const SyntaxCondition &c) { if (!c.skipInternalTraps) throw; frame->pending = std::current_exception(); answer = "E"; }
    // the routine's changes to the variables, back in the string's pool
    const std::vector<std::string> now = interpretVisibleNames(vars);
    std::unordered_set<std::string> kept(now.begin(), now.end());
    std::vector<rxobj::Arg> conv;
    for (const std::string &name : now) {
        std::optional<Value> stem;
        if (name.back() == '.') stem.emplace(stemArg(vars, name));
        const Value *v = stem ? &*stem : lookup(vars, name);
        if (!v) continue;
        conv.clear(); EnvObject::convert({*v}, conv);
        RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
        context->SetContextVariable(name.c_str(), o);
    }
    for (const std::string &name : imported) if (!kept.count(name)) context->DropContextVariable(name.c_str());
    if (answer == "1") {
        conv.clear(); EnvObject::convert({*result}, conv);
        RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
        t->DirectoryPut((RexxDirectoryObject)temps((RexxObjectPtr)t->GetLocalEnvironment()), o, (frame->key + ".R").c_str());
    }
    return (RexxObjectPtr)context->String(answer.c_str());
}
// How an INTERPRET string ended, when it was an EXIT: the caller, which may be an internal routine, leaves the method,
// routine or program by it (a RETURN in the string comes back as interpretInActivation's value).
struct InterpretExit {
    bool exited = false;
    std::optional<Value> value;
};
// INTERPRET. With an interpreter that has FINALLY the helper is a trampoline that gives the string the activations it
// has in the interpreter, so that the interpreter's own rules say which door it left by; nothing in it is rewritten:
//   main level:  CALL RX2CPP_BODY with the arguments, then a marked array with BODY's result ("the level returned")
//   RX2CPP_BODY: the variables (RESULT and SIGL as they were), NUMERIC settings and traps of the compiled level,
//                then INTERPRET of the string inside DO ... FINALLY; the clause keeps the variables at the door
// The doors: the string ends (BODY's own marked array comes back); RETURN (BODY returns, the main level marks the
// value); EXIT (the helper ends with no mark: RexxActivation::exitFrom unwinds BODY); RAISE without RETURN (raiseExit:
// the helper ends and the condition is raised in its caller, the rx2cpp_interpret routine, which keeps it); RAISE ...
// RETURN (raised in the level itself, BODY, whose traps are the compiled level's: RexxActivation::raise's sender of
// an INTERPRET is the code that interprets); SIGNAL to a label (a stub, run in BODY). A FINALLY clause running in the
// caller of the level (ActivationScope::finallyRunning) is one around the CALL: findFinallyExit then finds it for an
// EXIT or RAISE ... EXIT of the string (98.953) and not for its RETURN, as in the interpreter.
// Can an INTERPRET string turn tracing on? A TRACE clause (but TRACE alone and TRACE O, N, F, E written as such: they
// trace no clause), TRACE() with an argument, CALL TRACE. Read from the string's text: its quoted strings and comments
// are skipped.
inline bool interpretCanTrace(const std::string &code) {
    const std::size_t n = code.size();
    std::size_t i = 0;
    std::string previous;           // the token before (";" at a clause boundary)
    bool atClause = true;
    auto symbolChar = [](unsigned char c) { return std::isalnum(c) || c == '.' || c == '_' || c == '!' || c == '?'; };
    auto skipBlanks = [&](std::size_t k) {
        while (k < n) {
            if (code[k] == ' ' || code[k] == '\t') { ++k; continue; }
            if (code.compare(k, 2, "/*") == 0) { std::size_t e = code.find("*/", k + 2); k = e == std::string::npos ? n : e + 2; continue; }
            break;
        }
        return k;
    };
    while (i < n) {
        const unsigned char c = static_cast<unsigned char>(code[i]);
        if (c == '\'' || c == '"') {
            std::size_t e = i + 1;
            while (e < n && !(code[e] == static_cast<char>(c) && !(e + 1 < n && code[e + 1] == static_cast<char>(c)))) e += (code[e] == static_cast<char>(c)) ? 2 : 1;
            i = e + 1; previous = "'"; atClause = false; continue;
        }
        if (code.compare(i, 2, "/*") == 0) { std::size_t e = code.find("*/", i + 2); i = e == std::string::npos ? n : e + 2; continue; }
        if (code.compare(i, 2, "--") == 0) { std::size_t e = code.find('\n', i); i = e == std::string::npos ? n : e; continue; }
        if (c == ';' || c == '\n' || c == '\r') { ++i; atClause = true; previous = ";"; continue; }
        if (c == ' ' || c == '\t') { ++i; continue; }
        if (!symbolChar(c)) { ++i; previous = std::string(1, static_cast<char>(c)); atClause = c == ':'; continue; }
        std::size_t e = i;
        while (e < n && symbolChar(static_cast<unsigned char>(code[e]))) ++e;
        std::string word = code.substr(i, e - i);
        for (char &ch : word) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
        if (word == "TRACE") {
            const std::size_t k = skipBlanks(e);
            if (k < n && code[k] == '(') { if (skipBlanks(k + 1) < n && code[skipBlanks(k + 1)] != ')') return true; }
            else if (previous == "CALL") return true;
            else if (atClause && !(k < n && (code[k] == '=' || code[k] == '~' || code[k] == '['))) {
                if (k >= n || code[k] == ';' || code[k] == '\n' || code[k] == '\r') { i = e; previous = word; atClause = false; continue; }
                // the setting: one symbol or string, then the clause's end
                std::size_t a = k, b = k;
                std::string setting;
                if (code[a] == '\'' || code[a] == '"') { b = code.find(code[a], a + 1); if (b == std::string::npos) return true; setting = code.substr(a + 1, b - a - 1); ++b; }
                else { while (b < n && symbolChar(static_cast<unsigned char>(code[b]))) ++b; setting = code.substr(a, b - a); }
                const std::size_t after = skipBlanks(b);
                const bool alone = after >= n || code[after] == ';' || code[after] == '\n' || code[after] == '\r';
                std::size_t q = 0;
                while (q < setting.size() && (setting[q] == ' ' || std::isdigit(static_cast<unsigned char>(setting[q])))) ++q;
                const char letter = q < setting.size() ? static_cast<char>(std::toupper(static_cast<unsigned char>(setting[q]))) : 'N';
                if (!alone || setting.find('?') != std::string::npos || (letter != 'O' && letter != 'N' && letter != 'F' && letter != 'E')) return true;
            }
        }
        previous = word;
        atClause = (word == "THEN" || word == "ELSE" || word == "OTHERWISE") ? true : false;
        i = e;
    }
    return false;
}
// ::OPTIONS condition SYNTAX of the level, for the helper's package.
inline std::string interpretOptions(unsigned char option) {
    std::string source;
    if (!option) return source;
    static const char *const names[6] = {"error", "failure", "lostdigits", "nostring", "notready", "novalue"};
    source += "::options";
    for (int b = 0; b < 6; ++b) if (option & (1 << b)) { source += ' '; source += names[b]; source += " syntax"; }
    source += '\n';
    return source;
}
// Is every clause of the string one that can neither leave the level nor change its settings, nor run a command:
// assignments, messages and SAY, NOP, IF, DO, SELECT, PARSE VAR / VALUE, PUSH, QUEUE, LEAVE, ITERATE? Such a string takes the
// short way (interpretPlainly). Anything not recognised is not plain. messages: a message or [] is sent (RESULT is set).
inline bool interpretPlain(std::string_view src, bool &messages) {
    static const std::unordered_set<std::string> verbs = {"SAY", "NOP", "IF", "DO", "LOOP", "END", "SELECT", "WHEN", "PARSE", "PUSH", "QUEUE", "LEAVE", "ITERATE"};
    static const std::unordered_set<std::string> never = {
        "RETURN", "EXIT", "RAISE", "THROW", "REPLY", "FORWARD", "TRACE", "SOURCELINE", "SIGNAL", "CALL", "NUMERIC", "ADDRESS",
        "OPTIONS", "USE", "GUARD", "EXPOSE", "PROCEDURE", "DROP", "INTERPRET", "CATCH", "FINALLY", "CONDITION", "ARG", "SIGL",
        "RC", "PULL", "SETLOCAL", "ENDLOCAL", "DIRECTORY", "RXQUEUE", "COUNTER", ".CONTEXT"};
    auto symbolChar = [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == '.' || c == '_' || c == '!' || c == '?'; };
    const std::size_t n = src.size();
    std::size_t i = 0;
    int depth = 0;
    enum { Start, Rest, Message, Name } state = Start;   // Message: a clause that is a message term so far; Name: after its ~
    bool named = false, parse = false;
    messages = false;
    std::string word;
    auto blank = [&] { while (i < n && (src[i] == ' ' || src[i] == '\t')) ++i; };
    while (true) {
        blank();
        if (i >= n) return depth == 0 && state != Name;
        const char c = src[i];
        if (c == ';') { if (depth || state == Name) return false; state = Start; ++i; continue; }
        if (c == '\n' || c == '\r') return false;                             // (several lines: the other way)
        if (c == '/' && i + 1 < n && src[i + 1] == '*') return false;
        if (c == '-' && i + 1 < n && src[i + 1] == '-') return false;
        if (state == Start) {
            if (!symbolChar(c)) return false;
            const std::size_t first = i;
            while (i < n && symbolChar(src[i])) ++i;
            word.assign(src.substr(first, i - first));
            for (char &ch : word) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
            if (never.count(word)) return false;
            const bool call = i < n && src[i] == '(';
            blank();
            const char next = i < n ? src[i] : ';', after = i + 1 < n ? src[i + 1] : ';', third = i + 2 < n ? src[i + 2] : ';';
            if ((next == '=' && after != '=') || (after == '=' && std::strchr("+-*/%|&", next)) ||
                (third == '=' && next == after && std::strchr("/|&*", next))) { state = Rest; i += next == '=' ? 1 : after == '=' ? 2 : 3; continue; }
            if (next == '~' || next == '[') { messages = true; state = Message; continue; }
            if (word == "THEN" || word == "ELSE" || word == "OTHERWISE") continue;   // (another clause begins)
            if (call || !verbs.count(word)) return false;
            parse = word == "PARSE";
            state = Rest;
            continue;
        }
        if (symbolChar(c)) {
            const std::size_t first = i;
            while (i < n && symbolChar(src[i])) ++i;
            if (state == Message && depth == 0) return false;                 // (a command that begins with a message)
            if (state == Name) { state = Message; continue; }
            if (named) { named = false; continue; }
            word.assign(src.substr(first, i - first));
            for (char &ch : word) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
            if (never.count(word)) return false;
            if (parse) {
                if (word == "UPPER" || word == "LOWER" || word == "CASELESS") continue;
                if (word != "VAR" && word != "VALUE") return false;
                parse = false;
                continue;
            }
            if (depth == 0 && state == Rest && (word == "THEN" || word == "ELSE")) state = Start;
            continue;
        }
        if (parse) return false;
        named = false;
        if (c == '\'' || c == '"') {
            if (state != Rest && depth == 0) return false;
            ++i;
            while (i < n) { if (src[i] == c) { if (i + 1 < n && src[i + 1] == c) { i += 2; continue; } break; } ++i; }
            if (i >= n) return false;
            ++i;
            continue;
        }
        if (c == '(' || c == '[') { if (state == Name) return false; ++depth; ++i; continue; }
        if (c == ')' || c == ']') { if (--depth < 0) return false; ++i; continue; }
        if (c == '~') {
            messages = true;
            i += i + 1 < n && src[i + 1] == '~' ? 2 : 1;
            if (depth == 0 && state == Message) state = Name; else named = true;
            continue;
        }
        if (c == ':') return false;
        if (state == Message && depth == 0) { if (c != '=' || (i + 1 < n && src[i + 1] == '=')) return false; state = Rest; ++i; continue; }
        if (state == Name) return false;
        ++i;
    }
}
// What is known of a string, kept for the next time it is interpreted.
struct InterpretedString {
    bool plain = false, messages = false, selfish = false;   // selfish: it sends messages or names SELF or SUPER
    const InterpretLabels *labels = nullptr;
    std::vector<std::string> names;          // the variables it names (RESULT when it can set it)
    std::string calls;                       // the string with its calls of interpretStateCalls (empty: none)
};
inline const InterpretedString &interpretedString(std::string_view src, const InterpretLabels *labels) {
    static thread_local std::unordered_map<std::string, InterpretedString> known;
    static thread_local InterpretedString once;
    auto look = [&](InterpretedString &s) {
        s = InterpretedString();
        s.labels = labels;
        if (!interpretPlain(src, s.messages)) return;
        auto used = interpretUsedSymbols(src, labels);
        if (!used) return;
        s.plain = true;
        s.selfish = s.messages || used->count("SELF") || used->count("SUPER");
        const bool result = s.messages || src.find("esult") != std::string_view::npos || src.find("ESULT") != std::string_view::npos;
        for (const std::string &n : *used) if (n != "RC" && n != "SIGL" && (n != "RESULT" || result)) s.names.push_back(n);
        if (auto calls = interpretStateCalls(src, labels)) s.calls = std::move(*calls);
    };
    if (src.size() > 200) { look(once); return once; }
    auto it = known.find(std::string(src));
    if (it != known.end() && it->second.labels == labels) return it->second;
    if (known.size() >= 256) known.clear();
    InterpretedString &s = known[std::string(src)];
    look(s);
    return s;
}
// A plain string's trip: what RX2CPP_PLAIN gives the helper and takes back.
struct InterpretPlain {
    std::string_view text;
    const std::vector<std::string> *names;
    RexxObjectPtr condition = NULLOBJECT;    // pinned
    // The exposed variables given, by their objects (pinned): one that still has its object was not assigned by the string,
    // and is not taken back: a method the string called may have given the variable another value since.
    std::vector<std::pair<const std::string *, RexxObjectPtr>> exposed{};
    ~InterpretPlain() { for (auto &e : exposed) rxobj::unpinRef(rxobj::need(), (void *)e.second); }
    InterpretPlain(std::string_view s, const std::vector<std::string> *n) : text(s), names(n) {}
    InterpretPlain(const InterpretPlain &) = delete;
    InterpretPlain &operator=(const InterpretPlain &) = delete;
};
// RX2CPP_PLAIN(0): the level's variables into the helper, and the string; (1): back; (2, condition): back, after an error.
inline RexxObjectPtr interpretPlainDoor(RexxCallContext *context, int door, RexxObjectPtr condition) {
    if (InterpretFrame::stack().empty() || !InterpretFrame::stack().back()->plain) throw std::runtime_error("RX2CPP_PLAIN outside its INTERPRET");
    InterpretFrame *frame = InterpretFrame::stack().back();
    InterpretPlain &plain = *frame->plain;
    Variables &vars = *frame->vars;
    RexxThreadContext *t = context->threadContext;
    rxobj::Scope scope(t, frame->self);
    // (what is made here goes with this native activation: nothing to release)
    if (door == 0) {
        std::vector<rxobj::Arg> conv;
        for (const std::string &name : *plain.names) {
            const Value *v = lookup(vars, name);
            if (!v) continue;
            RexxObjectPtr o;
            if (!v->isObject()) o = (RexxObjectPtr)t->NewString(v->bytes.data(), v->bytes.size());
            else {
                conv.clear(); EnvObject::convert({*v}, conv);
                o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : (RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size());
            }
            if (name.back() != '.' && vars.isExposed(name)) plain.exposed.emplace_back(&name, rxobj::pinRef(t, o));
            context->SetContextVariable(name.c_str(), o);
        }
        return (RexxObjectPtr)t->NewString(plain.text.data(), plain.text.size());
    }
    for (const std::string &name : *plain.names) {
        RexxObjectPtr item = context->GetContextVariable(name.c_str());
        if (!plain.exposed.empty()) {
            bool same = false;
            for (const auto &e : plain.exposed) if (e.first == &name) same = e.second == item;
            if (same) continue;
        }
        if (item == NULLOBJECT) { drop(vars, name); continue; }
        Value v = rxobj::isPlainString(t, item) ? [&] { RexxStringObject so = t->ObjectToString(item);
                                                        return Value::string(std::string(t->StringData(so), t->StringLength(so))); }()
                                                 : EnvObject::adopt((void *)rxobj::pinRef(t, item));
        if (name.back() == '.') assignStem(vars, name, std::move(v));
        else set(vars, name, std::move(v));
    }
    if (door == 2) plain.condition = rxobj::pinRef(t, condition);
    return t->Nil();
}
// Does the INTERPRET run in a method? Then its string has a SELF: private messages are allowed, .CONTEXT shows a method. (The
// level says so: compiled code that calls a compiled method directly passes no interpreter object, and a routine called
// from a method is none.)
inline bool interpretInMethod() {
    if (const ActivationScope *level = ActivationScope::current()) return level->kind == ActivationScope::Method;
    return rxobj::currentSelf != NULLOBJECT;
}
// An INTERPRET of a plain string: one routine, a level like the string's, that asks for the variables with the string and
// gives them back at its end. (The trampoline below has a second level, a box in .local and the bookkeeping of ADDRESS,
// TRACE and NUMERIC, for strings that leave their level or change its settings: 183,000 instructions a trip.) An error in
// the string is trapped there and raised again here, as in an internal routine. false: not for this string or level.
inline bool interpretPlainly(Variables &vars, const Value &code, const InterpretLabels *labels,
                             const std::vector<std::pair<std::string, bool>> &armed, std::size_t sourceLine, int traceDepth) {
    static const bool off = std::getenv("RX2CPP_NO_PLAIN") != nullptr;
    if (off) return false;
    for (const auto &c : armed) if (c.second) return false;
    RexxThreadContext *t = rxobj::need();
    if (!interpreterHasFinally(t)) return false;
    const InterpretedString &string = interpretedString(code.bytes.view(), labels);
    if (!string.plain || (string.selfish && interpretInMethod())) return false;
    // (a stem that is not there yet: asking for it would make it)
    for (const std::string &n : string.names) if (n.back() == '.') { if (!interpretVisible(vars, n)) return false; (void)stemArg(vars, n); }
    if (!interpretCatchConditions().empty()) return false;
    const ActivationScope *level = ActivationScope::current();
    const unsigned char option = !level ? 0 : level->traps ? level->traps->syntaxOptions() : level->conditionSyntax;
    const ActivationNumeric &num = vars.numeric;
    const int want = std::max(0, threadState().traceIndent + traceBias() + traceDepth);
    std::string sig;
    sig.reserve(96);
    sig += std::to_string(sourceLine); sig += ','; sig += std::to_string(want); sig += ',';
    sig += std::to_string(num.digits); sig += ','; sig += std::to_string(num.fuzz); sig += num.engineering ? 'E' : 'S'; sig += static_cast<char>('0' + option);
    for (const auto &c : armed) { sig += c.first; sig += '-'; }
    struct Kept { RexxRoutineObject code; RexxPackageObject package; };
    static thread_local std::unordered_map<std::string, Kept> *codes = new std::unordered_map<std::string, Kept>;
    auto it = codes->find(sig);
    if (it == codes->end()) {
        std::string source;
        if (num.digits != 9) source += "numeric digits " + std::to_string(num.digits) + "; ";
        if (num.fuzz != 0) source += "numeric fuzz " + std::to_string(num.fuzz) + "; ";
        if (num.engineering) source += "numeric form engineering; ";
        source += "signal on syntax name rx2cppTrapped; ";
        for (const auto &c : armed) source += "signal on " + c.first + " name rx2cppTrapped; ";
        const int blocks = std::min(want, 64);
        for (int k = 0; k < blocks; ++k) source += "do; ";
        if (sourceLine > 1) source += std::string(sourceLine - 1, '\n');
        source += "interpret RX2CPP_PLAIN(0)\n";
        for (int k = 0; k < blocks; ++k) source += "end; ";
        source += "return RX2CPP_PLAIN(1)\nrx2cppTrapped: return RX2CPP_PLAIN(2, condition('O'))\n";
        source += interpretOptions(option);
        rxobj::LocalRefs temps(t);
        RexxObjectPtr codeClass = temps((RexxObjectPtr)t->FindClass("ROUTINE"));
        RexxArrayObject lines = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(0));
        for (std::size_t from = 0; from < source.size();) {
            std::size_t nl = source.find('\n', from);
            if (nl == std::string::npos) nl = source.size();
            t->ArrayAppend(lines, temps((RexxObjectPtr)t->NewString(source.data() + from, nl - from)));
            from = nl + 1;
        }
        RexxObjectPtr name = temps((RexxObjectPtr)t->String("INTERPRET"));
        if (rxobj::libraryPackage() == NULLOBJECT) return false;
        RexxArrayObject made = (RexxArrayObject)temps((RexxObjectPtr)t->ArrayOfThree(name, (RexxObjectPtr)lines, rxobj::libraryPackage()));
        RexxObjectPtr routine = temps(t->SendMessage(codeClass, "NEW", made));
        if (t->CheckCondition()) raisePending(t, "NEW");
        if (codes->size() >= 512) {   // (a bound)
            for (auto &entry : *codes) rxobj::unpinRef(t, (void *)entry.second.code);
            codes->clear();
        }
        rxobj::pinRef(t, routine);
        it = codes->emplace(sig, Kept{(RexxRoutineObject)routine, (RexxPackageObject)temps((RexxObjectPtr)t->GetRoutinePackage((RexxRoutineObject)routine))}).first;
    }
    RexxRoutineObject routine = it->second.code;
    rxobj::giveLibrarySecurity(t, (void *)it->second.package);   // (the package lives with its routine)
    InterpretPlain plain(string.calls.empty() ? code.bytes.view() : std::string_view(string.calls), &string.names);
    // (the string may itself run compiled code that interprets: what is known of this one is copied when it can go)
    const std::string text(plain.text);
    const std::vector<std::string> names(string.names);
    plain.text = text; plain.names = &names;
    InterpretFrame frame("", &vars, labels, nullptr, rxobj::currentSelf);
    frame.plain = &plain;
    {
        rxobj::LocalRefs temps(t);
        (void)interpreterHelper(t, temps, routine, "INTERPRET", "", {});
    }
    if (plain.condition == NULLOBJECT) return true;
    auto cond = std::make_shared<EnvObject>((void *)plain.condition);
    rxobj::LocalRefs temps(t);
    RexxObjectPtr nameObj = temps(t->DirectoryAt((RexxDirectoryObject)plain.condition, "CONDITION"));
    const std::string conditionName = nameObj != NULLOBJECT && t->IsString(nameObj) ? t->ObjectToStringValue(nameObj) : std::string("SYNTAX");
    compiledTraceback(plain.condition, nullptr);
    if (conditionName == "SYNTAX") throw syntaxConditionOf(cond);
    throw NotReadyCondition(cond, conditionName);
}
inline std::optional<Value> interpretInActivation(Variables &vars, const Value &code,
                                                 const std::vector<std::optional<Value>> &arguments,
                                                 const InterpretLabels *labels = nullptr,
                                                 const InterpretCall *calls = nullptr, std::size_t line = 0,
                                                 std::size_t finallyLine = 0, InterpretExit *exited = nullptr,
                                                 const std::function<void()> *boundary = nullptr,
                                                 std::size_t sourceLine = 0, int traceDepth = 0,
                                                 InterpretLoop *loop = nullptr, const InterpretSite *site = nullptr) {
    if (code.isObject()) throw std::runtime_error("INTERPRET of an object is not implemented");
    interpretLabelCheck(code.bytes, sourceLine);
    // TRACE A, C, L, R in an INTERPRET string: its clauses (and the helper's) would be traced by the interpreter, which
    // compiled code cannot yet keep apart; refused, rather than other trace output
    {
        const char letter = traceLetter();
        if (letter == 'A' || letter == 'C' || letter == 'I' || letter == 'L' || letter == 'R')
            throw std::runtime_error(std::string("INTERPRET while TRACE ") + letter + " is in effect is not supported in compiled programs");
        if (interpretCanTrace(code.bytes.str()))
            throw std::runtime_error("INTERPRET of a string that can turn TRACE on is not supported in compiled programs");
    }
    const std::vector<std::pair<std::string, bool>> armed = MethodTraps::armedConditions();
    if (!loop && interpretPlainly(vars, code, labels, armed, sourceLine, traceDepth)) return std::nullopt;
    RexxThreadContext *t = rxobj::need();
    rxobj::LocalRefs temps(t);
    // the visible variables: this pool's, then exposed ones (a stem by its stem object)
    // only the variables the string can reach go (interpretUsedSymbols), unless a trap of the level can run compiled
    // code at the string's clause boundary (a CALL ON handler: RX2CPP_ICALL), which works on all of them; the others are
    // neither given nor taken back
    std::vector<std::string> names, reached;   // (reached: named by the string, without a value yet)
    {
        bool callOn = false;
        for (const auto &c : armed) if (c.second) callOn = true;
        std::optional<std::unordered_set<std::string>> found;
        const std::unordered_set<std::string> *used = loop ? loop->used : nullptr;
        if (!used && interpreterHasFinally(t) && !(boundary && callOn))
            if ((found = interpretUsedSymbols(code.bytes.view(), calls ? labels : nullptr))) used = &*found;
        // (each name looked up: a walk through the level's variables made every INTERPRET cost as much as there are)
        if (used) { for (const std::string &nm : *used) if (interpretVisible(vars, nm)) names.push_back(nm); else if (vars.outer) reached.push_back(nm); }
        else {
            names = interpretVisibleNames(vars);
            if (vars.outer) vars.exposed.any([&](const char *e, std::size_t len) {   // (named by a string: VAR('X'))
                const std::string n(e, len);
                if (!n.empty() && n.back() != '.' && !lookup(vars, n)) reached.push_back(n);
                return false;
            });
        }
    }
    for (const std::string &st : names) if (st.back() == '.') (void)stemArg(vars, st);
    RexxDirectoryObject in = (RexxDirectoryObject)temps((RexxObjectPtr)t->NewDirectory());
    // the exposed variables given: one that comes back with the same object was not assigned (InterpretPlain::exposed);
    // when the string can call something, they are shared with the object as well (InterpretShared)
    std::unordered_map<std::string, RexxObjectPtr> given;
    std::optional<InterpretShared> shared;
    std::vector<rxobj::Arg> conv;
    for (const std::string &n : names) {
        const Value *v = lookup(vars, n);
        if (!v) continue;
        conv.clear(); EnvObject::convert({*v}, conv);
        RexxObjectPtr o = conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size()));
        t->DirectoryPut(in, o, n.c_str());
        if (n.back() != '.' && vars.isExposed(n)) given.emplace(n, o);   // (kept alive by the directory, in the box)
    }
    if (loop) {
        for (const auto &g : loop->given) t->DirectoryPut(in, temps((RexxObjectPtr)t->NewString(g.second.bytes.data(), g.second.bytes.size())), g.first);
        t->DirectoryPut(in, temps((RexxObjectPtr)t->String("0")), "RX2CPPLX");
        loop->names = &names;
        loop->handed.insert(names.begin(), names.end());
        loop->handed.insert({"RC", "SIGL", "RESULT"});
    }
    if (vars.outer && interpreterHasFinally(t) && (loop || code.bytes.view().find('~') != std::string_view::npos || !interpretedString(code.bytes.view(), labels).plain)) {
        std::vector<std::string> exposed;
        for (const std::string &n : names) if (vars.isExposed(n)) exposed.push_back(n);
        for (const std::string &n : reached) if (n.back() != '.' && vars.isExposed(n) && !interpretVisible(vars, n)) exposed.push_back(n);
        if (!exposed.empty()) { shared.emplace(vars, in); shared->names = std::move(exposed); }
    }
    // The key names this INTERPRET's entries in .local and marks its arrays. With FINALLY (the trampoline) it is the
    // thread's and the depth's, not the call's: INTERPRETs at one depth of one thread never overlap in time (each makes
    // its entries afresh), so the helper's source is the same at every pass of a site and its translation is kept
    // (interpretCodes). Without FINALLY the string is pasted and nothing is kept: a fresh key per call.
    static thread_local const unsigned long threadTag = ++interpretCounter();
    static thread_local int depth = 0;
    struct Depth { int &d; explicit Depth(int &x) : d(x) { ++d; } ~Depth() { --d; } } depthScope(depth);
    const std::string key = interpreterHasFinally(t)
        ? "RX2CPP.INTERPRET." + std::to_string(threadTag) + "." + std::to_string(depth)
        : "RX2CPP.INTERPRET." + std::to_string(++interpretCounter());
    RexxDirectoryObject local = (RexxDirectoryObject)temps((RexxObjectPtr)t->GetLocalEnvironment());
    // One .local entry, an array (the box), for all that compiled code and the helper hand each other: 1 the string,
    // 2 the main level's value, 3 the variables at a door other than the string's end (the main level's FINALLY
    // clause), 4-6 the string's ADDRESS (current, alternate) and TRACE when they changed, 7-9 SYMBOL() of RC and SIGL and
    // their values before a trap or CATCH clause of BODY set them, 10 the queued conditions of CALL ON traps, 11 the
    // variables given. The helper reads it with RX2CPP_TAKE(key, 'K'); it leaves .local when the INTERPRET ends.
    RexxArrayObject box = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(11));
    t->ArrayPut(box, (RexxObjectPtr)in, 11);
    t->DirectoryPut(local, (RexxObjectPtr)box, key.c_str());
    struct BoxOut {
        RexxThreadContext *t; RexxDirectoryObject local; const std::string &key;
        ~BoxOut() { t->DirectoryRemove(local, key.c_str()); if (t->CheckCondition()) t->ClearCondition(); }
    } boxOut{t, local, key};
    const ActivationNumeric &num = vars.numeric;
    // what the helper's text depends on, first; the text itself only when this combination is new (interpretCodes)
    const std::string currentEnv = addressEnvironment(), alternateEnv = alternateEnvironment(), traceNow = traceSetting();
    // the activation's condition traps apply to the string too: a trapped condition comes back to this activation
    // (a CALL ON trap: the string's handler hands the condition over at the string's clause boundary, or queues it)
    bool signalArmed = false, callArmed = false;
    // SIGNAL ON SYNTAX of the level: trapped in BODY too, so that the INTERPRET hands its ADDRESS and TRACE back as on
    // the interpreter's SIGNAL ON path (RexxActivation::unwindTrap); the error goes on as an error (syntaxConditionOf)
    bool syntaxFirst = false;
    if (interpreterHasFinally(t)) if (const ActivationScope *sa = ActivationScope::current()) if (sa->traps && sa->traps->syntaxSignalled()) {
        syntaxFirst = true;
        signalArmed = true;
    }
    for (const auto &c : armed) { if (c.second) callArmed = true; else signalArmed = true; }
    if (callArmed) t->ArrayPut(box, temps((RexxObjectPtr)t->NewArray(0)), 10);
    const std::string caught = interpretCatchConditions();
    const ActivationScope *levelScope = ActivationScope::current();
    const bool internalLevel = levelScope && levelScope->traps && levelScope->traps->internal;
    // In an internal routine an error in the string comes back through a SIGNAL ON SYNTAX trap of the level (BODY), so
    // that a SYNTAX error that reaches compiled code as an error is one that a RAISE without RETURN ended the level by
    // (RexxActivation::raiseExit unwinds the internal routines without looking at their CATCH clauses or traps): it is
    // for the top level only (SyntaxCondition::skipInternalTraps). A trap, not a CATCH clause: a block would add to the
    // trace indentation of a clause of the string. (A SIGNAL OFF SYNTAX in the string lets an ordinary error through as
    // that form: not distinguished.)
    bool internalSyntax = false;
    if (internalLevel && interpreterHasFinally(t) && !signalArmed) {
        internalSyntax = true;
        signalArmed = true;
    }
    // does a CATCH clause of the level take a SYNTAX condition? (Then it comes back as the condition it caught.)
    bool levelTakesSyntax = false;
    {
        std::string upper = caught;
        for (char &ch : upper) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
        if (upper.find("SYNTAX") != std::string::npos || upper.find("ANY") != std::string::npos) levelTakesSyntax = true;
    }
    // An interpreter with FINALLY (trunk r13519+): the trampoline. Its main level's FINALLY clause leaves the variables in
    // the box (3) whichever door the string leaves by (RETURN, EXIT, a condition), before anything of the helper
    // touches RESULT or SIGL (the level is called as a function: a CALL would set RESULT).
    const bool stash = interpreterHasFinally(t);
    // RC and SIGL as the string left them, before a trap or CATCH clause of BODY set them (the box, 7-9: a FINALLY clause
    // round the INTERPRET, which runs before them, RexxActivation::finallyBeforeTrap): what a condition that comes back
    // to this level leaves in them, as the level's own trap or CATCH clause sets them itself
    const bool capture = stash && (signalArmed || !caught.empty());
    // the FINALLY clause the string must not leave: the one the INTERPRET is written in (finallyLine: RETURN counts
    // too), or one running in a caller of this level (EXIT and RAISE ... EXIT only)
    std::size_t outerLine = 0;
    if (stash && !finallyLine) if (const ActivationScope *a = ActivationScope::current()) outerLine = a->finallyRunning;
    const std::size_t ruleLine = stash ? (finallyLine ? finallyLine : outerLine) : 0;
    const std::string returnedMark = key + ".R";
    const int want = std::max(0, threadState().traceIndent + traceBias() + traceDepth);
    const bool immediate = boundary && callArmed && stash;
    if (loop && threadState().frames) threadState().frames->rolledShift = std::max(0, (caught.empty() ? 0 : 1) + (finallyLine ? 1 : 0) + (capture ? 1 : 0) - want);
    // the method's labels, for CALL / SIGNAL in the string (InterpretCall; a literal label, so any name will do)
    std::optional<InterpretFrame> callFrame;
    const bool callable = calls && labels && !labels->empty();
    if (callable || immediate || loop || shared) {
        callFrame.emplace(key, &vars, labels, calls, rxobj::currentSelf);
        callFrame->loop = loop;
        if (shared) callFrame->shared = &*shared;
        if (boundary && stash) callFrame->boundary = boundary;   // (also for a CALL ON trap that the string sets)
    }
    // ::OPTIONS condition SYNTAX in force here applies to the string too (an INTERPRET shares the activation's package
    // settings); the running CATCH clauses wrap it (interpretCatchConditions), so they still win there
    unsigned char option = 0;
    {
        const ActivationScope *a = ActivationScope::current();
        option = !a ? 0 : a->traps ? a->traps->syntaxOptions() : a->conditionSyntax;
    }
    bool trapsMarked = false;
    if (stash) {
        std::optional<std::string> calls0 = loop ? std::nullopt : interpretStateCalls(code.bytes.view(), labels);
        if (!loop) if (auto marked = interpretMarkTraps(calls0 ? std::string_view(*calls0) : code.bytes.view())) { calls0 = std::move(marked); trapsMarked = true; }
        if (calls0 && !callFrame) callFrame.emplace(key, &vars, labels, nullptr, rxobj::currentSelf);
        if (callFrame) {
            callFrame->site = site;
            callFrame->nesting = std::max(want, (caught.empty() ? 0 : 1) + (finallyLine ? 1 : 0) + (capture ? 1 : 0));
        }
        if (trapsMarked) callFrame->text = code.bytes.view();
        const std::string_view text = calls0 ? std::string_view(*calls0) : code.bytes.view();
        t->ArrayPut(box, temps((RexxObjectPtr)t->NewString(text.data(), text.size())), 1);
    }
    // A stub label that the string calls is a level of its own between the string and the compiled routine, with a copy of
    // the traps of BODY and of the string: it turns them off first, or a condition that the routine does not trap (its
    // own trap has fired, say) would be taken there (RexxActivation::trap: the nearest Rexx activation) and end the
    // routine. The routine has its caller's traps from the level (MethodTraps::inheritNext, applyStringTraps).
    const bool shield = stash && (signalArmed || callArmed || trapsMarked);
    // The helper's text: a function of all of the above and nothing else (the signature, sig, says which)
    auto buildSource = [&]() -> std::string {
    const std::string take = "RX2CPP_TAKE('" + key + "', 'K')";
    // (the code's scaffolding names no environment symbol, which a security manager would be asked about: RX2CPP_TAKE and
    // RX2CPP_CALLER_CONTEXT are routines of the declaration package, the code's package's parent)
    const std::string numericClauses = "numeric digits " + std::to_string(num.digits) + "; numeric fuzz " + std::to_string(num.fuzz) +
        "; numeric form " + (num.engineering ? "engineering" : "scientific") + "\n";
    // the level's variables (RESULT and SIGL as they are: the helper's own calls and SIGNAL set them) and NUMERIC settings
    std::string prelude = "rx2cppIn = " + take + "[11]\n"
        "do rx2cppName over rx2cppIn~allIndexes; call value rx2cppName, rx2cppIn~at(rx2cppName); end\n"
        "if rx2cppIn~hasIndex('RESULT') then result = rx2cppIn~at('RESULT')\nelse drop result\n"
        "if rx2cppIn~hasIndex('SIGL') then sigl = rx2cppIn~at('SIGL')\nelse drop sigl\n"
        "drop rx2cppIn rx2cppName\n" + (shared ? "if RX2CPP_SHARE('" + key + "') then nop\n" : std::string()) + numericClauses;
    // the level's ADDRESS environments (the alternate first) and TRACE setting
    auto quoted = [](const std::string &v) { std::string q = "'"; for (char ch : v) { q += ch; if (ch == '\'') q += ch; } return q + "'"; };
    const std::string givenCurrent = quoted(currentEnv), givenAlternate = quoted(alternateEnv), givenTrace = quoted(traceNow);
    prelude += "address value " + givenAlternate + "; address value " + givenCurrent + "; trace value " + givenTrace + "\n";
    // The string's ADDRESS environments and TRACE setting into the box (4-6), when one of them is not what was given:
    // compiled code then takes all three (finallyLeft). ADDRESS with no operand swaps the two environments.
    const std::string putSettings = "if " + take + "~~put(address(), 4)~~put(trace(), 6) == .nil then nop; address; if " +
                                    take + "~~put(address(), 5) == .nil then nop; address";
    const std::string keepSettings = "address; if address() \\== " + givenAlternate + " then do; address; " + putSettings +
        "; end; else do; address; if address() \\== " + givenCurrent + " | trace() \\== " + givenTrace + " then do; " +
        putSettings + "; end; end";
    if (syntaxFirst) prelude += "signal on syntax name rx2cppTrapped\n";
    for (const auto &c : armed) {
        if (c.second) prelude += "call on " + c.first + " name rx2cppQueued\n";
        else prelude += "signal on " + c.first + " name rx2cppTrapped\n";
    }
    if (internalSyntax) prelude += "signal on syntax name rx2cppTrapped\n";
    // (the NUMERIC settings as one string, item 3; items 4 and 5 are kept for the layout: 6 a condition, 7 a label)
    const std::string state = ".array~of('" + key + "', RX2CPP_CALLER_CONTEXT()~variables, digits() fuzz() form(), 0, 0";
    std::string source;
    if (stash) {
        std::string call = "RX2CPP_BODY(";
        std::size_t last = arguments.size();
        while (last > 0 && !arguments[last - 1]) --last;
        for (std::size_t i = 0; i < last; ++i) {
            if (i) call += ",";
            if (arguments[i]) call += "arg(" + std::to_string(i + 1) + ")";
        }
        call += ")";
        // the main level: the level's value into the box (2); a RETURN without a value is 44.1 here, and only that. The
        // main level has the box as its argument after the string's (the string sees BODY's arguments, not these).
        const std::string mainBox = "arg(" + std::to_string(arguments.size() + 1) + ")";
        const std::string callBlock =
            "do\ndo\nif " + mainBox + "~~put(" + call + ", 2) == .nil then nop\n"
            "finally\nif " + mainBox + "~~put(" + state + "), 3) == .nil then nop\nend\n"
            "catch syntax 44.1\nif condition('O')~additional[1] \\== 'RX2CPP_BODY' then raise propagate\nend\n";
        std::string head = numericClauses + (outerLine ? "do\nnop\nfinally\n" + callBlock + "end\n" : callBlock) +
            "return '" + returnedMark + "'\n"
            // the level: SIGNAL sets its trace indentation to 0 (RexxActivation::signalTo); DO blocks then give the
            // string the indentation its clause has in the compiled code, for the trace of a command that fails in it
            "RX2CPP_BODY: signal RX2CPP_GO\nRX2CPP_GO: " + prelude;
        // The string's ADDRESS and TRACE are kept (the box, 4-6, applied by compiled code: finallyLeft) at each door
        // the level goes on after, as the interpreter hands them to the code that runs the INTERPRET: at its normal end
        // (BODY's last clauses), on a SIGNAL ON trap (rx2cppTrapped), and since trunk r13909, bug #2215, when a CATCH
        // clause outside or a RAISE ends it (a FINALLY clause of BODY's outermost block, when it has one: a block of
        // its own would add to the trace indentation of a command in the string; the block that keeps RC and SIGL
        // (capture) is the one a trap path needs)
        const int nesting = (caught.empty() ? 0 : 1) + (finallyLine ? 1 : 0) + (capture ? 1 : 0);
        int padding = 0;
        for (int k = nesting; k < want && padding < 64; ++k) { head += "do\n"; ++padding; }
        if (!caught.empty()) head += "do\n";
        // An INTERPRET in a FINALLY clause runs in one here: the interpreter's own rule (RexxActivation::
        // checkFinallyExit) raises 98.953 for the RETURN, EXIT, RAISE ... RETURN / EXIT or SIGNAL that would leave it,
        // where the string's traps see it; it is raised again below with the compiled clause's line
        // (the trap of an internal routine, rx2cppTrapped, leaves that clause by the SIGNAL of the trap, which the rule
        // lets through: a RETURN in it would be 99.951)
        if (finallyLine) head += "do\nnop\nfinally\n";
        if (capture) head += "do\n";
        // all of that on line 1, then the string's INTERPRET on the line the compiled INTERPRET has: TRACE shows a
        // clause of the string with that line number (the string is data: never pasted, so its DO and END cannot
        // meet the helper's)
        source.reserve(head.size() + 64 + sourceLine + 2048);
        std::size_t from = 0;
        for (std::size_t nl; (nl = head.find('\n', from)) != std::string::npos; from = nl + 1) { source.append(head, from, nl - from); source += "; "; }
        source.append(head, from, std::string::npos);
        if (sourceLine > 1) source += std::string(sourceLine - 1, '\n');
        if (loop) for (const char *c = loop->text; *c; ++c) { if (*c == '\1') source += key; else source += *c; }   // (its own lines, from the DO's on)
        else source += "interpret " + take + "[1]";
        const std::string &keep = keepSettings;
        // the closing of each block, innermost first; the outermost CATCH or DO block gets the FINALLY clause
        std::vector<std::string> closings;
        if (!caught.empty()) closings.push_back("\ncatch " + caught + "\nreturn " + state + ", condition('O'))");
        for (int k = 0; k < padding; ++k) closings.push_back("");
        if (capture) {
            source += "\nfinally\nif " + take + "~~put(symbol('RC') symbol('SIGL'), 7) == .nil then nop\nif symbol('RC') == 'VAR' then if " +
                      take + "~~put(rc, 8) == .nil then nop\nif symbol('SIGL') == 'VAR' then if " + take + "~~put(sigl, 9) == .nil then nop\nend";
        }
        if (finallyLine) source += "\nend";
        for (std::size_t k = 0; k < closings.size(); ++k)
            source += closings[k] + (k + 1 == closings.size() ? "\nfinally\n" + keep : std::string()) + "\nend";
        source += "\n" + keep;   // (the normal end)
    }
    else {   // an interpreter without FINALLY: one activation, the string pasted (EXIT is taken for RETURN there)
        source = prelude;
        if (!caught.empty()) source += "do\n";
        source += code.bytes.str();
        if (!caught.empty()) source += "\ncatch " + caught + "\nreturn " + state + ", condition('O'))\nend";
    }
    source += "\nreturn " + state + (stash ? ", .nil, .nil, condition('O'))\n" : ")\n");   // (a condition that the string's own CATCH took)
    if (signalArmed) {   // (a SIGNAL ON trap: the INTERPRET hands its settings back after BODY's FINALLY clause ran,
                         // RexxActivation::unwindTrap; kept again here)
        source += "rx2cppTrapped:";
        if (stash) source += " " + keepSettings + ";";
        source += " return " + state + ", condition('O'))\n";
    }
    std::string trapsOff;
    if (shield && (callable || immediate)) {
        for (const char *c : {"any", "syntax", "error", "failure", "novalue", "notready", "lostdigits", "nostring", "halt", "nomethod"})
            trapsOff += std::string("signal off ") + c + "; ";
        for (const auto &c : armed) if (c.first.compare(0, 5, "USER ") == 0) trapsOff += "signal off " + c.first + "; ";
    }
    if (immediate) source += "rx2cppQueued: " + trapsOff + "if RX2CPP_ICALL('" + key + "', '01'x) == 'E' then exit\nreturn\n";
    else if (callArmed) source += "rx2cppQueued: if " + take + "[10]~append(condition('O')) > 0 then nop\nreturn\n";
    if (callable) {
        for (const auto &l : *labels) {
            std::string quotedLabel;
            for (char ch : l.first) { quotedLabel += ch; if (ch == '\'') quotedLabel += ch; }
            // (condition('O'): of a trap of the string that came here)
            const std::string icall = "RX2CPP_ICALL('" + key + "', '" + quotedLabel + "'";
            if (shield) source += "'" + quotedLabel + "': if " + icall + ", 'Q') == 'S' then return " + state + ", .nil, '" + quotedLabel + "', condition('O'))\n" +
                                  trapsOff + "select case " + icall + ", 'C')\n";
            else source += "'" + quotedLabel + "': select case " + icall + ")\n";
            source +=
                      "when '1' then return RX2CPP_TAKE('" + key + ".R')\nwhen '0' then return\nwhen 'E' then exit\n"
                      "otherwise return " + state + ", .nil, '" + quotedLabel + "')\nend\n";
        }
    }
    return source + interpretOptions(option);
    };
    // hand the queued conditions to this activation (MethodTraps::deliver)
    bool delivered = false;
    auto deliverQueued = [&] {
        if (!callArmed || delivered) return;
        delivered = true;
        RexxObjectPtr q = temps(t->ArrayAt(box, 10));
        if (q == NULLOBJECT || !t->IsArray(q)) return;
        const std::size_t n = t->ArrayItems((RexxArrayObject)q);
        for (std::size_t i = 1; i <= n; ++i) {
            RexxObjectPtr cond = temps(t->ArrayAt((RexxArrayObject)q, i));
            if (cond == NULLOBJECT) continue;
            RexxObjectPtr nameObj = temps(t->DirectoryAt((RexxDirectoryObject)cond, "CONDITION"));
            const std::string conditionName = nameObj != NULLOBJECT && t->IsString(nameObj) ? t->ObjectToStringValue(nameObj) : std::string("NOTREADY");
            MethodTraps::deliver(conditionName, std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond)));
        }
    };
    // SELF when there is one: run as its method (the declaration gives every compiled class RX2CPP_INTERPRET)
    Value self = nil();
    if (interpretInMethod()) self = selfObject();
    std::vector<Value> args;
    for (const auto &a : arguments) args.push_back(a ? *a : omittedArgument());
    RexxArrayObject argArray = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(args.size() + (stash ? 1 : 0)));
    if (stash) t->ArrayPut(argArray, (RexxObjectPtr)box, args.size() + 1);   // (the main level's: see callBlock)
    for (std::size_t i = 0; i < args.size(); ++i) {
        if (args[i].isObject()) if (auto *e = rx::envOf(args[i].object.get())) if (!e->handle) continue;
        conv.clear(); EnvObject::convert({args[i]}, conv);
        t->ArrayPut(argArray, conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size())), i + 1);
    }
    // The code is a method (SELF) or routine of a package whose parent is the declaration package, made here so that its
    // package is given the activation's security manager (an INTERPRET runs under its activation's: giveLibrarySecurity).
    static thread_local RexxRoutineObject helper = NULLOBJECT;
    static const char body[] =
        "use arg rx2cppSelf, rx2cppCode, rx2cppArgs\n"
        "if rx2cppSelf \\== .nil then rx2cppMsg = .Message~new(rx2cppSelf, 'RX2CPP_INTERPRET', 'I', rx2cppCode, rx2cppArgs)\n"
        "else rx2cppMsg = .Message~new(rx2cppCode, 'CALLWITH', 'I', rx2cppArgs)\n"
        "rx2cppRaised = .nil\n"
        "call on any name rx2cppRaised\n"
        "signal on novalue name rx2cppRaisedNow; signal on nostring name rx2cppRaisedNow\n"
        "signal on nomethod name rx2cppRaisedNow; signal on lostdigits name rx2cppRaisedNow\n"
        "rx2cppMsg~send\n"
        "if rx2cppMsg~hasResult then return .array~of(1, rx2cppMsg~result, rx2cppRaised)\n"
        "return .array~of(0, .nil, rx2cppRaised)\n"
        "rx2cppRaised: rx2cppRaised = condition('O'); return\n"
        "rx2cppRaisedNow: rx2cppRaised = condition('O')\n"
        "if rx2cppRaised~result == .nil then return .array~of(0, .nil, rx2cppRaised)\n"
        "return .array~of(1, rx2cppRaised~result, rx2cppRaised)\n";
    Value codeObject = nil();
    std::string source;   // (the helper's text, built when the signature is new)
    {
        const bool asMethod = !self.isObject() || !self.object->isNilObject();
        // the translation of the helper's source, kept per thread by what the source is made from (the signature: a
        // site's source changes only with its NUMERIC settings, ADDRESS and TRACE, traps, arguments or trace
        // indentation), so that a kept one needs no text built; its package is given the activation's security manager
        // at every use. RX2CPP_INTERPRET_CHECK=1 builds the text every time and stops if a kept one differs.
        struct Kept { RexxObjectPtr code; std::string source; };
        static thread_local std::unordered_map<std::string, Kept> *interpretCodes = new std::unordered_map<std::string, Kept>;
        static const bool check = std::getenv("RX2CPP_INTERPRET_CHECK") != nullptr;
        const bool keep = stash;
        std::string sig;
        if (keep) {
            sig.reserve(256);
            const char sep = '\x1f';
            sig += asMethod ? 'M' : 'R'; sig += key; sig += sep;
            sig += std::to_string(num.digits); sig += ','; sig += std::to_string(num.fuzz); sig += num.engineering ? 'E' : 'S'; sig += sep;
            sig += currentEnv; sig += sep; sig += alternateEnv; sig += sep; sig += traceNow; sig += sep;
            sig += syntaxFirst ? '1' : '0'; sig += internalSyntax ? '1' : '0'; sig += boundary ? '1' : '0'; sig += callable ? '1' : '0';
            sig += shield ? '1' : '0'; sig += shared ? '1' : '0'; sig += outerLine ? '1' : '0'; sig += finallyLine ? '1' : '0'; sig += static_cast<char>('0' + option); sig += sep;
            for (const auto &c : armed) { sig += c.first; sig += c.second ? '+' : '-'; }
            sig += sep; sig += caught; sig += sep;
            sig += std::to_string(want); sig += ','; sig += std::to_string(sourceLine); sig += ',';
            for (const auto &a : arguments) sig += a ? '1' : '0';
            sig += sep;
            if (loop) { sig += std::to_string(reinterpret_cast<std::uintptr_t>(loop->text)); sig += sep; }   // (a literal of the generated code)
            if (callable) for (const auto &l : *labels) { sig += l.first; sig += sep; }
        }
        RexxObjectPtr kept = NULLOBJECT;
        if (keep) {
            auto it = interpretCodes->find(sig);
            if (it != interpretCodes->end()) {
                kept = it->second.code;
                if (check) {
                    source = buildSource();
                    if (source != it->second.source) {
                        std::fprintf(stderr, "rx2cpp: INTERPRET helper text differs for one signature:\n--- kept\n%s\n--- now\n%s\n", it->second.source.c_str(), source.c_str());
                        std::abort();
                    }
                }
            }
        }
        if (kept != NULLOBJECT) {
            if (asMethod) rxobj::giveLibrarySecurity(t, (void *)(RexxPackageObject)temps((RexxObjectPtr)t->GetMethodPackage((RexxMethodObject)kept)));
            else rxobj::giveLibrarySecurity(t, (void *)(RexxPackageObject)temps((RexxObjectPtr)t->GetRoutinePackage((RexxRoutineObject)kept)));
            codeObject = EnvObject::adopt((void *)rxobj::pinRef(t, kept));
        }
        else {
        source = buildSource();
        RexxObjectPtr codeClass = temps((RexxObjectPtr)t->FindClass(asMethod ? "METHOD" : "ROUTINE"));
        RexxArrayObject lines = (RexxArrayObject)temps((RexxObjectPtr)t->NewArray(0));
        const std::string text = source;
        std::size_t from = 0;
        while (from <= text.size()) {
            std::size_t nl = text.find('\n', from);
            if (nl == std::string::npos) nl = text.size();
            t->ArrayAppend(lines, temps((RexxObjectPtr)t->NewString(text.data() + from, nl - from)));
            from = nl + 1;
        }
        RexxObjectPtr name = temps((RexxObjectPtr)t->String("INTERPRET"));
        RexxArrayObject made = rxobj::libraryPackage() != NULLOBJECT
            ? (RexxArrayObject)temps((RexxObjectPtr)t->ArrayOfThree(name, (RexxObjectPtr)lines, rxobj::libraryPackage()))
            : (RexxArrayObject)temps((RexxObjectPtr)t->ArrayOfTwo(name, (RexxObjectPtr)lines));
        RexxObjectPtr code = temps(t->SendMessage(codeClass, "NEW", made));
        if (t->CheckCondition()) raisePending(t, "NEW");
        if (asMethod) {
            temps(t->SendMessage0(code, "SETUNGUARDED"));
            if (t->CheckCondition()) raisePending(t, "SETUNGUARDED");
            rxobj::giveLibrarySecurity(t, (void *)(RexxPackageObject)temps((RexxObjectPtr)t->GetMethodPackage((RexxMethodObject)code)));
        }
        else rxobj::giveLibrarySecurity(t, (void *)(RexxPackageObject)temps((RexxObjectPtr)t->GetRoutinePackage((RexxRoutineObject)code)));
        codeObject = EnvObject::adopt((void *)rxobj::pinRef(t, code));
        if (keep) {
            if (interpretCodes->size() >= 512) {   // (a bound)
                for (auto &entry : *interpretCodes) rxobj::unpinRef(t, (void *)entry.second.code);
                interpretCodes->clear();
            }
            interpretCodes->emplace(sig, Kept{rxobj::pinRef(t, code), check ? source : std::string()});
        }
        t->ReleaseLocalReference(code);
        }
    }
    // the code's variables and NUMERIC settings (an array: key, variables, digits, fuzz, form) given back to the activation
    // (a condition that a trap or CATCH clause of BODY took, to be raised in this level: RC and SIGL as that trap or
    // clause set them are not this level's yet - a FINALLY clause on the way to the level's own trap or CATCH sees them
    // as they were, as finallyBeforeTrap runs before the interpreter sets them; the level's trap sets them itself)
    auto applyState = [&](RexxArrayObject result) {
        const bool trapped = capture && t->ArraySize(result) >= 6 && temps(t->ArrayAt(result, 6)) != NULLOBJECT &&
                             temps(t->ArrayAt(result, 6)) != t->Nil();
        auto kept = [&](const std::string &n) { return trapped && (n == "RC" || n == "SIGL"); };
        RexxObjectPtr after = temps(t->ArrayAt(result, 2));
        std::unordered_set<std::string> seen;
        RexxObjectPtr indexes = temps(t->SendMessage0(after, "ALLINDEXES"));
        const std::size_t count = t->ArrayItems((RexxArrayObject)indexes);
        // (three or more: the items by one message, in the order of the indexes, rather than one AT each)
        RexxObjectPtr items = count >= 3 ? temps(t->SendMessage0(after, "ALLITEMS")) : NULLOBJECT;
        for (std::size_t i = 1; i <= count; ++i) {
            RexxObjectPtr nameObj = temps(t->ArrayAt((RexxArrayObject)indexes, i));
            const std::string name = t->ObjectToStringValue(nameObj);
            if (kept(name)) continue;
            if (loop && name.compare(0, 7, "RX2CPPL") == 0) {   // (the loop's own: its passes, how it ended)
                if (name == "RX2CPPLC" || name == "RX2CPPLX") {
                    const std::string v = t->ObjectToStringValue(temps(items != NULLOBJECT ? t->ArrayAt((RexxArrayObject)items, i) : t->SendMessage1(after, "AT", nameObj)));
                    if (name == "RX2CPPLC") loop->passes = std::strtoull(v.c_str(), nullptr, 10);
                    else loop->left = v == "-1";
                }
                continue;
            }
            RexxObjectPtr item = temps(items != NULLOBJECT ? t->ArrayAt((RexxArrayObject)items, i) : t->SendMessage1(after, "AT", nameObj));
            if (shared) {   // (what both had last: the object has it)
                bool same = false;
                for (const auto &o : shared->all) if (o.name == name) same = o.last != NULLOBJECT && o.last == item;
                if (same) { seen.insert(name); continue; }
            }
            else if (!given.empty()) {
                auto was = given.find(name);
                if (was != given.end() && was->second == item) { seen.insert(name); continue; }
            }
            // (the bytes, not a C string: a value may hold '00'x)
            Value v = rxobj::isPlainString(t, item) ? [&] { RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(item));
                                                            return Value::string(std::string(t->StringData(so), t->StringLength(so))); }()
                                                     : EnvObject::adopt((void *)rxobj::pinRef(t, item));
            seen.insert(name);
            if (!name.empty() && name.back() == '.') assignStem(vars, name, std::move(v));
            else set(vars, name, std::move(v));
        }
        for (const std::string &n : names) if (!seen.count(n) && !kept(n)) drop(vars, n);
        if (shared) shared->all.clear();
        if (trapped) {   // (RC and SIGL from the box: SYMBOL() of each (7), then the value of each that was a variable (8, 9))
            RexxObjectPtr p = temps(t->ArrayAt(box, 7));
            if (p != NULLOBJECT) {
                const std::string states = t->ObjectToStringValue(p);
                const char *which[] = {"RC", "SIGL"};
                for (int w = 0; w < 2; ++w) {
                    std::string sym = states.substr(0, states.find(' '));
                    if (w == 1) sym = states.substr(states.find(' ') + 1);
                    if (sym != "VAR") { drop(vars, which[w]); continue; }
                    RexxObjectPtr item = temps(t->ArrayAt(box, 8 + w));
                    if (item == NULLOBJECT) continue;
                    Value v = rxobj::isPlainString(t, item) ? [&] { RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(item));
                                                                    return Value::string(std::string(t->StringData(so), t->StringLength(so))); }()
                                                             : EnvObject::adopt((void *)rxobj::pinRef(t, item));
                    set(vars, which[w], std::move(v));
                }
            }
        }
        {
            const std::string settings = t->ObjectToStringValue(temps(t->ArrayAt(result, 3)));   // "digits fuzz form"
            const std::size_t a = settings.find(' '), b = settings.find(' ', a + 1);
            vars.numeric.digits = std::stoul(settings.substr(0, a));
            vars.numeric.fuzz = std::stoul(settings.substr(a + 1, b - a - 1));
            vars.numeric.engineering = settings.compare(b + 1, std::string::npos, "ENGINEERING") == 0;
        }
    };
    // the stash of the FINALLY clause: given back when the code did not end by its epilogue (RETURN, EXIT, a condition)
    auto applyStash = [&]() {
        if (!stash) return;
        RexxObjectPtr q = temps(t->ArrayAt(box, 3));
        if (q == NULLOBJECT || !t->IsArray(q)) return;
        applyState((RexxArrayObject)q);
    };
    // the string's ADDRESS environments and TRACE setting, when BODY kept them (they changed): given to this level
    bool trapsApplied = false;
    auto finallyLeft = [&]() {
        if (!loop && !trapsApplied && (trapsMarked || !stash)) { trapsApplied = true; if (trapsMarked) applyStringTraps(*callFrame); else applyInterpretTraps(code.bytes.view(), labels, nullptr); }
        if (!stash) return;
        RexxObjectPtr kept = temps(t->ArrayAt(box, 4));
        if (kept == NULLOBJECT) return;
        const std::string current = t->ObjectToStringValue(kept);
        const std::string alternate = t->ObjectToStringValue(temps(t->ArrayAt(box, 5)));
        const std::string trace = t->ObjectToStringValue(temps(t->ArrayAt(box, 6)));
        addressEnvironment() = current;
        alternateEnvironment() = alternate;
        if (trace != traceSetting()) { try { (void)traceSet(Value::string(trace)); } catch (...) {} }
    };
    // 98.953 raised by the helper's FINALLY clause for the string: the compiled clause's line in it
    auto finallyRuleError = [&](const std::string &keyword) { return finallyExitError(keyword.c_str(), ruleLine); };
    std::optional<Value> outcome;
    try {
        RexxObjectPtr r = interpreterHelper(t, temps, helper, "rx2cpp_interpret", body,
            {self, codeObject, EnvObject::adopt((void *)rxobj::pinRef(t, (RexxObjectPtr)argArray))});
        RexxArrayObject out = (RexxArrayObject)r;
        if (callFrame && (callFrame->exit || callFrame->pending)) {   // an EXIT (or RAISE ... EXIT) in an internal routine the string called: it leaves the method
            applyStash(); deliverQueued(); (void)finallyLeft();
            if (callFrame->pending) std::rethrow_exception(callFrame->pending);
            throw MethodExit{*callFrame->exit};
        }
        auto toValue = [&](RexxObjectPtr item) {
            return EnvObject::wrap([&] {
                rxobj::Result res;
                if (rxobj::isPlainString(t, item)) { res.kind = 1; RexxStringObject str = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(item)); res.bytes.assign(t->StringData(str), t->StringLength(str)); }
                else { res.kind = 2; res.obj = (void *)rxobj::pinRef(t, item); }
                return res;
            }());
        };
        RexxObjectPtr item = t->ArraySize(out) >= 2 ? temps(t->ArrayAt(out, 2)) : NULLOBJECT;
        const bool hasValue = item != NULLOBJECT && std::string(t->ObjectToStringValue(temps(t->ArrayAt(out, 1)))) == "1";
        // a RAISE without RETURN in the string (raiseExit): the method, routine or program ends and the condition is
        // raised in its caller, with the EXIT value if there is one
        RexxObjectPtr raised = t->ArraySize(out) >= 3 ? temps(t->ArrayAt(out, 3)) : NULLOBJECT;
        if (stash && raised != NULLOBJECT && raised != t->Nil() && t->IsDirectory(raised)) {
            applyStash(); deliverQueued(); (void)finallyLeft();
            RaiseToCaller r;
            auto entry = [&](const char *name) -> std::optional<Value> {
                RexxObjectPtr o = temps(t->DirectoryAt((RexxDirectoryObject)raised, name));
                if (o == NULLOBJECT || o == t->Nil()) return std::nullopt;
                return toValue(o);
            };
            RexxObjectPtr nameObj = temps(t->DirectoryAt((RexxDirectoryObject)raised, "CONDITION"));
            r.name = nameObj != NULLOBJECT ? t->ObjectToStringValue(nameObj) : "USER";
            r.exitForm = true;
            r.rc = entry("RC"); r.description = entry("DESCRIPTION"); r.additional = entry("ADDITIONAL");
            if (r.description && !r.description->isObject() && r.description->bytes.empty()) r.description.reset();
            if (hasValue) r.result = toValue(item);
            // RAISE HALT / NOMETHOD that nobody traps becomes its error here, with the blocks still active, as a RAISE
            // of the compiled code does (the string runs in this activation: RexxActivation::raiseExit then
            // raiseBecomesError; trunk r13762, bug #2202). It went on to the caller and became the error there.
            raiseBecomesError(r);
            throw r;
        }
        bool exitDoor = false;
        if (stash) {   // the trampoline: the main level's mark says the level returned; no mark is an EXIT
            if (hasValue && t->IsString(item) && returnedMark == t->ObjectToStringValue(item)) {
                item = temps(t->ArrayAt(box, 2));   // (the level's value, if it returned one: RETURN's, or BODY's own marked array, read below)
                if (item == NULLOBJECT) { applyStash(); deliverQueued(); (void)finallyLeft(); return Value(noResult()); }   // RETURN without a value
            }
            else exitDoor = true;
        }
        if (exitDoor && exited) {
            applyStash(); deliverQueued(); (void)finallyLeft();
            exited->exited = true;
            if (hasValue) exited->value = toValue(item);
            return std::nullopt;
        }
        if (!hasValue) { applyStash(); deliverQueued(); (void)finallyLeft(); return Value(noResult()); }   // RETURN / EXIT without a value
        outcome = toValue(item);
    } catch (const SyntaxCondition &raisedError) {
        SyntaxCondition e = raisedError;
        if (stash && internalLevel) e.skipInternalTraps = true;   // (a RAISE without RETURN ended the level: see above)
        applyStash(); (void)finallyLeft();
        if (ruleLine && e.code == "98.953" && !e.substitutions.empty() && !e.substitutions[0].isObject())
            throw finallyRuleError(e.substitutions[0].bytes.str());
        if (e.skipInternalTraps != raisedError.skipInternalTraps) throw e;
        throw;
    } catch (...) {
        applyStash(); (void)finallyLeft();
        throw;
    }
    // normal completion: the epilogue's array, marked with this call's key
    auto *arr = outcome->isObject() ? rx::envOf(outcome->object.get()) : nullptr;
    if (!arr || !t->IsArray((RexxObjectPtr)arr->handle)) { applyStash(); deliverQueued(); (void)finallyLeft(); return outcome; }
    RexxArrayObject result = (RexxArrayObject)arr->handle;
    RexxObjectPtr mark = temps(t->ArrayAt(result, 1));
    if (mark == NULLOBJECT || !t->IsString(mark) || key != t->ObjectToStringValue(mark)) { applyStash(); deliverQueued(); (void)finallyLeft(); return outcome; }
    applyState(result);
    deliverQueued();
    finallyLeft();
    // the condition that the string trapped last is the level's now: by a CATCH clause, or by the SIGNAL ON trap that jumped
    // to a label of the method (the trap is off)
    if (t->ArraySize(result) >= 8) {
        RexxObjectPtr cond = temps(t->ArrayAt(result, 8));
        const ActivationScope *a = ActivationScope::current();
        if (cond != NULLOBJECT && t->IsDirectory(cond) && a && a->traps) {
            RexxObjectPtr by = temps(t->DirectoryAt((RexxDirectoryObject)cond, "INSTRUCTION")), nameObj = temps(t->DirectoryAt((RexxDirectoryObject)cond, "CONDITION"));
            if (by != NULLOBJECT && nameObj != NULLOBJECT) {
                MethodTraps &m = *a->traps;
                const std::string how = t->ObjectToStringValue(by);
                compiledTraceback(cond, nullptr);
                m.has = true; m.name = t->ObjectToStringValue(nameObj); m.instruction = how;
                m.object = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond));
                const int use = how == "SIGNAL" ? m.trapping(m.name, m.find(m.name)) : -1;
                if (use >= 0 && !m.callMode[use]) { m.on[use] = false; m.syncNovalue(); }
            }
        }
    }
    if (t->ArraySize(result) >= 7 && labels) {   // SIGNAL to a label of the method: it goes on there
        RexxObjectPtr target = temps(t->ArrayAt(result, 7));
        const std::string name = target != NULLOBJECT ? t->ObjectToStringValue(target) : std::string();
        for (const auto &l : *labels) if (l.first == name) throw SignalJump{l.second, line};
    }
    if (t->ArraySize(result) >= 6 && temps(t->ArrayAt(result, 6)) != NULLOBJECT && temps(t->ArrayAt(result, 6)) != t->Nil()) {   // a condition the activation traps: raised here
        RexxObjectPtr cond = temps(t->ArrayAt(result, 6));
        RexxObjectPtr nameObj = temps(t->DirectoryAt((RexxDirectoryObject)cond, "CONDITION"));
        const std::string conditionName = nameObj != NULLOBJECT && t->IsString(nameObj) ? t->ObjectToStringValue(nameObj) : std::string("SYNTAX");
        if (ruleLine && conditionName == "SYNTAX") {   // (98.953 of the helper's FINALLY clause, taken by a trap of the level)
            RexxObjectPtr codeObj = temps(t->DirectoryAt((RexxDirectoryObject)cond, "CODE"));
            RexxObjectPtr additional = temps(t->DirectoryAt((RexxDirectoryObject)cond, "ADDITIONAL"));
            if (codeObj != NULLOBJECT && std::string(t->ObjectToStringValue(codeObj)) == "98.953" && additional != NULLOBJECT &&
                t->IsArray(additional) && t->ArrayItems((RexxArrayObject)additional) >= 1)
                throw finallyRuleError(t->ObjectToStringValue(temps(t->ArrayAt((RexxArrayObject)additional, 1))));
        }
        // an error in the string that BODY's own CATCH clause (an internal routine) or SIGNAL ON trap took, and no
        // CATCH clause of the level: an error, as it would be without them
        if (conditionName == "SYNTAX" && !levelTakesSyntax) {
            compiledTraceback(cond, nullptr);
            throw syntaxConditionOf(std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond)));
        }
        compiledTraceback(cond, nullptr);
        throw NotReadyCondition(std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond)), conditionName);
    }
    return std::nullopt;
}
// Can this string run in a rolled loop? Not when a word of it could end the level, change its traps or trace, or name a
// label (an ordinary INTERPRET then); CALL, SIGNAL, functions that are not built in and the like: interpretUsedSymbols.
inline bool interpretStaysInLoop(std::string_view src) {
    static const std::unordered_set<std::string> leaving = {"RETURN", "EXIT", "RAISE", "THROW", "REPLY", "FORWARD", "TRACE", "LEAVE", "ITERATE", "SOURCELINE", ".CONTEXT", "RX2CPP_ROLL"};
    auto symbolChar = [](char c) { return std::isalnum(static_cast<unsigned char>(c)) || c == '.' || c == '_' || c == '!' || c == '?'; };
    std::size_t i = 0;
    const std::size_t n = src.size();
    std::string word;
    while (i < n) {
        const char c = src[i];
        if (c == '\'' || c == '"') { ++i; while (i < n && src[i] != c) ++i; ++i; continue; }
        if (c == ':') return false;
        if ((c == '/' && i + 1 < n && src[i + 1] == '*') || (c == '-' && i + 1 < n && src[i + 1] == '-')) return false;   // (a comment: the other way)
        if (!symbolChar(c)) { ++i; continue; }
        const std::size_t first = i;
        while (i < n && symbolChar(src[i])) ++i;
        if (i - first < 4 || i - first > 11) continue;
        word.assign(src.substr(first, i - first));
        for (char &ch : word) ch = static_cast<char>(std::toupper(static_cast<unsigned char>(ch)));
        if (leaving.count(word) || word.compare(0, 7, "RX2CPPL") == 0) return false;
    }
    return true;
}
// RX2CPP_ROLL(key, clause, entry, string): the string of an INTERPRET in a rolled loop, when it can run there; else the
// loop ends, by the flag that what is interpreted instead sets. A variable the string names that the helper does not have
// yet is handed over first.
inline RexxObjectPtr interpretRoll(RexxCallContext *context, const char *key, int clause, RexxObjectPtr string) {
    InterpretLoop *loop = nullptr;
    Variables *vars = nullptr;
    const InterpretLabels *labels = nullptr;
    for (auto it = InterpretFrame::stack().rbegin(); it != InterpretFrame::stack().rend(); ++it)
        if ((*it)->key == key) { loop = (*it)->loop; vars = (*it)->vars; labels = (*it)->labels; break; }
    if (!loop) throw std::runtime_error("RX2CPP_ROLL outside its loop");
    RexxThreadContext *t = context->threadContext;
    auto stop = [&](Value v) { loop->at = clause; loop->string = std::move(v); return (RexxObjectPtr)context->String("rx2cpplx = 1"); };
    if (!rxobj::isPlainString(t, string)) return stop(EnvObject::adopt((void *)rxobj::pinRef(t, string)));
    RexxStringObject text = t->ObjectToString(string);
    const std::string_view src(t->StringData(text), t->StringLength(text));
    if (loop->lastSafe && src == loop->last) return loop->lastCalls.empty() ? string : (RexxObjectPtr)t->NewString(loop->lastCalls.data(), loop->lastCalls.size());
    std::optional<std::unordered_set<std::string>> used;
    if (interpretStaysInLoop(src)) used = interpretUsedSymbols(src, labels);
    if (!used) return stop(Value::string(std::string(src)));
    rxobj::LocalRefs temps(t);
    std::vector<rxobj::Arg> conv;
    for (const std::string &name : *used) {
        if (!loop->handed.insert(name).second || !interpretVisible(*vars, name)) continue;
        std::optional<Value> stem;
        if (name.back() == '.') stem.emplace(stemArg(*vars, name));
        const Value *v = stem ? &*stem : lookup(*vars, name);
        conv.clear(); EnvObject::convert({*v}, conv);
        context->SetContextVariable(name.c_str(), conv[0].obj ? (RexxObjectPtr)conv[0].obj : temps((RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size())));
        loop->names->push_back(name);
        if (InterpretShared::innermost() && vars->isExposed(name)) {
            InterpretShared &s = *InterpretShared::innermost();
            bool there = false;
            for (const auto &o : s.all) if (o.name == name) there = true;
            if (!there) {
                RexxObjectPtr o = context->GetContextVariable(name.c_str());
                t->DirectoryPut(s.in, o, name.c_str());
                s.add(context, name, o);
            }
        }
    }
    loop->last.assign(src); loop->lastSafe = true;
    std::optional<std::string> calls = interpretStateCalls(src, labels);
    loop->lastCalls = calls ? std::move(*calls) : std::string();
    return loop->lastCalls.empty() ? string : (RexxObjectPtr)t->NewString(loop->lastCalls.data(), loop->lastCalls.size());
}
// The loop runs in the interpreter, to its end or to the clause loop.at; false: it does not (what the loop needs to know
// is only known now: a trap of CALL ON, TRACE, a value with more digits than NUMERIC DIGITS, an object that counts).
inline bool rollLoop(Variables &vars, InterpretLoop &loop, const Value &from, const RolledClauses &clauses,
                     const std::vector<std::optional<Value>> &arguments, const InterpretLabels *labels, std::size_t *line,
                     std::size_t sourceLine, int traceDepth) {
    static const bool off = std::getenv("RX2CPP_NO_ROLL") != nullptr;
    CodeFrame *frame = threadState().frames;
    if (off || !frame || !frame->table || !interpreterHasFinally(rxobj::need())) return false;
    const char letter = traceLetter();
    if (letter == 'A' || letter == 'C' || letter == 'I' || letter == 'L' || letter == 'R') return false;
    for (const auto &c : MethodTraps::armedConditions()) if (c.second) return false;
    if (from.isObject()) return false;
    for (const auto &g : loop.given) {
        if (g.second.isObject()) return false;
        if (std::strcmp(g.first, "RX2CPPLF") == 0 && (g.second.bytes.size() > std::min<std::size_t>(vars.numeric.digits, 9) || g.second.bytes == "0" || g.second.bytes == "1")) return false;
    }
    static thread_local std::unordered_map<const char *, std::optional<std::unordered_set<std::string>>> texts;
    auto known = texts.find(loop.text);
    if (known == texts.end()) known = texts.emplace(loop.text, interpretUsedSymbols(loop.text, labels, true)).first;
    if (!known->second) return false;
    loop.used = &*known->second;
    struct Rolled {
        CodeFrame &f;
        Rolled(CodeFrame &frame, const RolledClauses &c, std::size_t *line) : f(frame) { f.rolled = &c; f.rolledLine = line; }
        ~Rolled() { f.rolled = nullptr; f.rolledLine = nullptr; }
    } rolled(*frame, clauses, line);
    if (interpretInActivation(vars, Value::string(std::string()), arguments, labels, nullptr, 0, 0, nullptr, nullptr, sourceLine, traceDepth, &loop))
        throw std::runtime_error("a loop with INTERPRET left its level");
    return true;
}
// SysFileSystem::canonicalizeName (Unix): ~ is the home directory, a relative name is under the current directory, then
// duplicate and trailing slashes, "." and ".." are removed (whether the file exists or not). The stream table key.
inline std::string qualifyStreamName(const std::string &name) {
    std::string full = name;
    if (!full.empty() && full[0] == '~') {
        const std::size_t slash = full.find('/');
        const std::string user = full.substr(1, slash == std::string::npos ? std::string::npos : slash - 1);
        const char *home = nullptr;
        if (user.empty()) home = std::getenv("HOME");
        else if (struct passwd *pw = getpwnam(user.c_str())) home = pw->pw_dir;
        if (home) full = std::string(home) + (slash == std::string::npos ? std::string() : full.substr(slash));
    }
    if (full.empty() || full[0] != '/') {
        char cwd[4096];
        if (!getcwd(cwd, sizeof cwd)) return name;
        full = std::string(cwd) + "/" + full;
    }
    std::string out = "/";
    std::size_t previousSlash = 0;
    for (std::size_t i = 0; i < full.size(); ++i) {
        const char c = full[i];
        const char next = i + 1 < full.size() ? full[i + 1] : '\0';
        if (c == '/') {
            if (next != '.') previousSlash = out.size() - 1;
            if (out.back() == '/') continue;
            out += c;
        } else if (c == '.' && out.back() == '/') {
            if (next == '\0' || next == '/') continue;
            if (next == '.') {
                const char after = i + 2 < full.size() ? full[i + 2] : '\0';
                if (after == '\0' || after == '/') {
                    ++i;
                    out.resize(previousSlash + 1);
                    while (previousSlash > 0) { if (out[--previousSlash] == '/') break; }
                    continue;
                }
            }
            out += c;
        } else out += c;
    }
    if (out.size() > 1 && out.back() == '/') out.pop_back();
    return out;
}
// The stream built-ins (LINEIN LINEOUT LINES CHARIN CHAROUT CHARS STREAM), as BuiltinFunctions.cpp runs them: the name
// resolves (RexxActivation::resolveStream) to the default .INPUT / .OUTPUT ("" or omitted), STDIN STDOUT STDERR, or the
// stream object of this activation's stream table (made with .Stream~new on first use); the BIF then sends the stream
// method with the arguments given. The QUEUE: name and any call the BIF rejects go to the interpreter's own built-in
// (they do not touch the stream table): its result or exact error.
inline Value streamBif(Variables &vars, const std::string &name, const std::vector<std::optional<Value>> &a) {
    auto delegate = [&]() -> Value {
        auto r = interpreterCall(vars, name, a);
        if (!r) throw std::runtime_error("BIF " + name + ": no result");
        return std::move(*r);
    };
    const std::size_t argc = a.size();
    auto text = [&](std::size_t i) -> std::optional<std::string> {
        if (i >= argc || !a[i]) return std::nullopt;
        return a[i]->bytes.str();
    };
    auto upper = [](std::string v) { for (char &c : v) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c))); return v; };
    for (const auto &slot : a) if (slot && slot->isObject()) return delegate();
    const std::optional<std::string> streamName = text(0);
    if (streamName && upper(*streamName) == "QUEUE:") return delegate();
    // positions and counts must be whole numbers (optional_big_integer); anything else is the interpreter's error
    auto whole = [&](std::size_t i) {
        if (i >= argc || !a[i]) return true;
        RexxDecimal d; const char *err = nullptr;
        if (!tryParseRexxDecimal(*a[i], d, err)) return false;
        if (d.exponent >= 0 || d.coefficient == 0) return true;
        if (-d.exponent > decimalDigits(d.coefficient)) return false;
        return d.coefficient % decimalPow10(-d.exponent) == 0;
    };
    auto &table = ActivationScope::streams();
    std::string fullName;
    auto resolve = [&](bool input, bool add) -> Value {
        fullName = streamName ? *streamName : std::string();
        if (!streamName || streamName->empty()) return envClass(input ? "INPUT" : "OUTPUT");
        const std::string u = upper(*streamName);
        if (u == "STDIN" || u == "STDIN:") return envClass("INPUT");
        if (u == "STDOUT" || u == "STDOUT:") return envClass("OUTPUT");
        if (u == "STDERR" || u == "STDERR:") return envClass("ERROR");
        fullName = qualifyStreamName(*streamName);
        auto it = table.find(fullName);
        if (it != table.end()) return it->second;
        // RexxActivation::resolveStream: a stream not yet open is the security manager's first (STREAM, NAME the
        // qualified name; its STREAM entry, when it gives one, is the stream)
        {
            RexxThreadContext *t = rxobj::need();
            // (the activation's manager: RexxActivation::getEffectiveSecurityManager)
            RexxObjectPtr manager = rxobj::securityManagerObject(t, rxobj::activationSecurity(t));
            if (manager != NULLOBJECT) {
                RexxDirectoryObject args = t->NewDirectory();
                t->DirectoryPut(args, (RexxObjectPtr)t->String(fullName.c_str()), "NAME");
                if (askSecurityManager(t, manager, "STREAM", args)) {
                    // (SecurityManager::checkStreamAccess: the answer is the STREAM entry)
                    RexxObjectPtr given = t->DirectoryAt(args, "STREAM");
                    if (t->CheckCondition()) raisePending(t, "AT");
                    if (given != NULLOBJECT) {
                        Value stream = EnvObject::adopt((void *)rxobj::pinRef(t, given));
                        t->ReleaseLocalReference(given);
                        table.emplace(fullName, stream);
                        return stream;
                    }
                }
            }
        }
        MessageResult made = envClass("STREAM").object->sendMessage("NEW", {Value::string(*streamName)});
        if (!made || !made->isObject()) throw std::runtime_error("cannot create stream " + *streamName);
        if (add) table.emplace(fullName, *made);
        return *made;
    };
    auto send = [&](const Value &stream, const std::string &selector, std::vector<Value> args) -> Value {
        while (!args.empty() && args.back().isObject() && rx::envOf(args.back().object.get()) &&
               static_cast<EnvObject *>(args.back().object.get())->handle == nullptr) args.pop_back();
        return streamSend(stream, selector, args);
    };
    auto arg = [&](std::size_t i) { return i < argc && a[i] ? *a[i] : omittedArgument(); };
    if (rx::eqLit(name, "LINEIN") || rx::eqLit(name, "CHARIN")) {
        if (argc > 3 || !whole(1) || !whole(2)) return delegate();
        Value stream = resolve(true, true);
        if (argc <= 1) return send(stream, name, {});
        if (argc == 2) return send(stream, name, {arg(1)});
        return send(stream, name, {arg(1), arg(2)});
    }
    if (rx::eqLit(name, "LINEOUT") || rx::eqLit(name, "CHAROUT")) {
        if (argc > 3 || !whole(2)) return delegate();
        Value stream = resolve(false, true);
        if (argc == 0) return send(stream, name, {});
        if (argc == 1) {
            Value r = send(stream, name, {});
            if (rx::eqLit(name, "LINEOUT")) table.erase(fullName);   // a close request: removeFileName
            return r;
        }
        if (argc == 2) return send(stream, name, {arg(1)});
        return send(stream, name, {arg(1), arg(2)});
    }
    if (rx::eqLit(name, "LINES")) {
        if (argc > 2) return delegate();
        std::string option = "NORMAL";
        if (auto o = text(1)) { if (o->empty()) return delegate(); option = *o; }
        const char opt = static_cast<char>(std::toupper(static_cast<unsigned char>(option[0])));
        if (opt != 'C' && opt != 'N') return delegate();
        Value stream = resolve(true, true);
        Value r = send(stream, "LINES", {Value::string(option)});
        if (opt == 'N' && !r.isObject()) {
            RexxDecimal d; const char *err = nullptr;
            if (tryParseRexxDecimal(r, d, err)) return Value::string(d.coefficient != 0 ? "1" : "0");
        }
        return r;
    }
    if (rx::eqLit(name, "CHARS")) {
        if (argc > 1) return delegate();
        return send(resolve(true, true), "CHARS", {});
    }
    if (rx::eqLit(name, "STREAM")) {
        if (argc < 1 || argc > 3 || !streamName || streamName->empty()) return delegate();
        char action = 'S';
        if (auto op = text(1)) { if (op->empty()) return delegate(); action = static_cast<char>(std::toupper(static_cast<unsigned char>((*op)[0]))); }
        if (action == 'S' || action == 'D') {
            if (argc > 2) return delegate();
            return send(resolve(true, false), action == 'S' ? "STATE" : "DESCRIPTION", {});
        }
        if (action != 'C' || argc < 3 || !a[2]) return delegate();
        const Value command = *a[2];
        auto hasWord = [&](const char *w) {
            std::istringstream in(upper(command.bytes.str())); std::string t;
            while (in >> t) if (t == w) return true;
            return false;
        };
        if (hasWord("OPEN")) {
            Value stream = resolve(true, true);
            Value r = send(stream, "COMMAND", {command});
            if (r.isObject() || r.bytes.str() != "READY:") table.erase(fullName);
            return r;
        }
        if (hasWord("CLOSE")) {
            Value stream = resolve(true, true);
            Value r = send(stream, "COMMAND", {command});
            table.erase(fullName);
            return r;
        }
        if (hasWord("SEEK") || hasWord("POSITION")) return send(resolve(true, true), "COMMAND", {command});
        return send(resolve(true, false), "COMMAND", {command});
    }
    throw std::runtime_error("not a stream built-in: " + name);
}
// RANDOM([min] [, max] [, seed]) as BUILTIN(RANDOM) and RexxActivation::random run it, on this activation's seed (see
// rx::ActivationScope): the same seeded sequences as interpreted. A call the BIF rejects goes to the interpreter's own
// RANDOM for its exact error (after the seed was set, as there).
inline Value randomBif(Variables &vars, const std::vector<std::optional<Value>> &a) {
    auto delegate = [&]() -> Value {
        auto r = interpreterCall(vars, "RANDOM", a);
        if (!r) throw std::runtime_error("BIF RANDOM: no result");
        return std::move(*r);
    };
    const std::size_t argc = a.size();
    if (argc > 3) return delegate();
    for (const auto &slot : a) if (slot && slot->isObject()) return delegate();
    auto intArg = [&](std::size_t i, std::optional<std::int64_t> &out) -> bool {   // optional_integer
        if (i >= argc || !a[i]) return true;
        RexxDecimal d; const char *err = nullptr;
        std::int64_t v = 0;
        if (!tryParseRexxDecimal(*a[i], d, err) || !oorexxWholeNumber(d, 18, true, v)) return false;
        out = v;
        return true;
    };
    std::optional<std::int64_t> mn, mx, sd;
    if (argc == 2 && !a[0] && !a[1]) { mn = 0; mx = 999; }   // RANDOM(,) is not RANDOM()
    else if (!intArg(0, mn) || !intArg(1, mx)) return delegate();
    if (!intArg(2, sd)) return delegate();
    constexpr std::uint64_t factor = 25214903917ULL, adder = 11ULL;
    std::uint64_t &seed = ActivationScope::randomSeed();
    if (sd) {
        if (*sd < 0) return delegate();
        seed = ~static_cast<std::uint64_t>(*sd);
        for (int i = 0; i < 13; ++i) seed = seed * factor + adder;
    }
    seed = seed * factor + adder;
    std::uint64_t bits = seed;
    std::int64_t minimum = 0, maximum = 999;
    if (mn) {
        if (!mx && !sd) maximum = *mn;
        else if (!mx && sd) minimum = *mn;
        else { minimum = *mn; maximum = *mx; }
    } else if (mx) maximum = *mx;
    if (maximum < minimum || maximum - minimum > 999999999) return delegate();
    if (minimum != maximum) {
        std::uint64_t work = 0;
        for (int i = 0; i < 64; ++i) { work <<= 1; work |= (bits & 1ULL); bits >>= 1; }
        minimum += static_cast<std::int64_t>(work % static_cast<std::uint64_t>(maximum - minimum + 1));
    }
    return Value::number(std::to_string(minimum));
}
// RexxActivation::getTime: the clause's time stamp (SystemInterpreter::getCurrentTime on first use in the clause).
inline ClauseClock &clauseTime() {
    ClauseClock &c = ActivationScope::clock();
    if (!c.valid) {
        if (c.elapsedReset) { c.elapsed = c.utc; c.elapsedReset = false; }   // TIME('R') in an earlier clause
        timeval tv; gettimeofday(&tv, nullptr);
        std::tm local{}; time_t secs = tv.tv_sec; localtime_r(&secs, &local);
        constexpr std::int64_t epochBase = 62135596800LL * 1000000LL;   // 0001-01-01 to 1970-01-01
        c.utc = static_cast<std::int64_t>(tv.tv_sec) * 1000000LL + tv.tv_usec + epochBase;
        c.offset = static_cast<std::int64_t>(local.tm_gmtoff) * 1000000LL;
        c.local = c.utc + c.offset;
        c.valid = true;
    }
    return c;
}
// TIME and DATE (BuiltinFunctions.cpp) on this activation's clock: the elapsed timer here; every other form of the
// current time is formatted by the interpreter's own TIME / DATE from the clause's time stamp (input style 'F'), so
// all the TIME / DATE calls of one clause see the same instant. A conversion (an input time or date) is the
// interpreter's, as are rejected calls.
inline Value timeDateBif(Variables &vars, const std::string &name, const std::vector<std::optional<Value>> &a) {
    auto delegate = [&](const std::vector<std::optional<Value>> &args) -> Value {
        auto r = interpreterCall(vars, name, args);
        if (!r) throw std::runtime_error("BIF " + name + ": no result");
        return std::move(*r);
    };
    for (const auto &slot : a) if (slot && slot->isObject()) return delegate(a);
    if (a.size() > 1) return delegate(a);
    char style = 'N';
    if (!a.empty() && a[0]) {
        if (a[0]->bytes.empty()) return delegate(a);
        style = static_cast<char>(std::toupper(static_cast<unsigned char>(a[0]->bytes[0])));
    }
    ClauseClock &c = clauseTime();
    if (rx::eqLit(name, "TIME") && (style == 'E' || style == 'R')) {
        if (c.elapsed == 0) c.elapsed = c.utc;                               // getElapsed: the first call starts it
        const std::int64_t threshold = c.utc - c.elapsed;
        std::string out = "0";
        if (threshold < 0) c.elapsedReset = true;
        else if (threshold > 0) {
            char work[64];
            std::snprintf(work, sizeof work, "%d.%06d", static_cast<int>(threshold / 1000000LL), static_cast<int>(threshold % 1000000LL));
            out = work;
        }
        if (style == 'R') c.elapsedReset = true;
        return Value::string(out);
    }
    std::vector<std::optional<Value>> args;
    args.push_back(a.empty() ? std::nullopt : a[0]);
    args.push_back(Value::string(std::to_string(c.local)));
    args.push_back(Value::string("F"));
    return delegate(args);
}
// A built-in function of a string that works on the level's state (interpretStateCalls): name is RX2CPP_0_name or
// RX2CPP_1_name, called by the innermost INTERPRET's helper.
inline RexxObjectPtr interpretStateBif(RexxCallContext *context, const char *name, RexxArrayObject given) {
    if (InterpretFrame::stack().empty()) throw std::runtime_error(std::string(name) + " outside its INTERPRET");
    InterpretFrame *frame = InterpretFrame::stack().back();
    RexxThreadContext *t = context->threadContext;
    rxobj::Scope scope(t, frame->self);
    const CodeFrame entryFrame(nullptr, name);
    rxobj::LocalRefs temps(t);
    std::vector<std::optional<Value>> args;
    const std::size_t n = t->ArraySize(given);
    for (std::size_t i = 1; i <= n; ++i) {
        RexxObjectPtr item = temps(t->ArrayAt(given, i));
        if (item == NULLOBJECT) args.emplace_back(std::nullopt);
        else if (rxobj::isPlainString(t, item)) {
            RexxStringObject so = (RexxStringObject)temps((RexxObjectPtr)t->ObjectToString(item));
            args.emplace_back(Value::string(std::string(t->StringData(so), t->StringLength(so))));
        }
        else args.emplace_back(EnvObject::adopt((void *)rxobj::pinRef(t, item)));
    }
    const std::string bif = name + 9;
    if (name[7] == '0') ActivationScope::clock().valid = false;
    std::vector<std::shared_ptr<EnvObject>> raised;
    struct Taker {
        std::vector<std::shared_ptr<EnvObject>> *was = notReadyTaker();
        ~Taker() { notReadyTaker() = was; }
    } taker;
    notReadyTaker() = &raised;
    const InterpretSite *site = frame->site;
    if (bif == "CONDITION" && args.size() > 1) {
        SyntaxCondition c("40.4", "Too many arguments in invocation of CONDITION; maximum expected is 1", false);
        c.substitutions = {Value::string("CONDITION"), Value::string("1")};
        throw c;
    }
    // the condition that the string itself trapped last (CATCH), as the level's for this question
    struct Own {
        MethodTraps *m = nullptr; bool has = false; std::string name, instruction; std::shared_ptr<ObjectDispatch> object;
        void swap() { std::swap(m->has, has); std::swap(m->name, name); std::swap(m->instruction, instruction); std::swap(m->object, object); }
        ~Own() { if (m) swap(); }
    } own;
    if (bif == "CONDITION" || bif == "CONTEXT") if (const ActivationScope *level = ActivationScope::current(); level && level->traps) {
        RexxObjectPtr cond = temps(t->SendMessage0((RexxObjectPtr)context->GetCallerContext(), "CONDITION"));
        if (t->CheckCondition()) t->ClearCondition();
        else if (cond != NULLOBJECT && t->IsDirectory(cond)) {
            auto entry = [&](const char *key) { RexxObjectPtr o = temps(t->DirectoryAt((RexxDirectoryObject)cond, key)); return o != NULLOBJECT ? std::string(t->ObjectToStringValue(o)) : std::string(); };
            own.has = true; own.name = entry("CONDITION"); own.instruction = entry("INSTRUCTION");
            own.object = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, cond));
            compiledTraceback(cond, nullptr);
            own.m = level->traps; own.swap();
        }
    }
    if (!site && (bif == "SOURCELINE" || bif == "CONTEXT")) throw std::runtime_error(bif + " outside its INTERPRET");
    const Value v = bif == "SOURCELINE" ? site->sourceLine(site->lines(site->id), args)
                  : bif == "CONTEXT" ? [&]() -> Value {
                        std::string what = args.empty() || !args[0] ? std::string() : args[0]->bytes.str();   // (.context~name, as written)
                        const std::size_t tilde = what.find('~');
                        if (tilde == std::string::npos) {
                            const Value kept = keptContext(site->make(site->maker));
                            if (auto *c = dynamic_cast<ActivationContext *>(kept.object.get()))
                                c->helper = std::make_shared<EnvObject>((void *)rxobj::pinRef(t, (RexxObjectPtr)context->GetCallerContext()));
                            return kept;
                        }
                        what.erase(0, tilde + 1);
                        what.erase(0, what.find_first_not_of(" \t"));
                        for (char &c : what) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
                        const Value context = what == "PACKAGE" && site->file ? libraryContext(site->file) : site->make(site->maker);
                        MessageResult r = context.object->sendMessage(what, {});
                        return r ? *r : nil();
                    }()
                  : bif == "CONDITION" ? [&]() -> Value {
                        const std::optional<Value> option = args.empty() ? std::nullopt : args[0];
                        const ActivationScope *level = ActivationScope::current();
                        return level && level->traps ? level->traps->condition(option) : noCondition(option);
                    }()
                  : bif == "RANDOM" ? randomBif(*frame->vars, args)
                  : bif == "TIME" || bif == "DATE" ? timeDateBif(*frame->vars, bif, args) : streamBif(*frame->vars, bif, args);
    std::vector<rxobj::Arg> conv;
    EnvObject::convert({v}, conv);
    RexxObjectPtr answer = conv[0].obj ? t->ArrayAt((RexxArrayObject)temps((RexxObjectPtr)t->ArrayOfOne((RexxObjectPtr)conv[0].obj)), 1) : (RexxObjectPtr)t->NewString(conv[0].bytes.data(), conv[0].bytes.size());
    if (!raised.empty()) {
        RexxDirectoryObject cond = (RexxDirectoryObject)raised[0]->handle;
        RexxObjectPtr description = t->DirectoryAt(cond, "DESCRIPTION"), additional = t->DirectoryAt(cond, "ADDITIONAL");
        context->RaiseCondition("NOTREADY", description != NULLOBJECT ? t->ObjectToString(description) : t->NullString(), additional, answer);
    }
    return answer;
}
inline bool streamBifName(const std::string &name) {
    return rx::eqLit(name, "LINEIN") || rx::eqLit(name, "LINEOUT") || rx::eqLit(name, "LINES") || rx::eqLit(name, "CHARIN") || rx::eqLit(name, "CHAROUT") ||
           rx::eqLit(name, "CHARS") || rx::eqLit(name, "STREAM");
}
#endif
}
#endif

#ifdef RX2CPP_HOST_API
#include "rx_native_nine.hpp"
#endif
