/* Copyright (c) 2027 Tom Dyer, Rasen Falcon, Alchemy project. All rights reserved.
 * Made available under the terms of the Common Public License v1.0
 * (CPLv1.0.txt; https://www.oorexx.org/license.html).
 *
 * oodqt_sound.h: sound for ooDialog programs on Linux (v0.46.0).  Plain C++, no Qt.
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.6), 2027-01-01.
 *
 * The calls are those of ooDialog/WASM v0.44.0 (oodialog-web.js), so the layer's Play() and a game find the same thing here:
 *   soundLoad(name, source)            a WAV: a data URL with base64, or a file's path (this renderer only).  Answers its
 *                                      length in ms, or 0 if it cannot be played.  PCM of 8, 16, 24, 32 bits; float of 32, 64.
 *   soundPlay(name, volume, pan, loop) volume 0 to 1, pan -1 (left) to 1, loop 0 or 1.  Answers 1, or 0 for no such name, no
 *                                      device, or 64 sounds already.  One name may sound several times at once.
 *   soundStop(name)                    ends every sound of that name; "" ends them all.  Answers 1.
 *   soundCount(name)                   how many of that name are sounding.
 *
 * The sounds are mixed here, on a thread of their own, into one stream of 48000 frames a second, two floats each.  It goes to
 * the desktop's sound server (libpulse-simple: PulseAudio, and PipeWire, which answers the same calls) or else to ALSA.
 * Both libraries are opened by name when a program first asks, never linked: where they are missing, or no device is there,
 * the renderer works as before and typeof("soundPlay") is "undefined".
 * The stream is closed after five seconds of silence, so a program that played once does not keep the device awake.
 *
 * OODQT_SOUND: "off" no sound; "null" no device, but everything runs in real time as if there were one (the tests);
 * "pulse" or "alsa" that one only; a path ending in .wav: as null, and what would be heard is written there.
 */
#pragma once
#include <dlfcn.h>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <condition_variable>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <list>
#include <map>
#include <memory>
#include <mutex>
#include <string>
#include <thread>
#include <vector>

