#ifndef RX2CPP_COMPOUND_SYMBOLS_HPP
#define RX2CPP_COMPOUND_SYMBOLS_HPP
// Included inside namespace rx, after Value, Variables, get() and set().
// Compound symbol resolution is a language feature, not a BIF.
inline Value sendBinary(const Value &lhs, const std::string &selector, const Value &rhs);
inline Value sendUnary(const std::string &selector, const Value &operand);
inline bool compoundSymbol(const std::string &name) {
    return name.find('.') != std::string::npos;
}
// Resolve a dynamically substituted tail under the current activation's
// variable pool. Each activation uses its own variable pool with EXPOSE redirection.
// (an object as a tail gives its string, with NOSTRING: RexxInternalObject::copyIntoTail, requestString)
inline Value requestString(const Value &v);
inline std::string compoundKey(const Variables &vars, const std::string &symbol) {
    const auto dot = symbol.find('.');
    if (dot == std::string::npos) return symbol;
    std::string key;
    key.reserve(symbol.size() + 16);
    key.append(symbol, 0, dot + 1);
    static thread_local std::string part;
    std::size_t start = dot + 1;
    while (start < symbol.size()) {
        auto end = symbol.find('.', start);
        if (end == std::string::npos) end = symbol.size();
        if (end > start) {
            // A numeric-leading tail is a literal; a symbol-leading tail
            // consults its simple variable. Empty segments stay empty.
            if (symbol[start] >= '0' && symbol[start] <= '9') key.append(symbol, start, end - start);
            else {
                part.assign(symbol, start, end - start);
                if (const Value *resolved = lookup(vars, part)) {
                    if (resolved->isObject()) { const Value held = *resolved; key += requestString(held).bytes; }
                    else key += resolved->bytes;
                } else key += part;   // an unset tail is its name: no NOVALUE for it (only the compound's own)
            }
        }
        if (end == symbol.size()) break;
        key += '.';
        start = end + 1;
    }
    return key;
}
// A stem as an object (ooRexx .Stem). A stem variable stays a flat set of map entries ("S.", "S.TAIL") until the stem
// itself is used as a value (passed as an argument, USE ARG S., S. = stemObject). From then on the variable "S." holds
// a StemObject and every compound access goes to it, so all holders of the object share one stem: element changes made by
// a called method are seen by the caller, while S. = .stem~new in the method only rebinds the method's own variable.
// When the object crosses into the hosted interpreter it becomes a real interpreter stem and the native object forwards
// to it from then on (one source of truth, also for methods running on other threads).
// A short critical section's lock (a stem's elements): uncontended it is one atomic exchange, not a mutex call; a
// waiter yields.
struct SpinLock {
    std::atomic<bool> flag{false};
    void lock() {
        while (flag.exchange(true, std::memory_order_acquire))
            while (flag.load(std::memory_order_relaxed)) std::this_thread::yield();
    }
    void unlock() { flag.store(false, std::memory_order_release); }
};
struct StemObject final : ObjectDispatch {
    std::string name;                                   // e.g. "S." (names the missing element: "S.TAIL")
    std::optional<Value> dflt;
    std::unordered_map<std::string, Value> tails;
    // Elements whose tail is a whole number written plainly ("0", "1", "17": digits, no sign, no leading zero), kept as
    // an array indexed by that number while they stay dense (an index at most denseSlack past the end; beyond, the
    // element goes to tails, where get looks for it too). Same tails, same values: only where they are kept.
    std::vector<std::optional<Value>> dense;
    bool gcFollowed() const override { return true; }
    void gcValues(const std::function<void(const Value &)> &f) const override {
        if (dflt) f(*dflt);
        for (const auto &kv : tails) f(kv.second);
        for (const auto &v : dense) if (v) f(*v);
        if (aliases) for (const auto &a : *aliases) f(Value::fromObject(a.second));
    }
    void gcClear() override {
        std::unique_ptr<Aliases> a; a.swap(aliases);
        std::optional<Value> d; d.swap(dflt);
        std::unordered_map<std::string, Value> t; t.swap(tails);
        std::vector<std::optional<Value>> n; n.swap(dense);
    }
    static constexpr std::size_t denseSlack = 1024, denseMax = std::size_t(1) << 24;
    std::unordered_set<std::string> dropped;            // DROPped elements under a default
    std::shared_ptr<ObjectDispatch> remote;             // interpreter stem, once the object has crossed
    // Elements that EXPOSE shares with another stem (StemClass::expose: PROCEDURE EXPOSE S.K, or a method's EXPOSE S.K):
    // tail -> the stem that holds the element. Such a tail is never in tails or dense here and always in dropped, so the
    // ways that answer from the array or the default alone (withIndex, setIndex) do not see it as theirs.
    typedef std::unordered_map<std::string, std::shared_ptr<StemObject>> Aliases;
    std::unique_ptr<Aliases> aliases;
    std::shared_ptr<StemObject> aliasOf(const std::string &tail) const {
        if (!aliases) return nullptr;
        auto it = aliases->find(tail);
        return it == aliases->end() ? nullptr : it->second;
    }
    void alias(const std::string &tail, std::shared_ptr<StemObject> holder) {
        std::size_t i = 0; const bool d = denseTail(tail, i);
        std::lock_guard<SpinLock> g(lock);
        if (d && i < dense.size()) dense[i].reset();
        tails.erase(tail);
        dropped.insert(tail);
        if (!aliases) aliases.reset(new Aliases);
        aliases->insert_or_assign(tail, std::move(holder));
    }
    // An element with a value of its own (not the default).
    bool own(const std::string &tail) {
        if (aliases) if (auto a = aliasOf(tail)) return a->own(tail);
        if (remote) { auto r = remote->sendMessage("HASINDEX", {Value::string(tail)}); return r && !r->isObject() && r->bytes == "1"; }
        std::size_t i = 0; const bool d = denseTail(tail, i);
        std::lock_guard<SpinLock> g(lock);
        return findLocked(tail, d, i) != nullptr;
    }
    // StemClass::exposeCompoundVariable: the element exists from now on, with the default as its value when it had none
    // (a dropped one stays without).
    void makeElement(const std::string &tail) {
        if (!own(tail) && has(tail)) set(tail, get(tail));
    }
    // The interpreter stem this one became has no such tie: what interpreted code (an INTERPRET string) did to the
    // shared elements there goes to their holder when the routine or method ends (ExposedElements).
    void returnAliases() {
        if (!remote || !aliases) return;
        for (const auto &a : *aliases) {
            auto r = remote->sendMessage("HASINDEX", {Value::string(a.first)});
            if (r && !r->isObject() && r->bytes == "1") { auto v = remote->sendMessage("[]", {Value::string(a.first)}); if (v) a.second->set(a.first, *v); }
            else if (a.second->own(a.first)) a.second->drop(a.first);
        }
    }
    mutable SpinLock lock;
    explicit StemObject(std::string n) : name(std::move(n)) {}
    StemObject *asStem() override { return this; }
    // The array index of a tail written as a plain whole number (at most 8 digits).
    static bool denseTail(const std::string &t, std::size_t &i) {
        const std::size_t n = t.size();
        if (n == 0 || n > 8) return false;
        if (t[0] == '0') { if (n != 1) return false; i = 0; return true; }
        std::size_t v = 0;
        for (char c : t) { if (c < '0' || c > '9') return false; v = v * 10 + static_cast<std::size_t>(c - '0'); }
        i = v; return true;
    }
    // (lock held) the element's slot, or null
    const Value *findLocked(const std::string &tail, bool haveIndex, std::size_t i) const {
        if (haveIndex && i < dense.size() && dense[i]) return &*dense[i];
        if (tails.empty()) return nullptr;
        auto it = tails.find(tail);
        return it == tails.end() ? nullptr : &it->second;
    }
    // (lock held) store an element
    void placeLocked(const std::string &tail, Value v, bool haveIndex, std::size_t i) {
        if (!dropped.empty()) dropped.erase(tail);
        if (haveIndex && i < denseMax && i <= dense.size() + denseSlack) {
            if (i >= dense.size()) dense.resize(i + 1);
            dense[i] = std::move(v);
            if (!tails.empty()) tails.erase(tail);
            return;
        }
        tails.insert_or_assign(tail, std::move(v));
    }
    void place(const std::string &tail, Value v) {   // (no lock: the object is not shared yet)
        std::size_t i = 0; const bool d = denseTail(tail, i);
        placeLocked(tail, std::move(v), d, i);
    }
    // Every element (dense ones with their tail written out), then none left.
    template <typename F> void takeElements(F &&each) {
        for (std::size_t i = 0; i < dense.size(); ++i) if (dense[i]) each(std::to_string(i), *dense[i]);
        for (const auto &t : tails) each(t.first, t.second);
        if (aliases) for (const auto &a : *aliases) if (a.second->own(a.first)) each(a.first, a.second->get(a.first));
        dense.clear(); tails.clear();
    }
    Value get(const std::string &tail) {
        if (aliases && !remote) if (auto a = aliasOf(tail)) return a->get(tail);
        if (remote) { auto r = remote->sendMessage("[]", {Value::string(tail)}); return r ? *r : Value::string(name + tail); }
        std::size_t i = 0; const bool d = denseTail(tail, i);
        std::lock_guard<SpinLock> g(lock);
        if (const Value *v = findLocked(tail, d, i)) return *v;
        if (dflt && !dropped.count(tail)) return *dflt;
        return Value::string(name + tail);
    }
    // f(element value) for an element by array index, without a copy, when the array or the default answers it
    // (under the lock): true; false when the element must be looked up by name.
    template <typename F> bool withIndex(std::size_t i, F &&f) {
        std::lock_guard<SpinLock> g(lock);
        if (i < dense.size() && dense[i]) { f(*dense[i]); return true; }
        if (tails.empty() && dropped.empty() && dflt) { f(*dflt); return true; }
        return false;
    }
    // (V: Value&& moved in, or const Value& copied once, straight into the element)
    template <typename V> void setIndex(std::size_t i, V &&v) {
        {
            std::lock_guard<SpinLock> g(lock);
            // (placeLocked's array case, without writing the tail out: nothing dropped, no element kept by name)
            if (!remote && dropped.empty() && tails.empty() && i < denseMax && i <= dense.size() + denseSlack) {
                if (i >= dense.size()) dense.resize(i + 1);
                dense[i] = std::forward<V>(v);
                return;
            }
        }
        set(std::to_string(i), Value(std::forward<V>(v)));
    }
    // True when the element has a value (its own or the stem default, unless DROPped).
    bool has(const std::string &tail) {
        if (aliases && !remote) if (auto a = aliasOf(tail)) return a->has(tail);
        if (remote) {
            if (own(tail)) return true;
            // (no method of Stem says whether the default answers: an element without a value is its derived name)
            auto v = remote->sendMessage("[]", {Value::string(tail)}), d = remote->sendMessage("[]", {});
            if (!v || v->isObject()) return v.has_value();
            const std::string is = v->bytes.str();
            return is != name + tail && !(d && !d->isObject() && is == d->bytes.str() + tail);
        }
        std::size_t i = 0; const bool d = denseTail(tail, i);
        std::lock_guard<SpinLock> g(lock);
        return findLocked(tail, d, i) || (dflt && !dropped.count(tail));
    }
    void set(const std::string &tail, Value v) {
        if (aliases) if (auto a = aliasOf(tail)) { a->set(tail, v); if (!remote) return; }
        if (remote) { remote->sendMessage("[]=", {std::move(v), Value::string(tail)}); return; }
        std::size_t i = 0; const bool d = denseTail(tail, i);
        std::lock_guard<SpinLock> g(lock);
        placeLocked(tail, std::move(v), d, i);
    }
    // DROP stem.tail: uninitialized even under a stem default.
    void drop(const std::string &tail) {
        if (aliases) if (auto a = aliasOf(tail)) { a->drop(tail); if (!remote) return; }
        if (remote) {
            if (!dropHook() || !dropHook()(*remote, tail)) remote->sendMessage("REMOVE", {Value::string(tail)});
            return;
        }
        std::size_t i = 0; const bool d = denseTail(tail, i);
        std::lock_guard<SpinLock> g(lock);
        if (d && i < dense.size()) dense[i].reset();
        tails.erase(tail);
        if (dflt) dropped.insert(tail);
    }
    // S. = value: new default, every element dropped (same object).
    void reset(Value v) {
        if (remote) { remote->sendMessage("[]=", {std::move(v)}); return; }
        std::lock_guard<SpinLock> g(lock);
        tails.clear(); dense.clear(); dropped.clear(); aliases.reset(); dflt = std::move(v);
    }
    Value defaultValue() {
        if (remote) { auto r = remote->sendMessage("[]", {}); return r ? *r : Value::string(name); }
        std::lock_guard<SpinLock> g(lock);
        return dflt ? *dflt : Value::string(name);
    }
    // The methods that go through all elements (tailArray, allItems, findByValue, items, supplier, toDirectory) do not see
    // the shared ones: in the interpreter such an element only points at the one that has the value. They are sent to a
    // stem without them.
    static bool walksElements(const std::string &selector) {
        static const std::unordered_set<std::string> names{"ALLINDEXES", "ALLITEMS", "HASITEM", "INDEX", "ISEMPTY", "ITEMS", "MAKEARRAY", "SUPPLIER", "TODIRECTORY"};
        return names.count(selector) != 0;
    }
    std::shared_ptr<ObjectDispatch> withoutAliases() {
        if (remote) {
            auto made = remote->sendMessage("COPY", {});
            if (!made || !made->isObject()) return nullptr;
            for (const auto &a : *aliases) made->object->sendMessage("REMOVE", {Value::string(a.first)});
            return made->object;
        }
        auto plain = std::make_shared<StemObject>(name);
        std::lock_guard<SpinLock> g(lock);
        plain->dflt = dflt; plain->tails = tails; plain->dense = dense;
        return plain;
    }
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        if (aliases && walksElements(selector)) if (auto plain = withoutAliases()) return plain->sendMessage(selector, args);
        if (remote) return remote->sendMessage(selector, args);
        auto tailOf = [&](std::size_t from) {
            std::string t;
            for (std::size_t i = from; i < args.size(); ++i) {
                if (args[i].isObject()) throw std::runtime_error("stem index must be a string");
                if (i > from) t += '.';
                t += args[i].bytes;
            }
            return t;
        };
        // (plain: every index a string; the value []= stores may be any object, as in a compound assignment)
        bool plain = true;
        for (std::size_t i = selector == "[]=" ? 1 : 0; i < args.size(); ++i) if (args[i].isObject()) plain = false;
        if (plain) {
            if (selector == "[]") return args.empty() ? defaultValue() : get(tailOf(0));
            if (selector == "[]=" && !args.empty()) {
                if (args.size() == 1) reset(args[0]); else set(tailOf(1), args[0]);
                return std::nullopt;
            }
            // (StemClass::stringValue: its value's string value; an object's is the interpreter's to give, below)
            if (selector == "STRING") { Value v = defaultValue(); if (!v.isObject()) return v; }
            // StemClass::items: the tails with a value of their own (dropped ones have none; the default is not one)
            if (selector == "ITEMS" && args.empty()) {
                std::lock_guard<SpinLock> g(lock);
                std::size_t count = tails.size();
                for (const auto &v : dense) if (v) ++count;
                return Value::string(std::to_string(count));
            }
            // StemClass::hasIndex: an element with a value of its own (not the default); no index: always true
            if (selector == "HASINDEX") {
                if (args.empty()) return Value::string("1");
                return Value::string(own(tailOf(0)) ? "1" : "0");
            }
        }
        // Any other Stem method (AT, PUT, TODIRECTORY, ITEMS, ...) and object indexes: the stem becomes an interpreter
        // stem holding its contents (as when it crosses), and the interpreter's Stem class answers, errors included.
        if (promoteHook()) {
            promoteHook()(*this);
            if (remote) return remote->sendMessage(selector, args);
        }
        if (selector == "STRING") return defaultValue();
        return ObjectDispatch::sendMessage(selector, args);
    }
    bool noMakeString() const override { return true; }   // Stem has STRING, no MAKESTRING
    // Operators: Stem hides the Object comparison methods (s.~hasMethod('==') is 0), so every operator reaches its
    // UNKNOWN, which forwards it to the default value (s. == t. compares two default values; S. || 'x').
    Value sendBinary(const std::string &selector, const Value &rhs) override {
        if (remote) return remote->sendBinary(selector, rhs);
        return rx::sendBinary(defaultValue(), selector, rhs);
    }
    Value sendUnary(const std::string &selector) override {
        if (remote) return remote->sendUnary(selector);
        return rx::sendUnary(selector, defaultValue());
    }
    // DROP of an element of an interpreter stem: it stays without a value under a default, which REMOVE does not do
    // (the object bridge; false: not done).
    static bool (*&dropHook())(ObjectDispatch &, const std::string &) { static bool (*hook)(ObjectDispatch &, const std::string &) = nullptr; return hook; }
    static void (*&promoteHook())(StemObject &) { static void (*hook)(StemObject &) = nullptr; return hook; }
    // True for an interpreter Stem object (set by the object bridge).
    static bool (*&foreignStemHook())(const Value &) { static bool (*hook)(const Value &) = nullptr; return hook; }
    std::string display() const override {
        if (remote) return remote->display();
        std::lock_guard<SpinLock> g(lock);
        if (!dflt) return name;
        return dflt->isObject() ? dflt->object->display() : dflt->bytes.str();
    }
};
inline std::atomic<bool> &stemObjectsInUse() { static std::atomic<bool> used{false}; return used; }
// The StemObject a stem variable is bound to, or null (the common, flat case).
inline StemObject *boundStem(const Variables &vars, const std::string &stem) {
    if (!stemObjectsInUse().load(std::memory_order_relaxed)) return nullptr;
    const Value *v = lookup(vars, stem);
    if (!v || !v->isObject()) return nullptr;
    return dynamic_cast<StemObject *>(v->object.get());
}
// The stem as a value: bind the variable to a StemObject (moving its flat entries into it) and return the object.
inline Value stemArg(Variables &vars, const std::string &stem) {
    Variables &owner = variableOwner(vars, stem);
    // (the stem variable in the pool's frame, or by name; its compound entries are always by name)
    std::optional<Value> *frame = frameEntry(owner, stem);
    const Value *self = nullptr;
    if (frame) { if (*frame) self = &**frame; }
    else { auto it = owner.find(stem); if (it != owner.end()) self = &it->second; }
    if (self && self->isObject() && dynamic_cast<StemObject *>(self->object.get())) return *self;
    auto obj = std::make_shared<StemObject>(stem);
    if (self) obj->dflt = *self;
    for (auto it = owner.begin(); it != owner.end();) {
        if (it->first.size() > stem.size() && it->first.compare(0, stem.size(), stem) == 0) {
            obj->place(it->first.substr(stem.size()), std::move(it->second));
            it = owner.erase(it);
        } else ++it;
    }
    stemObjectsInUse().store(true, std::memory_order_relaxed);
    Value v = Value::fromObject(obj);
    if (frame) { if (*frame) **frame = v; else frame->emplace(v); }
    else owner.insert_or_assign(stem, v);
    return v;
}
// The .STEM class object: NEW([name]) gives a fresh StemObject.
struct StemClassObject final : ObjectDispatch {
    MessageResult sendMessage(const std::string &selector, const std::vector<Value> &args) override {
        if (selector == "NEW" && args.size() <= 1) {
            if (!args.empty() && args[0].isObject()) throw std::runtime_error(".STEM~NEW name must be a string");
            stemObjectsInUse().store(true, std::memory_order_relaxed);
            return Value::fromObject(std::make_shared<StemObject>(args.empty() ? std::string() : args[0].bytes.str()));
        }
        return ObjectDispatch::sendMessage(selector, args);
    }
    std::string display() const override { return "The Stem class"; }
};
inline Value stemClass() { static const Value c = Value::fromObject(std::make_shared<StemClassObject>()); return c; }
// The stem's string value (its default value, or its name): what a built-in function receives for S.
inline Value stemValue(Variables &vars, const std::string &stem) {
    if (StemObject *bound = boundStem(vars, stem)) return bound->defaultValue();
    if (const Value *v = lookup(vars, stem)) return *v;
    return Value::string(stem);
}
// Assignment to the whole stem (S. = value). A stem object rebinds the variable; any other value starts a new stem.
inline void assignStem(Variables &vars, const std::string &stem, Value value) {
    // An interpreter Stem object (S. = .stem~new): the variable shares it, as with a compiled stem object.
    if (value.isObject() && !dynamic_cast<StemObject *>(value.object.get()) && StemObject::foreignStemHook() &&
        StemObject::foreignStemHook()(value)) {
        auto obj = std::make_shared<StemObject>(stem);
        obj->remote = value.object;
        value = Value::fromObject(obj);
    }
    if (value.isObject() && dynamic_cast<StemObject *>(value.object.get())) {
        resetStem(vars, stem);
        stemObjectsInUse().store(true, std::memory_order_relaxed);
        set(vars, stem, std::move(value));
        return;
    }
    // Any other value gives the variable a new stem (verified: after B. = A., A. = 'x' leaves B.'s elements alone):
    // the binding, if any, is replaced by the flat default.
    resetStem(vars, stem);
    set(vars, stem, std::move(value));
}
// USE ARG S.: the argument stem object is shared; a string argument gives a fresh stem with that default.
inline void useStemArgument(Variables &vars, const std::vector<Value> &args, const std::string &stem, std::size_t index) {
    if (index >= args.size()) return;
    const Value &a = args[index];
    if (a.isObject() && dynamic_cast<StemObject *>(a.object.get())) { assignStem(vars, stem, a); return; }
    if (a.isObject()) {
        // An interpreter stem (or other stem-like object) arriving from the hosted tier: share it.
        auto obj = std::make_shared<StemObject>(stem);
        obj->remote = a.object;
        assignStem(vars, stem, Value::fromObject(obj));
        return;
    }
    auto obj = std::make_shared<StemObject>(stem);
    obj->dflt = a;
    assignStem(vars, stem, Value::fromObject(obj));
}
inline Value compoundGet(const Variables &vars, const std::string &key, const char *stem);
// A compound variable read: an element without a value (and no default) is its name (the stem object's name and the
// tail), or NOVALUE with the variable's name when that is trapped (StemClass::evaluateCompoundVariableValue).
inline bool novalueWanted() { const bool *armed = threadState().novalueArmed; return armed && *armed; }
inline Value elementRead(StemObject &stem, const std::string &variable, const std::string &tail) {
    if (novalueWanted() && !stem.has(tail)) raiseNoValue(variable + tail);
    return stem.get(tail);
}
inline Value unsetElement(const std::string &key) {
    if (novalueWanted()) raiseNoValue(key);
    return Value::string(key);
}
inline Value getSymbol(const Variables &vars, const std::string &symbol) {
    if (!compoundSymbol(symbol)) return get(vars, symbol);
    const std::string key = compoundKey(vars, symbol);
    if (symbol.find('.') != symbol.size() - 1 && key.find('.') == key.size() - 1) {   // a tail that resolved to ''
        const std::string stemName = key;
        return compoundGet(vars, key, stemName.c_str());
    }
    if (const Value *v = lookup(vars, key)) return *v;
    const std::string stem = symbol.substr(0, symbol.find('.') + 1);
    if (const Value *v = lookup(vars, stem)) {
        if (key.size() > stem.size() && v->isObject())
            if (auto *bound = dynamic_cast<StemObject *>(v->object.get())) return elementRead(*bound, stem, key.substr(stem.size()));
        return *v;
    }
    if (key.size() > stem.size()) return unsetElement(key);
    return Value::string(key);
}
// Compiled compound access: the derived name is built from literal tails and tail-variable values the caller already
// read (through slots), then looked up once. Same results as getSymbol()/setSymbol() for a name with tails.
struct TailLiteral { const char *text; };
inline void appendTail(std::string &key, const TailLiteral &t) { key += t.text; }
inline void appendTail(std::string &key, const Value &v) {
    if (v.isObject()) {   // (its conversion may run compiled code that builds names of its own in this buffer)
        std::string before = std::move(key);
        const Value held = v;
        before += requestString(held).bytes;
        key = std::move(before);
        return;
    }
    key += v.bytes;
}
template <typename First, typename... Rest>
inline void appendTails(std::string &key, const First &first, const Rest &...rest) {
    appendTail(key, first);
    if constexpr (sizeof...(rest) > 0) { key += '.'; appendTails(key, rest...); }
}
// The derived name, built in a per-thread buffer that keeps its capacity (no allocation per access): valid until the
// next compoundKeyOf on this thread, which is after the lookup or assignment it was built for (a compound's tails are
// simple symbols and constants, read before the name is built).
template <typename... Tails>
inline const std::string &compoundKeyOf(const char *stem, const Tails &...tails) {
    static thread_local std::string key;
    key.clear();
    key += stem;
    appendTails(key, tails...);
    return key;
}
inline Value compoundGet(const Variables &vars, const std::string &key, const char *stem) {
    // An empty tail (S.T with T = ''): the derived name equals the stem's own; the element lives in the stem object.
    if (key.size() == std::strlen(stem)) {
        if (StemObject *bound = boundStem(vars, key)) return elementRead(*bound, key, std::string());
        if (const Value *v = lookup(vars, key)) return *v;   // the stem's default value
        return unsetElement(key);
    }
    if (const Value *v = lookup(vars, key)) return *v;
    if (const Value *v = lookup(vars, std::string(stem))) {
        if (v->isObject())
            if (auto *bound = dynamic_cast<StemObject *>(v->object.get())) return elementRead(*bound, stem, key.substr(std::strlen(stem)));
        return *v;
    }
    return unsetElement(key);
}
inline void compoundSet(Variables &vars, const std::string &key, Value value) {
    // An empty tail: the element must not overwrite the stem's default (same derived name), so the stem becomes an
    // object, which keeps its elements apart from its default.
    if (key.find('.') == key.size() - 1) {
        stemArg(vars, key);
        if (StemObject *bound = boundStem(vars, key)) { bound->set(std::string(), std::move(value)); return; }
    }
    if (stemObjectsInUse().load(std::memory_order_relaxed)) {
        const std::string stem = key.substr(0, key.find('.') + 1);
        if (StemObject *bound = boundStem(vars, stem)) { bound->set(key.substr(stem.size()), std::move(value)); return; }
    }
    set(vars, key, std::move(value));
}
// S.tail with one tail (a symbol's value or a constant), compiled: a stem bound to a stem object keeps tails written
// as plain whole numbers in an array (StemObject::dense), so S.I is an index into it: no derived name, no hash. A stem
// still kept flat is bound to an object at its first S.tail assignment (as when the stem is used as a value: same
// elements, same default), so loops filling a stem use the array from then on. Anything else takes the derived name.
inline bool denseTailValue(const Value &v, std::size_t &i) {
    if (v.isObject()) return false;
    const std::uint32_t m = v.bytes.numCache().meta.load(std::memory_order_acquire);
    if ((m & NumCache::pending) && (m & NumCache::integer)) {   // a number made by arithmetic: written plainly
        const std::int64_t c = v.bytes.numCache().coef.load(std::memory_order_relaxed);
        if (c < 0 || c > 99999999) return false;
        i = static_cast<std::size_t>(c); return true;
    }
    return StemObject::denseTail(v.bytes.str(), i);
}
inline bool denseTailValue(const TailLiteral &t, std::size_t &i) {
    const std::size_t n = std::strlen(t.text);
    if (n == 0 || n > 8) return false;
    return StemObject::denseTail(std::string(t.text, n), i);
}
template <typename T>
inline Value stemGet1(const Value *stemVar, const Variables &vars, const char *stem, const T &tail) {
    if (stemVar && stemVar->isObject())
        if (StemObject *so = stemVar->object->asStem()) {
            std::size_t i = 0;
            if (!so->remote && denseTailValue(tail, i)) {
                std::optional<Value> v;
                if (so->withIndex(i, [&](const Value &is) { v.emplace(is); })) return std::move(*v);
                return elementRead(*so, stem, std::to_string(i));
            }
        }
    return compoundGet(vars, compoundKeyOf(stem, tail), stem);
}
// (V: the value moved in (Value&&), or a literal copied once into the element (const Value&))
template <typename T, typename V>
inline void stemSet1(const Value *stemVar, Variables &vars, const char *stem, const T &tail, V &&value) {
    std::size_t i = 0;
    if (!denseTailValue(tail, i)) { compoundSet(vars, compoundKeyOf(stem, tail), Value(std::forward<V>(value))); return; }
    StemObject *so = stemVar && stemVar->isObject() ? stemVar->object->asStem() : nullptr;
    std::optional<Value> bound;
    if (!so) { bound = stemArg(vars, stem); so = bound->object->asStem(); }
    if (so->remote) { compoundSet(vars, compoundKeyOf(stem, tail), Value(std::forward<V>(value))); return; }
    so->setIndex(i, std::forward<V>(value));
}
// DROP symbol. A stem: the variable gets a new empty stem (no default, no elements; the stem variable still exists, as
// interpreted). A compound: the element is dropped, and stays uninitialized under a stem default.
inline void dropSymbol(Variables &vars, const std::string &symbol) {
    if (!compoundSymbol(symbol)) { drop(vars, symbol); return; }
    if (symbol.find('.') == symbol.size() - 1) {
        resetStem(vars, symbol);
        stemObjectsInUse().store(true, std::memory_order_relaxed);
        set(vars, symbol, Value::fromObject(std::make_shared<StemObject>(symbol)));
        return;
    }
    const std::string key = compoundKey(vars, symbol);
    const std::string stem = key.substr(0, key.find('.') + 1);
    if (StemObject *bound = boundStem(vars, stem)) { bound->drop(key.substr(stem.size())); return; }
    if (lookup(vars, stem)) {   // a stem default: the element needs a tombstone, which the stem object keeps
        stemArg(vars, stem);
        if (StemObject *bound = boundStem(vars, stem)) { bound->drop(key.substr(stem.size())); return; }
    }
    drop(vars, key);
}
// (name) of DROP and EXPOSE (RexxVariableReference::list): every blank-delimited word of the value is a variable name,
// all of them checked before the first is used.
inline std::vector<std::string> variableListNames(const Value &given) {
    const Value list = given.isObject() ? requestString(given) : given;
    const std::string text = list.bytes.str();
    std::vector<std::string> names;
    std::size_t i = 0;
    while (i < text.size()) {
        while (i < text.size() && (text[i] == ' ' || text[i] == '\t')) ++i;
        std::size_t j = i;
        while (j < text.size() && text[j] != ' ' && text[j] != '\t') ++j;
        if (j > i) {
            std::string name = text.substr(i, j - i);
            const auto refuse = [&](const char *code, const std::string &message) {
                SyntaxCondition e(code, message, false);
                e.substitutions.push_back(Value::string(name));
                throw e;
            };
            if (name[0] == '.') refuse("31.3", "Variable symbol must not start with a \".\"; found \"" + name + "\".");
            if (name[0] >= '0' && name[0] <= '9') refuse("31.2", "Variable symbol must not start with a number; found \"" + name + "\".");
            for (char c : name)
                if (!std::isalnum(static_cast<unsigned char>(c)) && c != '.' && c != '!' && c != '?' && c != '_')
                    refuse("20.928", "Symbol expected as an indirect variable name; found \"" + name + "\".");
            for (char &c : name) c = static_cast<char>(std::toupper(static_cast<unsigned char>(c)));
            names.push_back(std::move(name));
        }
        i = j;
    }
    return names;
}
inline void dropList(Variables &vars, const Value &list) {
    for (const std::string &name : variableListNames(list)) dropSymbol(vars, name);
}
// EXPOSE with a compound variable or a (list), which are known only when it runs (RexxActivation::procedureExpose and
// expose): the names one after another, as written ("S.K"; "(L" for (L)). holder: the pool they come from (the
// caller's, the object's). A compound's tails are resolved in the caller (PROCEDURE EXPOSE,
// RexxCompoundVariable::procedureExpose) or in the method itself, with what it has exposed so far
// (RexxCompoundVariable::expose); only that element is shared. A list's value is the new activation's.
// The object, kept while the routine or method runs, hands back what interpreted code did to the shared elements.
struct ExposedElements {
    std::vector<std::shared_ptr<ObjectDispatch>> stems;
    ExposedElements(Variables &vars, Variables &holder, bool method, std::initializer_list<const char *> names) {
        for (const char *n : names) {
            if (*n != '(') { expose(vars, holder, method, n); continue; }
            expose(vars, holder, method, n + 1);
            for (const std::string &name : variableListNames(getSymbol(vars, n + 1))) expose(vars, holder, method, name);
        }
    }
    ExposedElements(const ExposedElements &) = delete;
    ExposedElements &operator=(const ExposedElements &) = delete;
    ~ExposedElements() {
        for (const auto &s : stems) try { s->asStem()->returnAliases(); } catch (...) {}
    }
    void expose(Variables &vars, Variables &holder, bool method, const std::string &name) {
        const std::size_t dot = name.find('.');
        if (dot == std::string::npos || dot == name.size() - 1) { if (!vars.isExposed(name)) vars.exposed.add(name); return; }
        const std::string key = compoundKey(method ? vars : holder, name), stem = key.substr(0, dot + 1), tail = key.substr(dot + 1);
        const Value from = stemArg(holder, stem), to = stemArg(vars, stem);
        from.object->asStem()->makeElement(tail);
        if (from.object == to.object) return;   // (the stem is exposed itself)
        to.object->asStem()->alias(tail, std::static_pointer_cast<StemObject>(from.object));
        stems.push_back(to.object);
    }
};
inline void setSymbol(Variables &vars, const std::string &symbol, Value value) {
    if (!compoundSymbol(symbol)) { set(vars, symbol, std::move(value)); return; }
    // Reassigning an entire stem changes the default and discards all
    // assigned compound entries under it (the ooRexx reset behaviour).
    if (symbol.find('.') == symbol.size() - 1) { assignStem(vars, symbol, std::move(value)); return; }
    compoundSet(vars, compoundKey(vars, symbol), std::move(value));
}
#endif