namespace oodsound {

constexpr int RATE = 48000, BLOCK = 480;               // 10 ms a block
constexpr size_t MOST = 64;                            // sounds at once

/* ---- where the mix goes ---- */
struct Sink {
    virtual ~Sink() {}
    virtual bool write(const float *frames) = 0;       // one block, taken at the speed of the device
};

struct PulseSink : Sink {                              // pulse/simple.h, by name: its types are part of a stable interface
    struct Spec { int format; uint32_t rate; uint8_t channels; };
    struct Attr { uint32_t maxlength, tlength, prebuf, minreq, fragsize; };
    void *lib = nullptr, *s = nullptr;
    void *(*make)(const char *, const char *, int, const char *, const char *, const Spec *, const void *, const Attr *, int *) = nullptr;
    int (*put)(void *, const void *, size_t, int *) = nullptr;
    void (*drop)(void *) = nullptr;
    bool open() {
        lib = dlopen("libpulse-simple.so.0", RTLD_NOW | RTLD_LOCAL); if (!lib) return false;
        make = reinterpret_cast<decltype(make)>(dlsym(lib, "pa_simple_new"));
        put = reinterpret_cast<decltype(put)>(dlsym(lib, "pa_simple_write"));
        drop = reinterpret_cast<decltype(drop)>(dlsym(lib, "pa_simple_free"));
        if (!make || !put || !drop) return false;
        const Spec spec{5, RATE, 2};                   // PA_SAMPLE_FLOAT32LE
        const uint32_t any = ~0u, block = BLOCK * 8;
        const Attr attr{any, block * 4, any, any, any};   // about 40 ms ahead
        int err = 0; s = make(nullptr, "ooDialog", 1, nullptr, "ooDialog", &spec, nullptr, &attr, &err);   // 1: playback
        return s != nullptr;
    }
    bool write(const float *f) override { int err; return put(s, f, BLOCK * 8, &err) >= 0; }
    ~PulseSink() override { if (s) drop(s); }          // the library stays loaded: its threads may outlive a dlclose
};

struct AlsaSink : Sink {
    void *lib = nullptr, *pcm = nullptr;
    int (*open_)(void **, const char *, int, int) = nullptr;
    int (*params)(void *, int, int, unsigned, unsigned, int, unsigned) = nullptr;
    long (*put)(void *, const void *, unsigned long) = nullptr;
    int (*recover)(void *, int, int) = nullptr;
    int (*close_)(void *) = nullptr;
    static void quiet(const char *, int, const char *, int, const char *, ...) {}   // a PC without a device is no error to print
    bool open() {
        lib = dlopen("libasound.so.2", RTLD_NOW | RTLD_LOCAL); if (!lib) return false;
        open_ = reinterpret_cast<decltype(open_)>(dlsym(lib, "snd_pcm_open"));
        params = reinterpret_cast<decltype(params)>(dlsym(lib, "snd_pcm_set_params"));
        put = reinterpret_cast<decltype(put)>(dlsym(lib, "snd_pcm_writei"));
        recover = reinterpret_cast<decltype(recover)>(dlsym(lib, "snd_pcm_recover"));
        close_ = reinterpret_cast<decltype(close_)>(dlsym(lib, "snd_pcm_close"));
        auto errors = reinterpret_cast<int (*)(decltype(&quiet))>(dlsym(lib, "snd_lib_error_set_handler"));
        if (!open_ || !params || !put || !recover || !close_) return false;
        if (errors) errors(&quiet);
        if (open_(&pcm, "default", 0, 0) < 0) { pcm = nullptr; return false; }
        return params(pcm, 14, 3, 2, RATE, 1, 60000) >= 0;   // FLOAT_LE, interleaved, 60 ms
    }
    bool write(const float *f) override {
        for (long left = BLOCK; left > 0;) {
            long n = put(pcm, f, (unsigned long)left);
            if (n < 0) { if (recover(pcm, (int)n, 1) < 0) return false; continue; }
            left -= n; f += n * 2;
        }
        return true;
    }
    ~AlsaSink() override { if (pcm) close_(pcm); }
};

struct NullSink : Sink {                               // the tests: real time without a device, and a record of it if asked
    std::chrono::steady_clock::time_point next = std::chrono::steady_clock::now();
    FILE *file = nullptr; uint32_t bytes = 0;
    explicit NullSink(const std::string &path) {
        if (path.empty()) return;
        file = fopen(path.c_str(), "r+b");             // a second stream of the same program goes on where the first ended
        if (file) { fseek(file, 0, SEEK_END); bytes = (uint32_t)std::max(0L, ftell(file) - 44); }
        else { file = fopen(path.c_str(), "w+b"); if (file) head(); }
    }
    void head() {
        unsigned char h[44] = {'R','I','F','F',0,0,0,0,'W','A','V','E','f','m','t',' ',16,0,0,0,1,0,2,0};
        auto put = [&](int at, uint32_t v, int n) { for (int i = 0; i < n; ++i) h[at + i] = (v >> (8 * i)) & 255; };
        put(4, 36 + bytes, 4); put(24, RATE, 4); put(28, RATE * 4, 4); put(32, 4, 2); put(34, 16, 2); memcpy(h + 36, "data", 4); put(40, bytes, 4);
        fseek(file, 0, SEEK_SET); fwrite(h, 1, 44, file); fseek(file, 0, SEEK_END);
    }
    bool write(const float *f) override {
        if (file) for (int i = 0; i < BLOCK * 2; ++i) { const int v = (int)std::lround(f[i] * 32767); fputc(v & 255, file); fputc((v >> 8) & 255, file); bytes += 2; }
        next += std::chrono::milliseconds(10); std::this_thread::sleep_until(next); return true;
    }
    ~NullSink() override { if (file) { head(); fclose(file); } }
};

inline std::unique_ptr<Sink> openSink() {
    const char *e = getenv("OODQT_SOUND"); const std::string want = e ? e : "";
    if (want == "off") return nullptr;
    if (want == "null") return std::make_unique<NullSink>("");
    if (want.size() > 4 && want.compare(want.size() - 4, 4, ".wav") == 0) return std::make_unique<NullSink>(want);
    if (want != "alsa") { auto p = std::make_unique<PulseSink>(); if (p->open()) return p; }
    if (want != "pulse") { auto a = std::make_unique<AlsaSink>(); if (a->open()) return a; }
    return nullptr;
}

/* Opening can wait for ever: PipeWire without a session manager or a device takes the stream and never answers.  So it is done
 * on a thread of its own, given two seconds; one that comes later is closed again. */
inline std::unique_ptr<Sink> openInTime(bool &stuck) {
    struct Try { std::mutex lock; std::condition_variable wake; std::unique_ptr<Sink> sink; bool done = false, late = false; };
    auto t = std::make_shared<Try>();
    std::thread([t] {
        auto s = openSink(); std::lock_guard<std::mutex> g(t->lock);
        t->done = true; if (!t->late) t->sink = std::move(s);
        t->wake.notify_all();
    }).detach();
    std::unique_lock<std::mutex> g(t->lock);
    if (!t->wake.wait_for(g, std::chrono::seconds(2), [&] { return t->done; })) { t->late = true; stuck = true; return nullptr; }
    return std::move(t->sink);
}

/* ---- a WAV ---- */
struct Wave { int channels = 0, rate = 0; size_t frames = 0; std::vector<float> data; };   // channels: 1 or 2

inline std::string fromBase64(const std::string &s, size_t at) {
    std::string out; out.reserve((s.size() - at) * 3 / 4); uint32_t bits = 0; int n = 0;
    for (; at < s.size(); ++at) {
        const char c = s[at]; int v;
        if (c >= 'A' && c <= 'Z') v = c - 'A'; else if (c >= 'a' && c <= 'z') v = c - 'a' + 26; else if (c >= '0' && c <= '9') v = c - '0' + 52;
        else if (c == '+') v = 62; else if (c == '/') v = 63; else if (c == '=') break; else if (isspace((unsigned char)c)) continue; else return "";
        bits = bits << 6 | (uint32_t)v; n += 6;
        if (n >= 8) { n -= 8; out += (char)(bits >> n & 255); }
    }
    return out;
}

inline std::shared_ptr<Wave> readWave(const std::string &b) {
    const auto *u = reinterpret_cast<const unsigned char *>(b.data()); const size_t n = b.size();
    auto num = [&](size_t p, int k) { uint32_t v = 0; for (int i = k; i-- > 0;) v = v << 8 | u[p + i]; return v; };
    if (n < 12 || b.compare(0, 4, "RIFF") || b.compare(8, 4, "WAVE")) return nullptr;
    int kind = 0, ch = 0, bits = 0; uint32_t rate = 0; size_t data = 0, size = 0;
    for (size_t p = 12; p + 8 <= n;) {
        const size_t len = num(p + 4, 4), at = p + 8;
        if (!b.compare(p, 4, "fmt ") && at + 16 <= n) {
            kind = (int)num(at, 2); if (kind == 0xFFFE && len >= 26 && at + 26 <= n) kind = (int)num(at + 24, 2);
            ch = (int)num(at + 2, 2); rate = num(at + 4, 4); bits = (int)num(at + 14, 2);
        }
        if (!b.compare(p, 4, "data")) { data = at; size = std::min(len, n - at); break; }
        p = at + len + (len & 1);
    }
    const int step = bits / 8;
    if (!data || ch < 1 || ch > 32 || rate < 3000 || rate > 384000 || bits % 8) return nullptr;
    if (!(kind == 1 && step >= 1 && step <= 4) && !(kind == 3 && (step == 4 || step == 8))) return nullptr;
    auto w = std::make_shared<Wave>(); w->channels = std::min(ch, 2); w->rate = (int)rate; w->frames = size / (size_t)(step * ch);
    if (!w->frames) return nullptr;
    w->data.resize(w->frames * (size_t)w->channels);
    for (size_t i = 0; i < w->frames; ++i) for (int c = 0; c < w->channels; ++c) {
        const size_t p = data + (i * (size_t)ch + (size_t)c) * (size_t)step; double v = 0;
        if (kind == 3) { if (step == 4) { float f; memcpy(&f, u + p, 4); v = f; } else memcpy(&v, u + p, 8); if (!std::isfinite(v)) v = 0; }
        else if (step == 1) v = (u[p] - 128) / 128.0;
        else v = (double)(int32_t)(num(p, step) << (32 - 8 * step)) / 2147483648.0;
        w->data[i * (size_t)w->channels + (size_t)c] = (float)v;
    }
    return w;
}

/* ---- the mixer ---- */
struct Voice { std::string name; std::shared_ptr<Wave> w; double at = 0; bool loop = false; float ll = 0, lr = 0, rl = 0, rr = 0; };   // lr: of the left channel, to the right side

struct Player {
    std::mutex lock; std::condition_variable wake;
    std::map<std::string, std::shared_ptr<Wave>> waves; std::list<Voice> voices;
    std::unique_ptr<Sink> sink; std::thread thread; bool running = false, ending = false, gone = true, stuck = false; int known = -1;   // known: is there a device? -1 not asked

    bool ready() {                                     // under lock: a stream is open and its thread runs
        if (ending) return false;
        if (running) return true;
        if (thread.joinable()) thread.join();          // the last one ended after its silence; it does not need the lock any more
        if (stuck) return false;                       // no second wait for a server that did not answer; one that refused at once may be asked again
        sink = openInTime(stuck); known = sink ? 1 : 0; if (!sink) return false;
        running = true; gone = false; thread = std::thread([this] { run(); });
        return true;
    }
    bool available() {
        std::lock_guard<std::mutex> g(lock);
        if (known < 0) ready();
        return known == 1;
    }
    void run() {
        std::vector<float> mix(BLOCK * 2); int silent = 0; bool good = true;
        for (;;) {
            std::fill(mix.begin(), mix.end(), 0.f);
            {
                std::lock_guard<std::mutex> g(lock);
                silent = voices.empty() ? silent + 1 : 0;
                if ((ending && (!voices.empty() || silent > 8)) || !good || silent > 500) { if (!good) voices.clear(); running = false; break; }
                for (auto v = voices.begin(); v != voices.end();) v = add(*v, mix.data()) ? std::next(v) : voices.erase(v);
            }
            for (float &f : mix) f = std::min(1.f, std::max(-1.f, f));
            good = sink->write(mix.data());
        }
        sink.reset();                                  // ready() joins this thread before it makes another
        { std::lock_guard<std::mutex> g(lock); gone = true; } wake.notify_all();
    }
    static bool add(Voice &v, float *out) {            // false: it has ended
        const Wave &w = *v.w; const double step = (double)w.rate / RATE;
        for (int i = 0; i < BLOCK; ++i, v.at += step) {
            if (v.at >= (double)w.frames) { if (!v.loop) return false; v.at = std::fmod(v.at, (double)w.frames); }
            const size_t a = (size_t)v.at, b = a + 1 < w.frames ? a + 1 : v.loop ? 0 : a; const float t = (float)(v.at - (double)a);
            const int c = w.channels; const float *d = w.data.data();
            const float l = d[a * c] + (d[b * c] - d[a * c]) * t, r = c == 1 ? 0 : d[a * c + 1] + (d[b * c + 1] - d[a * c + 1]) * t;
            out[i * 2] += l * v.ll + r * v.rl; out[i * 2 + 1] += l * v.lr + r * v.rr;
        }
        return true;
    }
    std::string load(const std::string &name, const std::string &source) {
        std::string bytes;
        if (!source.compare(0, 5, "data:")) { const size_t c = source.find(','); if (c != std::string::npos) bytes = fromBase64(source, c + 1); }
        else if (FILE *f = fopen(source.c_str(), "rb")) { char buf[65536]; for (size_t k; (k = fread(buf, 1, sizeof buf, f)) > 0;) bytes.append(buf, k); fclose(f); }
        auto w = readWave(bytes);
        std::lock_guard<std::mutex> g(lock);
        if (!w) { waves.erase(name); return "0"; }
        waves[name] = w; return std::to_string(std::max(1L, std::lround((double)w->frames * 1000 / w->rate)));
    }
    static double number(const std::string &s, double lo, double hi, double d) {
        char *end = nullptr; const double v = strtod(s.c_str(), &end);
        return s.empty() || end == s.c_str() || !std::isfinite(v) ? d : std::min(hi, std::max(lo, v));
    }
    bool play(const std::string &name, const std::string &volume, const std::string &pan, bool loop) {
        std::lock_guard<std::mutex> g(lock);
        auto w = waves.find(name); if (w == waves.end() || voices.size() >= MOST || !ready()) return false;
        const double vol = number(volume, 0, 1, 1), p = number(pan, -1, 1, 0), q = std::acos(0.0);   // q: a quarter turn
        Voice v; v.name = name; v.w = w->second; v.loop = loop;
        if (v.w->channels == 1) { v.ll = (float)(vol * std::cos((p + 1) / 2 * q)); v.lr = (float)(vol * std::sin((p + 1) / 2 * q)); }   // as the browser's stereo panner
        else if (p <= 0) { v.ll = (float)vol; v.rl = (float)(vol * std::cos((p + 1) * q)); v.rr = (float)(vol * std::sin((p + 1) * q)); }
        else { v.rr = (float)vol; v.ll = (float)(vol * std::cos(p * q)); v.lr = (float)(vol * std::sin(p * q)); }
        voices.push_back(v); return true;
    }
    void stop(const std::string &name) { std::lock_guard<std::mutex> g(lock); voices.remove_if([&](const Voice &v) { return name.empty() || v.name == name; }); }
    size_t count(const std::string &name) { std::lock_guard<std::mutex> g(lock); return (size_t)std::count_if(voices.begin(), voices.end(), [&](const Voice &v) { return v.name == name; }); }
    void end() {                                       // the program ends: a sound that goes on is cut, as on Windows; one that is over is heard to its last 80 ms
        std::unique_lock<std::mutex> g(lock); ending = true;
        const bool over = wake.wait_for(g, std::chrono::milliseconds(1500), [this] { return gone; }); g.unlock();
        if (!thread.joinable()) return;
        if (over) thread.join(); else thread.detach(); // a device that takes nothing any more must not hold the program (the library is linked nodelete, so the thread's code stays)
    }
};

inline Player &player() { static Player *p = new Player; return *p; }   // never destroyed: end() stops its thread

/* a call from Rexx, on its own thread: false if the name is none of these.  payload: the arguments with a 1F between them */
inline bool call(const std::string &n, const std::string &payload, std::string &out) {
    if (n.compare(0, 5, "sound")) return false;
    std::vector<std::string> a; for (size_t p = 0;;) { const size_t q = payload.find('\x1f', p); a.push_back(payload.substr(p, q == std::string::npos ? q : q - p)); if (q == std::string::npos) break; p = q + 1; }
    a.resize(std::max<size_t>(a.size(), 4));
    if (n == "soundHere") out = player().available() ? "1" : "0";
    else if (n == "soundLoad") out = player().load(a[0], a[1]);
    else if (n == "soundPlay") out = player().play(a[0], a[1], a[2], a[3] == "1") ? "1" : "0";
    else if (n == "soundStop") { player().stop(a[0]); out = "1"; }
    else if (n == "soundCount") out = std::to_string(player().count(a[0]));
    else return false;
    return true;
}

}  // namespace oodsound
