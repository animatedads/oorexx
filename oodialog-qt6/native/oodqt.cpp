/*----------------------------------------------------------------------------*/
/*                                                                            */
/* Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.                */
/* All rights reserved.                                                       */
/*                                                                            */
/* This program and the accompanying materials are made available under       */
/* the terms of the Common Public License v1.0 which accompanies this         */
/* distribution. A copy is also available at the following address:           */
/* https://www.oorexx.org/license.html                                        */
/*                                                                            */
/* Redistribution and use in source and binary forms, with or                 */
/* without modification, are permitted provided that the following            */
/* conditions are met:                                                        */
/*                                                                            */
/* Redistributions of source code must retain the above copyright             */
/* notice, this list of conditions and the following disclaimer.              */
/* Redistributions in binary form must reproduce the above copyright          */
/* notice, this list of conditions and the following disclaimer in            */
/* the documentation and/or other materials provided with the distribution.   */
/*                                                                            */
/* Neither the name of Rexx Language Association nor the names                */
/* of its contributors may be used to endorse or promote products             */
/* derived from this software without specific prior written permission.      */
/*                                                                            */
/* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS        */
/* "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT          */
/* LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS          */
/* FOR A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT   */
/* OWNER OR CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL,      */
/* SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED   */
/* TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA,        */
/* OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY     */
/* OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING    */
/* NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS         */
/* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.               */
/*                                                                            */
/*----------------------------------------------------------------------------*/
/* oodqt.cpp -- the Qt6 renderer behind ooDialog's oodWeb.cls, on Linux.
 *
 * Architecture: Tom Dyer.  Coding: Claude (Opus 5.5), 2026-11-14.
 *
 * Upstream ooDialog's Rexx classes run unchanged; oodWeb.cls (Claude
 * (Fable 5.2)) answers their native entry points and reaches a renderer
 * through one object with 15 messages.  In the browser that object is the
 * page runtime oodialog-web.js; here it is this library, reached from
 * Rexx through two routines of the ooRexx native API:
 *
 *   oodqt_call(name, payload) -> string   one renderer message
 *   oodqt_next(ms)            -> string   run Qt up to ms; one queued event or ""
 *
 * Fields are separated by 0x1F, records by 0x1E.  Events are
 * "key 1F kind 1F id 1F code 1F extra", the arguments oodWeb's pageEvent
 * takes.  Rexx is only ever called back through oodqt_next's return value,
 * so nothing re-enters the interpreter from a Qt signal.
 *
 * Behaviour follows oodialog-web.js where it defines it (dialog units,
 * subscriptions, ops, Win32 messages).  The steps player
 * (OODQT_STEPS=file) drives the same .steps files as the browser harness.
 */
#include <oorexxapi.h>

#include "oodqt_sound.h"
#include <QApplication>
#include <QButtonGroup>
#include <QCheckBox>
#include <QComboBox>
#include <QDateTimeEdit>
#include <QCalendarWidget>
#include <QTableView>
#include <QTextCharFormat>
#include <QJsonDocument>
#include <QJsonArray>
#include <QJsonObject>
#include <QSlider>
#include <QStyledItemDelegate>
#include <QWindow>
#include <QStyleHints>
#include <QScrollBar>
#include <QStyleOptionSlider>
#include <QStylePainter>
#include <QPainter>
#include <QListView>
#include <QPainterPath>
#include <QImage>
#include <QPixmap>
#include <QPixmapCache>
#include <QIcon>
#include <QToolButton>
#include <QTreeWidgetItemIterator>
#include <QBuffer>
#include <QImageReader>
#include <QTextBlock>
#include <QTextLayout>
#include <QColorSpace>
#include <QGraphicsOpacityEffect>
#include <QHBoxLayout>
#include <QVBoxLayout>
#include <QDialog>
#include <QDir>
#include <QElapsedTimer>
#include <QEventLoop>
#include <QFile>
#include <QFontMetrics>
#include <QFrame>
#include <QGroupBox>
#include <QKeyEvent>
#include <QLabel>
#include <QLineEdit>
#include <QListWidget>
#include <QMenu>
#include <QMenuBar>
#include <QMessageBox>
#include <QMouseEvent>
#include <QPlainTextEdit>
#include <QProgressBar>
#include <QPushButton>
#include <QRadioButton>
#include <QRegularExpressionValidator>
#include <QScreen>
#include <QTextStream>
#include <QTabBar>
#include <QTreeWidget>
#include <QHeaderView>
#include <QCollator>
#include <QSet>
#include <QThread>
#include <QTimer>
#include <QFileInfo>
#include <QDropEvent>
#include <QMimeData>
#include <QClipboard>
#include <QStyleOptionButton>
#include <QStylePainter>
#include <QPointer>
#include <QCursor>
#include <QDateTime>
#include <QVBoxLayout>
#include <QPrinter>
#include <QPrintDialog>
#include <QDesktopServices>
#include <QStandardPaths>
#include <QProcess>
#include <QScrollArea>
#include <QFileDialog>
#include <QMessageBox>
#include <QDir>
#include <QUrl>

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <condition_variable>
#include <atomic>
#include <deque>
#include <functional>
#include <algorithm>
#include <mutex>
#include <thread>
#include <map>
#include <memory>
#include <set>
#include <vector>

namespace {

const QChar FS(0x1F);
const QChar RS(0x1E);

/* oodWeb.cls hands colours over in CSS form: "#rrggbb", a name, or
 * "rgb(r,g,b)" / "rgba(r,g,b,a)" (colorOf for COLORREFs).  QColor(QString)
 * reads the first two only, so the functional forms are parsed here. */
QColor cssColor(const QString &s)
{
    const QString t = s.trimmed();
    const int open = t.indexOf('('), close = t.lastIndexOf(')');
    if (open > 0 && close > open) {
        const QString fn = t.left(open).trimmed().toLower();
        if (fn == "rgb" || fn == "rgba") {
            const QStringList v = t.mid(open + 1, close - open - 1).split(QRegularExpression("[,\\s/]+"), Qt::SkipEmptyParts);
            auto chan = [&](int i) { const QString x = v.value(i).trimmed(); return x.endsWith('%') ? qRound(x.chopped(1).toDouble() * 2.55) : x.toInt(); };
            QColor c(qBound(0, chan(0), 255), qBound(0, chan(1), 255), qBound(0, chan(2), 255));
            if (v.size() > 3) { const QString a = v.at(3).trimmed(); c.setAlphaF(qBound(0.0, a.endsWith('%') ? a.chopped(1).toDouble() / 100 : a.toDouble(), 1.0)); }
            return c;
        }
    }
    return QColor(t);
}

/* List-view, tree-view and tab: data models that mirror oodialog-web.js's
 * (c.cols/c.rows, c.nodes/c.roots, c.tabs), with Qt widgets rendered from them. */
/* Custom draw (v0.22.0): a list-view's or tree-view's rows in view are sent to the program ('CD' id ROWS),
 * one question at a time; its answer (cd.paint) colours them until the next answer for them. */
struct Dlg;
struct CdState { Dlg *dlg = nullptr; int id = 0; bool busy = false, again = false; QTimer *timer = nullptr; };
struct CdPaint { int col = -1; QString fg, bg, font; };
struct LvCol { QString text; double w = 50; QString fmt = "left"; };
/* Image lists (oodialog-wasm v0.30.0): a control's lists NORMAL, SMALL, STATE, each a row per picture of [image,
 * x, y, width, height], the part of a named image to show (an image list is often one bitmap of many). */
struct IconCell { QString image; int x = 0, y = 0, w = 16, h = 16; QString mask; };   // mask: "r,g,b" drawn transparent (addMasked, v0.32.0)
struct IconLists { std::map<QString, std::vector<IconCell>> lists; };
struct LvRow { QStringList cells; bool sel = false, chk = false; int uid = 0; std::vector<CdPaint> cd; int icon = -1; int simg = 0; };   // simg: the state image index, 0 none (v0.32.0)
struct Lv {
    std::vector<LvCol> cols;
    std::vector<LvRow> rows;
    int focusIdx = -1, uid = 0, anchor = -1;
    bool single = false, dirty = false, rendering = false;
    QString view = "ICON";
    QSet<QString> ex;
    QTreeWidget *w = nullptr;
    CdState cd;
    std::shared_ptr<IconLists> il = std::make_shared<IconLists>();
    QListView *iv = nullptr;                              // v0.32.0: the ICON, SMALLICON and LIST views, over w, on its model and selection
    bool pressing = false;                                // v0.18.1: a mouse button is down on it (ItemEvents): Qt's current-row changes then are not keys
};
struct TvNode { int h = 0; QString text; int parent = 0; std::vector<int> kids; bool open = false, bold = false; bool painted = false; CdPaint cd; int img = -1, simg = -1; int state = 0; };   // state: picture of the STATE list, 0 none (v0.32.0)
struct Tv {
    std::map<int, TvNode> nodes;
    std::vector<int> roots;
    int nextH = 0, selH = 0;
    bool dirty = false, rendering = false;
    QTreeWidget *w = nullptr;
    CdState cd;
    std::shared_ptr<IconLists> il = std::make_shared<IconLists>();
    int dropH = 0;                                        // v0.33.0: the item drawn as a drop target (TVM_SELECTITEM TVGN_DROPHILITE), 0 none
    bool pressing = false; int pressSel = 0;              // v0.18.1: a press selects on release, unless a drag began (as the page; Qt selects on press)
    QElapsedTimer selSince;                               // since the selection last changed: a click on an item selected before it edits its label
};
struct Mc;
struct TabC { QStringList tabs; int cur = -1; bool rendering = false; QTabBar *bar = nullptr; QWidget *box = nullptr; int minTab = -1; std::vector<int> raPages; std::vector<int> imgs; std::shared_ptr<IconLists> il = std::make_shared<IconLists>(); };   // imgs: each tab's picture   // raPages: pagedTab's dialogs

struct Ctl {
    int id = 0;
    QString kind, opts, rawText;
    QWidget *el = nullptr;     // the placed widget
    QWidget *main = nullptr;   // the widget that takes input
    bool modified = false;
    int group = 0;
    std::shared_ptr<Lv> lv;
    std::shared_ptr<Tv> tv;
    std::shared_ptr<TabC> tab;
    std::shared_ptr<Mc> mc;                                       // a month calendar
    std::shared_ptr<struct Stb> stb;                              // a status bar
    std::shared_ptr<struct Tb> tb;                                // a tool bar
    std::shared_ptr<struct Rb> rb;                                // a re-bar
    int lo = 0, hi = 100, pos = 0, page = 20, line = 1, buddy = 0;   // track bar and up-down
    std::vector<std::pair<int, int>> accel{{0, 1}, {2, 5}, {5, 20}};   // v0.21.0: an up-down's acceleration rows, seconds and increment (UDM_SETACCEL)
    bool buddyInt = false, wrap = false;
    QDateTime when;                                               // date-time picker: the part not shown is kept
    QString bmp;                                                  // a bitmap button's or image's key
    QString bmpDis;                                               // its disabled picture
    int parentCtl = 0;                                            // setParent: shown on, and placed in, this control
    QList<int> tabStops;                                          // a list box's tab stops, in pixels
    bool bmpStretch = false, bmpAt = false;                      // STRETCH; setBitmapPosition was used
    int bmpX = 0, bmpY = 0;
};

class OodDialog;

/* ResizingAdmin (oodResizableDialog.cpp), as oodialog-web.js v0.17.0 does it: each edge of each control is
 * pinned to an edge of the dialog or of another control.  type S stationary, P proportional, ML my left
 * (a right edge), MT my top (a bottom edge); edge LEFT TOP RIGHT BOTTOM XCENTER YCENTER; to 0 the dialog. */
struct RaEdge { QString type, edge; int to = 0; };
struct RaBox { double left = 0, top = 0, right = 0, bottom = 0; };
struct RaItem { int id = 0; QWidget *el = nullptr; RaEdge edges[4]; RaBox orig, cur; };
struct Ra {
    RaEdge def[4];
    std::vector<RaItem> items;    // the controls the program named first, in its order; then the others as created
    RaBox orig;                   // the client area when sizing began
    bool ended = false;           // wantSizeEnded: RASIZEENDED 250 ms after the last change
    bool watched = false;
};

struct Dlg {
    int key = 0;
    bool modal = false;                    // v0.23.1: made by execute (not popup, not inside another): modal to the dialog in front
    std::set<QString> mouseSubs;           // "id.NAME": the mouse events connected (Mouse~connectEvent)
    QString opts;
    OodDialog *win = nullptr;
    QWidget *client = nullptr;
    QMenuBar *menuBar = nullptr;
    std::map<int, Ctl> ctrls;
    std::vector<int> order;
    std::set<QString> subs;
    std::map<int, QButtonGroup *> radioGroups;
    std::map<int, QWidget *> gdi;          // the GDI layers: 0 the client area, else a control
    double fx = 1, fy = 1;
    int defId = 1, group = 0;
    bool shown = false, noClose = false;
    std::shared_ptr<Ra> ra;                // a ResizingAdmin dialog
    bool sizeWatched = false;
    bool userSizing = false;               // v0.20.0: the window is being sized by the user (the window system, or the player's resize step)
    bool sizingByPlayer = false;           //   the player's resize step: counts as the user's
    qint64 shownAt = 0;                    //   when it was first shown (ms since the epoch): a move in the first 400 ms is its placing, not the user's
    std::map<int, std::shared_ptr<struct Tip>> tips;   // tool tips, by the tool tip's ID (60000 + id: a tree-view's own)
    std::set<int> infoTipTrees;            // tree-views that ask GETINFOTIP
};

std::map<int, Dlg *> dialogs;
bool dlgAlive(int key, const Dlg *d) { auto f = dialogs.find(key); return f != dialogs.end() && f->second == d; }   // v0.29.0: for filters that may outlive their dialog
std::map<QString, std::pair<QString, QPixmap>> images;   // name -> (data URL header, picture)
std::map<QString, QByteArray> svgImages;                 // name -> the SVG of an image given as image/svg+xml (v0.26.0: the KDE icons), to draw at any size
QPixmap svgAt(const QString &name, int size) {           // an SVG image drawn at size x size; a null pixmap without Qt's svg image plugin
    auto s = svgImages.find(name);
    if (s == svgImages.end()) return QPixmap();
    QBuffer buf(&s->second); buf.open(QIODevice::ReadOnly);
    QImageReader r(&buf, "svg"); r.setScaledSize(QSize(size, size));
    return QPixmap::fromImage(r.read());
}
/* iconCell(lists, index, which): the picture at a place of one of a control's image lists, as the page's
 * iconEl: the list asked for, else SMALL, else NORMAL; nullptr if there is none or its image is not here. */
const IconCell *iconCell(const IconLists *il, int index, const QString &which) {
    if (!il || index < 0) return nullptr;
    const std::vector<IconCell> *list = nullptr;
    const QStringList order = which == "STATE" ? QStringList{"STATE"} : QStringList{which, "SMALL", "NORMAL"};   // a STATE picture comes from STATE only
    for (const QString &k : order) { auto it = il->lists.find(k); if (it != il->lists.end()) { list = &it->second; break; } }
    if (!list || index >= (int)list->size()) return nullptr;
    const IconCell &c = (*list)[index];
    return images.count(c.image) ? &c : nullptr;
}
/* maskedPix(name, "r,g,b"): the image with the pixels of that colour transparent, kept once for an image and
 * a colour (and made again if the image is replaced). */
QPixmap maskedPix(const QString &name, const QString &rgb) {
    static std::map<QString, std::pair<qint64, QPixmap>> made;
    const QPixmap &src = images[name].second;
    auto it = made.find(name + "|" + rgb);
    if (it != made.end() && it->second.first == src.cacheKey()) return it->second.second;
    QImage im = src.toImage().convertToFormat(QImage::Format_ARGB32);
    const QStringList c = rgb.split(',');
    const QRgb want = qRgb(c.value(0).toInt(), c.value(1).toInt(), c.value(2).toInt());
    for (int y = 0; y < im.height(); ++y) { QRgb *line = reinterpret_cast<QRgb *>(im.scanLine(y)); for (int x = 0; x < im.width(); ++x) if ((line[x] & 0xffffff) == (want & 0xffffff)) line[x] = 0; }
    QPixmap out = QPixmap::fromImage(im);
    made[name + "|" + rgb] = {src.cacheKey(), out};
    return out;
}
QPixmap iconPix(const IconCell &c) { return (c.mask.isEmpty() ? images[c.image].second : maskedPix(c.image, c.mask)).copy(c.x, c.y, c.w, c.h); }
QPixmap sideBySide(const QPixmap &a, const QPixmap &b) {   // a state picture before an item's picture, as one
    if (a.isNull()) return b;
    if (b.isNull()) return a;
    QPixmap out(a.width() + 2 + b.width(), std::max(a.height(), b.height())); out.fill(Qt::transparent);
    QPainter p(&out); p.drawPixmap(0, (out.height() - a.height()) / 2, a); p.drawPixmap(a.width() + 2, (out.height() - b.height()) / 2, b);
    return out;
}
QString iconAt(const IconCell &c) { return QString::number(-c.x) + "px " + QString::number(-c.y) + "px"; }   // as the page's background-position
QSize iconSize(const IconLists *il, const QString &which) {      // the size of the pictures of the list a control draws from
    if (!il) return QSize(16, 16);
    for (const QString &k : {which, QString("SMALL"), QString("NORMAL")}) { auto it = il->lists.find(k); if (it != il->lists.end()) return it->second.empty() ? QSize(16, 16) : QSize(it->second[0].w, it->second[0].h); }
    return QSize(16, 16);
}
Qt::MouseButtons playerButtons;                         // the buttons the steps player holds down
std::atomic<int> idleWaits{0};          // v0.44.0: how often the program waited for an event in vain: it has then done all that was asked
std::deque<QString> events;           // guarded by eventsLock: a second Rexx thread may wait in oodqt_next
std::mutex eventsLock;
std::condition_variable eventsReady;
QEventLoop *waiting = nullptr;
QApplication *app = nullptr;

bool has(const QString &opts, const char *word) { return opts.contains(QLatin1String(word), Qt::CaseInsensitive); }

// A multi-line edit's NUMBER, UPPER and LOWER (ES_NUMBER, ES_UPPERCASE, ES_LOWERCASE; v0.42.0, NUMBER v0.43.0): the text put right
// after the user changed it, as the page's input handler does, in the same undo step as the typing; the caret keeps its place.
void editPutRight(QPlainTextEdit *t, bool number, bool up, bool low) {
    if (t->property("oodByProgram").toBool()) return;          // setText keeps the program's own text
    const QString was = t->toPlainText();
    auto right = [=](const QString &text) {
        QString out;
        for (QChar ch : text) if (!number || (ch >= '0' && ch <= '9')) out += up ? ch.toUpper() : low ? ch.toLower() : ch;
        return out;
    };
    const QString now = right(was);
    if (now == was) return;
    const int anchor = right(was.left(t->textCursor().anchor())).size(), at = right(was.left(t->textCursor().position())).size();
    const int top = t->verticalScrollBar()->value(), left = t->horizontalScrollBar()->value();
    QSignalBlocker hush(t);
    QTextCursor all(t->document());
    all.joinPreviousEditBlock();
    all.select(QTextCursor::Document);
    all.insertText(now);
    all.endEditBlock();
    QTextCursor back = t->textCursor();
    back.setPosition(anchor);
    back.setPosition(at, QTextCursor::KeepAnchor);
    t->setTextCursor(back);
    t->verticalScrollBar()->setValue(top);
    t->horizontalScrollBar()->setValue(left);
}

// The order of a sorted list, combo box or tree (LBS_SORT, CBS_SORT, TVI_SORT): capitals and small letters alike, whatever the locale.
int sortCompare(const QString &x, const QString &y) { return QString::localeAwareCompare(x.toCaseFolded(), y.toCaseFolded()); }

// v0.43.0: the picture behind a dialog.  TILE repeats it (tiledBackgroundBitmap); otherwise it fills the client area, and is never
// drawn smaller than it is (ooDialog's drawBackgroundBmp), also after a resize.
struct Backdrop : QObject {
    QWidget *host; QPixmap pic; bool tile;
    Backdrop(QWidget *w, const QPixmap &px, bool t) : QObject(w), host(w), pic(px), tile(t) { setObjectName("oodBackdrop"); w->installEventFilter(this); draw(); }
    void draw() {
        QPalette p = host->palette();
        p.setBrush(QPalette::Window, QBrush(tile ? pic : pic.scaled(host->size().expandedTo(pic.size()))));
        host->setPalette(p);
        host->setAutoFillBackground(true);
    }
    bool eventFilter(QObject *o, QEvent *e) override { if (e->type() == QEvent::Resize && !tile) draw(); return QObject::eventFilter(o, e); }
};

QString plain(const QString &text) {             // "&Name" -> "Name", "&&" -> "&"
    QString out;
    for (int i = 0; i < text.size(); ++i) {
        if (text[i] == '&' && i + 1 < text.size()) { out += text[++i]; continue; }
        out += text[i];
    }
    return out;
}

void fire(int key, const QString &kind, const QString &id, const QString &code, const QString &extra = QString()) {
    {
        std::lock_guard<std::mutex> g(eventsLock);
        events.push_back(QString::number(key) + FS + kind + FS + id + FS + code + FS + extra);
    }
    eventsReady.notify_all();

}

void cmd(Dlg *d, const Ctl &c, int code, bool always = false) {
    const QString id = QString::number(c.id), cs = QString::number(code);
    if (always || d->subs.count(id + "." + cs) || d->subs.count(id + ".*") || d->subs.count("*." + cs) || d->subs.count("*.*"))   // *.*: v0.25.0
        fire(d->key, "CMD", id, cs);
}

QFont dialogFont(const QString &name, double size) {
    QFont f = QApplication::font();
    if (!name.isEmpty() && !name.startsWith("MS Shell Dlg", Qt::CaseInsensitive)
        && !name.startsWith("MS Sans Serif", Qt::CaseInsensitive) && name.compare("System", Qt::CaseInsensitive) != 0)
        f.setFamily(name);
    f.setPixelSize(std::max(1, (int)std::lround(size * 96.0 / 72.0)));
    return f;
}

/* Dialog base units, as Windows computes them from the dialog font (and as oodialog-web.js does). */
void baseUnits(const QFont &f, double &fx, double &fy) {
    QFontMetrics m(f);
    const double w = m.horizontalAdvance(QStringLiteral("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"));
    fx = std::floor((w / 26.0 + 1) / 2) / 4;
    fy = std::round((double)m.height()) / 8;
}

int focusIdIn(Dlg *d, QWidget *w);

/* Files dropped from the desktop (v0.22.0): ooDialog's connectDropFiles, as proposed to the RexxLA developers
 * on 11 Dec 2026 (oodialog-designer branch, upstream/).  A dialog subscribed to DROPFILES (sub key 0 DROPFILES)
 * accepts a drag of local files anywhere on it, its controls included: an edit would otherwise take the drop and
 * insert the names as text.  On the drop: WM 0 DROPFILES "x SEP y SEP id SEP path [SEP path ...]", x y in the
 * dialog's client area, id the control under the point (0 for none; hidden controls are never under it).  The
 * innermost dialog that asked takes it: a page of a property sheet before its sheet.  A drag of anything but
 * files is left to the widgets, as before. */
std::map<int, QStringList> drops;                         // v0.24.0: files dropped and not yet taken: n -> their names on disk
int dropSeq = 0;
void dropAccept(Dlg *d);                                  // (below)

class DropWatch : public QObject {
public:
    using QObject::QObject;
    static QStringList files(const QMimeData *m) {
        QStringList v;
        if (m && m->hasUrls()) for (const QUrl &u : m->urls()) if (u.isLocalFile()) v << u.toLocalFile();
        return v;
    }
    static Dlg *taker(QWidget *w);                       // (defined below, where Dlg's controls are known)
    bool eventFilter(QObject *o, QEvent *e) override;
};

class OodDialog : public QDialog {
public:
    Dlg *d;
    explicit OodDialog(Dlg *dlg, QWidget *parent = nullptr) : QDialog(parent), d(dlg) {}
protected:
    void closeEvent(QCloseEvent *e) override {     // the close box is IDCANCEL; the Rexx side decides
        e->ignore();
        if (!d->noClose) fire(d->key, "CMD", "2", "0");
    }
    void keyPressEvent(QKeyEvent *e) override {
        if (e->key() == Qt::Key_Escape) { if (!d->noClose) fire(d->key, "CMD", "2", "0"); return; }
        if (e->key() == Qt::Key_F1) {                    // v0.20.0: HELP when the program asked (focused id SEP x SEP y of the pointer), else the Help button
            if (d->subs.count("0.HELP")) { const QPoint p = QCursor::pos(); fire(d->key, "WM", "0", "HELP", QString::number(focusIdIn(d, QApplication::focusWidget())) + FS + QString::number(p.x()) + FS + QString::number(p.y())); }
            else fire(d->key, "CMD", "9", "0");
            return;
        }
        if (e->key() == Qt::Key_Return || e->key() == Qt::Key_Enter) {
            QWidget *f = focusWidget();
            if (qobject_cast<QPlainTextEdit *>(f) && !f->property("oodNoReturn").toBool()) return;   // v0.33.0: NOWANTRETURN comes here
            if (auto *b = qobject_cast<QPushButton *>(f)) { b->click(); return; }
            auto it = d->ctrls.find(d->defId);
            if (it != d->ctrls.end() && it->second.kind == "BUTTON") {
                if (it->second.main->isEnabled()) static_cast<QPushButton *>(it->second.main)->click();
            } else fire(d->key, "CMD", "1", "0");
            return;
        }
        QDialog::keyPressEvent(e);
    }
    void resizeEvent(QResizeEvent *e) override {         // (after the layout has sized the client area, and SizeWatch has seen it)
        d->userSizing = false; d->sizingByPlayer = false;
        QDialog::resizeEvent(e);
    }
};

/* The dialog's ACTIVATE, HELP, RESIZING, MOVE and POSCHANGED (v0.20.0; the page's v0.35.0).
 * ACTIVATE: one top-level dialog is the active one.  The focus going into another, or a press in it, makes
 * that one active: the old one is sent ACTIVATE (INACTIVE SEP key of the other SEP id of its focused
 * control), then the new one (CLICKACTIVE for a press, else ACTIVE, SEP key of the old one or 0, SEP its
 * focused id).  For a press, the focused control is the one before the press, as the page's pointerdown.
 * When the active dialog is destroyed, the dialog in front becomes active. */
QWidget *topDialog();
class GdiLayer;
GdiLayer *layerOver(QWidget *w);
QString stepValues(const QString &line, QString *why);
int activeKey = 0;
QPointer<QWidget> lastFocus;
struct { int key = 0; QPointer<QWidget> before, now; } pendingAct;   // a window the window system made active: a press in it may follow
Dlg *dlgOf(QWidget *w) {                                  // the top-level dialog a widget is in; nullptr for none
    if (!w) return nullptr;
    QWidget *top = w->window();
    for (auto &kv : dialogs) if (kv.second->win == top && top->isWindow()) return kv.second;
    return nullptr;
}
int focusIdIn(Dlg *d, QWidget *w) {                       // the id of the dialog's control that holds w, 0 for none
    if (!d || !w) return 0;
    for (auto &kv : d->ctrls) {
        if (kv.first <= 0) continue;
        QWidget *m = kv.second.main ? kv.second.main : kv.second.el;
        if (m && (m == w || m->isAncestorOf(w))) return kv.first;
    }
    return 0;
}
void activateDlg(Dlg *d, const QString &how, QWidget *ref) {
    if (!d || !d->win->isWindow() || activeKey == d->key || !dialogs.count(d->key)) return;
    auto pi = dialogs.find(activeKey);
    Dlg *prev = pi == dialogs.end() ? nullptr : pi->second;
    activeKey = d->key;
    if (prev && prev->subs.count("0.ACTIVATE")) fire(prev->key, "WM", "0", "ACTIVATE", QString("INACTIVE") + FS + QString::number(d->key) + FS + QString::number(focusIdIn(prev, ref)));
    if (d->subs.count("0.ACTIVATE")) fire(d->key, "WM", "0", "ACTIVATE", how + FS + QString::number(prev ? prev->key : 0) + FS + QString::number(focusIdIn(d, ref)));
}
Dlg *DropWatch::taker(QWidget *w) {
    for (QWidget *p = w; p; p = p->parentWidget())
        for (auto &kv : dialogs) if (kv.second->win == p && kv.second->subs.count("0.DROPFILES")) return kv.second;
    return nullptr;
}
bool DropWatch::eventFilter(QObject *o, QEvent *e) {
    const QEvent::Type t = e->type();
    if (t != QEvent::DragEnter && t != QEvent::DragMove && t != QEvent::Drop) return false;
    auto *w = qobject_cast<QWidget *>(o);
    if (!w) return false;
    Dlg *d = taker(w);
    auto *de = static_cast<QDropEvent *>(e);
    const QStringList f = files(de->mimeData());
    if (f.isEmpty()) return false;                        // not files: the widget's own drag and drop
    if (!d) {                                             // v0.24.0: files over a dialog that did not ask for them are refused, as Windows
        bool ours = false;                                // refuses them without DragAcceptFiles (before, an edit took them as text)
        for (QWidget *p = w; p && !ours; p = p->parentWidget()) for (auto &kv : dialogs) if (kv.second->win == p) { ours = true; break; }
        if (!ours) return false;
        de->ignore();
        return true;
    }
    de->setDropAction(Qt::CopyAction); de->accept();
    if (t != QEvent::Drop) return true;
    const QPoint at = d->client->mapFromGlobal(w->mapToGlobal(de->position().toPoint()));
    int id = 0;
    if (QWidget *u = d->client->childAt(at))             // (childAt: shown widgets only, and not the drawing layers, which let the mouse through)
        for (int cid : d->order) {
            Ctl &c = d->ctrls[cid];
            QWidget *m = c.el ? c.el : c.main;
            if (cid > 0 && m && m->isVisible() && (m == u || m->isAncestorOf(u))) { id = cid; break; }
        }
    // v0.24.0: the page's contract of oodialog-wasm v0.38.0: the drop is kept as n, and the dialog gets
    // DROP key id n "x y count"; oodWeb then asks dropPath(n, i) for each file (here the file's own name on disk,
    // so no copy is made) and ends with dropFree(n).  (v0.22.0's WM 0 DROPFILES was this renderer's proposal,
    // which oodialog-wasm did not take.)
    const int n = ++dropSeq;
    drops[n] = f;
    fire(d->key, "DROP", QString::number(id), QString::number(n), QString::number(at.x()) + " " + QString::number(at.y()) + " " + QString::number(f.size()));
    return true;
}

void dropAccept(Dlg *d) {                                 // the dialog takes drops of files; one watcher on the application serves them all
    if (d) d->win->setAcceptDrops(true);
    static DropWatch *dropWatch = nullptr;
    if (!dropWatch) { dropWatch = new DropWatch(qApp); qApp->installEventFilter(dropWatch); }
}

class DlgWatch : public QObject {                         // on the application: focus, presses, and the window system's sizes and moves
public:
    using QObject::QObject;
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type t = e->type();
        if (t != QEvent::FocusIn && t != QEvent::MouseButtonPress && t != QEvent::Resize && t != QEvent::Move) return false;
        auto *w = qobject_cast<QWidget *>(o);
        if (!w) return false;
        if (t == QEvent::FocusIn) {
            const bool mouse = static_cast<QFocusEvent *>(e)->reason() == Qt::MouseFocusReason;
            if (w->isWindow()) {                          // the window first, then the control it gives the focus to: wait for that
                if (Dlg *d = dlgOf(w)) { const int key = d->key; QTimer::singleShot(0, w, [key] { auto it = dialogs.find(key); if (it != dialogs.end()) activateDlg(it->second, "ACTIVE", QApplication::focusWidget()); }); }
                return false;
            }
            Dlg *d = dlgOf(w);
            if (d && mouse && pendingAct.key == d->key) { pendingAct.key = 0; activateDlg(d, "CLICKACTIVE", pendingAct.before); }
            else if (d && !mouse && static_cast<QFocusEvent *>(e)->reason() == Qt::ActiveWindowFocusReason && activeKey != d->key) {
                // the window system activated it: a click does that before its press arrives, so wait 30 ms for one
                pendingAct.key = d->key; pendingAct.before = lastFocus; pendingAct.now = w;
                const int key = d->key;
                QTimer::singleShot(30, w, [key] {
                    if (pendingAct.key != key) return;
                    pendingAct.key = 0;
                    auto it = dialogs.find(key); if (it != dialogs.end()) activateDlg(it->second, "ACTIVE", pendingAct.now);
                });
            }
            else if (d) activateDlg(d, mouse ? "CLICKACTIVE" : "ACTIVE", mouse ? lastFocus.data() : w);
            lastFocus = w;
            return false;
        }
        if (t == QEvent::MouseButtonPress) {
            Dlg *d = dlgOf(w);
            if (d && pendingAct.key == d->key) { pendingAct.key = 0; activateDlg(d, "CLICKACTIVE", pendingAct.before); }
            else if (d) activateDlg(d, "CLICKACTIVE", QApplication::focusWidget());
            return false;
        }
        if (!w->isWindow()) return false;
        Dlg *d = nullptr;
        for (auto &kv : dialogs) if (kv.second->win == w) d = kv.second;
        if (!d || !d->shown) return false;
        if (t == QEvent::Resize) { if (e->spontaneous() || d->sizingByPlayer) d->userSizing = true; return false; }   // (the client area's SizeWatch sends RESIZING)
        if (e->spontaneous() && QDateTime::currentMSecsSinceEpoch() - d->shownAt > 400) {   // a move by the user (the window manager)
            const QPoint at = w->frameGeometry().topLeft();
            if (d->subs.count("0.MOVE")) fire(d->key, "WM", "0", "MOVE", QString::number(at.x()) + FS + QString::number(at.y()));
            if (d->subs.count("0.POSCHANGED")) fire(d->key, "WM", "0", "POSCHANGED");
        }
        return false;
    }
};


/* Qt key -> Windows virtual-key code, as the page's keyCode gives it.  Qt names the character a key made
 * (Shift and = is Key_Plus); Windows names the key itself, on a US layout (VK_OEM_PLUS, 187), and the
 * number pad's keys have codes of their own (v0.11.0, for calckeys' connectKeyPress). */
int virtualKey(int k, Qt::KeyboardModifiers mods = Qt::NoModifier) {
    if (mods & Qt::KeypadModifier) {
        if (k >= Qt::Key_0 && k <= Qt::Key_9) return 96 + (k - Qt::Key_0);
        switch (k) {
        case Qt::Key_Asterisk: return 106; case Qt::Key_Plus: return 107; case Qt::Key_Minus: return 109;
        case Qt::Key_Period: case Qt::Key_Comma: return 110; case Qt::Key_Slash: return 111;
        }
    }
    switch (k) {                                          // the US keyboard's other keys, shifted or not
    case Qt::Key_ParenRight: return 48; case Qt::Key_Exclam: return 49; case Qt::Key_At: return 50;
    case Qt::Key_NumberSign: return 51; case Qt::Key_Dollar: return 52; case Qt::Key_Percent: return 53;
    case Qt::Key_AsciiCircum: return 54; case Qt::Key_Ampersand: return 55; case Qt::Key_Asterisk: return 56;
    case Qt::Key_ParenLeft: return 57;
    case Qt::Key_Semicolon: case Qt::Key_Colon: return 186;     case Qt::Key_Equal: case Qt::Key_Plus: return 187;
    case Qt::Key_Comma: case Qt::Key_Less: return 188;          case Qt::Key_Minus: case Qt::Key_Underscore: return 189;
    case Qt::Key_Period: case Qt::Key_Greater: return 190;      case Qt::Key_Slash: case Qt::Key_Question: return 191;
    case Qt::Key_QuoteLeft: case Qt::Key_AsciiTilde: return 192; case Qt::Key_BracketLeft: case Qt::Key_BraceLeft: return 219;
    case Qt::Key_Backslash: case Qt::Key_Bar: return 220;       case Qt::Key_BracketRight: case Qt::Key_BraceRight: return 221;
    case Qt::Key_Apostrophe: case Qt::Key_QuoteDbl: return 222;
    }
    if ((k >= Qt::Key_A && k <= Qt::Key_Z) || (k >= Qt::Key_0 && k <= Qt::Key_9)) return k;
    if (k >= Qt::Key_F1 && k <= Qt::Key_F24) return 112 + (k - Qt::Key_F1);
    switch (k) {
    case Qt::Key_Escape: return 27;  case Qt::Key_Return: case Qt::Key_Enter: return 13;
    case Qt::Key_Tab: case Qt::Key_Backtab: return 9;  case Qt::Key_Backspace: return 8;
    case Qt::Key_Space: return 32;   case Qt::Key_PageUp: return 33;  case Qt::Key_PageDown: return 34;
    case Qt::Key_End: return 35;     case Qt::Key_Home: return 36;    case Qt::Key_Left: return 37;
    case Qt::Key_Up: return 38;      case Qt::Key_Right: return 39;   case Qt::Key_Down: return 40;
    case Qt::Key_Insert: return 45;  case Qt::Key_Delete: return 46;
    case Qt::Key_Shift: return 16;   case Qt::Key_Control: return 17; case Qt::Key_Alt: return 18;
    }
    return 0;
}

/* Key presses anywhere in a dialog, as the page's capturing keydown listener sees them:
 * connectKeyPress must see keys typed into its child controls too. */
void note(Dlg *d, int id, const QString &ev, const QString &extra);
std::set<int> keysDown;                                   // v0.24.0: the virtual keys held down now, for Keyboard~getAsyncKeyState
class KeyFilter : public QObject {
public:
    using QObject::QObject;
    bool eventFilter(QObject *obj, QEvent *e) override {
        if (e->type() == QEvent::KeyPress || e->type() == QEvent::KeyRelease) {
            auto *k = static_cast<QKeyEvent *>(e);
            if (!k->isAutoRepeat()) {
                const int vk = virtualKey(k->key(), k->modifiers());
                if (e->type() == QEvent::KeyPress) { if (vk) keysDown.insert(vk); } else if (vk) keysDown.erase(vk);
                const Qt::KeyboardModifiers mods = e->type() == QEvent::KeyRelease ? QGuiApplication::queryKeyboardModifiers() : k->modifiers();
                for (auto [flag, code] : {std::pair{Qt::ShiftModifier, 16}, std::pair{Qt::ControlModifier, 17}, std::pair{Qt::AltModifier, 18}})
                    if (mods & flag) keysDown.insert(code); else keysDown.erase(code);
            }
        }
        if (e->type() == QEvent::ApplicationDeactivate) keysDown.clear();
        if (e->type() != QEvent::KeyPress) return false;
        auto *w = qobject_cast<QWidget *>(obj);
        QWidget *first = QApplication::focusWidget();     // fire once: on the first delivery, not as it propagates to parents
        if (qEnvironmentVariableIsSet("OODQT_DEBUG")) fprintf(stderr, "oodqt: key %d to %s, focus %s\n", static_cast<QKeyEvent *>(e)->key(), obj->metaObject()->className(), first ? first->metaObject()->className() : "none");
        if (first ? w != first : (w && w != w->window())) return false;
        auto *d = w ? dynamic_cast<OodDialog *>(w->window()) : nullptr;
        if (!d || !d->d->subs.count("0.KEY")) return false;
        auto *k = static_cast<QKeyEvent *>(e);
        const int vk = virtualKey(k->key(), k->modifiers());
        if (!vk) return false;
        const QString mods = QString(k->modifiers() & Qt::ShiftModifier ? "S" : "") + (k->modifiers() & Qt::ControlModifier ? "C" : "")
                             + (k->modifiers() & Qt::AltModifier ? "A" : "");
        int fc = 0;                                       // extra (v0.21.0): the control that has the focus, or 0
        for (auto &kv : d->d->ctrls) if (kv.first > 0 && kv.second.el && first && (kv.second.el == first || kv.second.el->isAncestorOf(first))) fc = kv.first;
        fire(d->d->key, "KEY", QString::number(vk), mods, QString::number(fc));
        return false;
    }
};

/* A multi-line edit without ES_WANTRETURN (v0.33.0; the cornerman-teach chat, REQ-00014341): Enter is the
 * dialog's (its default button), as on Windows; Ctrl+Enter still puts in a new line.  The page does the same. */
/* v0.37.0: a track bar with ENABLESELRANGE draws its selection range (TBM_SETSEL and friends), as Windows: the part
 * of the channel from the start to the end in the highlight colour.  Without the style Windows keeps the range and
 * draws nothing, and so does this. */
class SelSlider : public QSlider {
public:
    using QSlider::QSlider;
    QRect selRect() const {                               // the highlighted part of the channel, empty when there is none
        if (!property("oodSelRange").toBool()) return QRect();
        const int a = std::max(minimum(), property("oodSelStart").toInt()), b = std::min(maximum(), property("oodSelEnd").toInt());
        if (b <= a) return QRect();
        QStyleOptionSlider o; initStyleOption(&o);
        const QRect g = style()->subControlRect(QStyle::CC_Slider, &o, QStyle::SC_SliderGroove, this);
        const QRect h = style()->subControlRect(QStyle::CC_Slider, &o, QStyle::SC_SliderHandle, this);
        if (orientation() == Qt::Horizontal) {
            const int span = g.width() - h.width(), x0 = g.left() + h.width() / 2;
            const int xa = x0 + QStyle::sliderPositionFromValue(minimum(), maximum(), a, span, o.upsideDown);
            const int xb = x0 + QStyle::sliderPositionFromValue(minimum(), maximum(), b, span, o.upsideDown);
            return QRect(QPoint(std::min(xa, xb), g.center().y() - 2), QPoint(std::max(xa, xb), g.center().y() + 2));
        }
        const int span = g.height() - h.height(), y0 = g.top() + h.height() / 2;
        const int ya = y0 + QStyle::sliderPositionFromValue(minimum(), maximum(), a, span, o.upsideDown);
        const int yb = y0 + QStyle::sliderPositionFromValue(minimum(), maximum(), b, span, o.upsideDown);
        return QRect(QPoint(g.center().x() - 2, std::min(ya, yb)), QPoint(g.center().x() + 2, std::max(ya, yb)));
    }
    /* v0.48.0: the tick marks as Windows counts and draws them, and as the page's v0.45.0: the two ends always; with
     * AUTOTICKS one at every step of the frequency, which is 1 until set; without it those the program sets; with NOTICKS
     * none at all.  Qt's own are left out: it knows neither marks set one by one nor the ends. */
    bool autoTics = false, noTics = false; int freq = 1; QList<int> tics;    // tics: the marks between the ends
    void setTics() {
        if (autoTics) { tics.clear(); if (freq > 0) for (qint64 v = (qint64)minimum() + freq; v < maximum() && tics.size() < 65536; v += freq) tics << (int)v; }
        update();
    }
    void drawTics(QPainter &p) {
        if (noTics || tickPosition() == NoTicks) return;
        QStyleOptionSlider o; initStyleOption(&o);
        const QRect g = style()->subControlRect(QStyle::CC_Slider, &o, QStyle::SC_SliderGroove, this);
        const QRect h = style()->subControlRect(QStyle::CC_Slider, &o, QStyle::SC_SliderHandle, this);
        const bool flat = orientation() == Qt::Horizontal;
        const int size = flat ? h.width() : h.height(), span = (flat ? g.width() : g.height()) - size, from = (flat ? g.left() : g.top()) + size / 2;
        const int low = flat ? h.top() : h.left(), high = flat ? h.bottom() : h.right(), edge = (flat ? height() : width()) - 1;
        QList<int> all = tics; all.prepend(minimum()); all.append(maximum());
        const int every = std::max(1, (int)std::ceil(all.size() * 2.0 / std::max(1, span)));   // (marks nearer than two pixels would only make a bar)
        p.setPen(palette().color(isEnabled() ? QPalette::Active : QPalette::Disabled, QPalette::WindowText));
        for (int i = 0; i < all.size(); ++i) {
            const bool end = i == 0 || i == all.size() - 1;
            if (i % every && !end) continue;
            const int at = from + QStyle::sliderPositionFromValue(minimum(), maximum(), all[i], span, o.upsideDown), n = end ? 4 : 3;
            auto line = [&](int a, int b) { if (flat) p.drawLine(at, a, at, b); else p.drawLine(a, at, b, at); };
            if (tickPosition() & TicksBelow) { const int a = std::min(high + 2, edge - n + 1); line(a, a + n - 1); }   // below, or right
            if (tickPosition() & TicksAbove) { const int b = std::max(low - 2, n - 1); line(b - n + 1, b); }
        }
    }
protected:
    void paintEvent(QPaintEvent *) override {
        const QRect r = selRect();
        QStyleOptionSlider o; initStyleOption(&o);
        QStylePainter p(this);
        o.subControls = QStyle::SC_SliderGroove;
        p.drawComplexControl(QStyle::CC_Slider, o);       // the channel, then the tics and the range, then the thumb over it
        drawTics(p);
        if (!r.isEmpty()) p.fillRect(r, palette().color(isEnabled() ? QPalette::Active : QPalette::Disabled, QPalette::Highlight));
        o.subControls = QStyle::SC_SliderHandle;
        if (isSliderDown()) { o.activeSubControls = QStyle::SC_SliderHandle; o.state |= QStyle::State_Sunken; }
        p.drawComplexControl(QStyle::CC_Slider, o);
    }
};

class NoReturn : public QObject {
public:
    using QObject::QObject;
    bool eventFilter(QObject *o, QEvent *e) override {
        if (e->type() != QEvent::KeyPress) return false;
        auto *k = static_cast<QKeyEvent *>(e);
        if (k->key() != Qt::Key_Return && k->key() != Qt::Key_Enter) return false;
        if (k->modifiers() & Qt::ControlModifier) {          // Qt's edit ignores Ctrl+Enter; Windows' puts in a new line
            if (auto *t = qobject_cast<QPlainTextEdit *>(o); t && !t->isReadOnly()) { t->textCursor().insertText("\n"); return true; }
            return false;
        }
        auto *w = qobject_cast<QWidget *>(o);
        if (!w || !w->window()) return false;
        QKeyEvent copy(QEvent::KeyPress, k->key(), k->modifiers());
        QCoreApplication::sendEvent(w->window(), &copy);
        return true;
    }
};

/* A scroll bar's keys as Windows reads them: left and up a line back, right and down a line on (Qt's
 * scroll bar inverts its controls for the wheel, which turned the arrows of a horizontal one round). */
class OodScrollBar : public QScrollBar {
public:
    using QScrollBar::QScrollBar;
protected:
    void keyPressEvent(QKeyEvent *e) override {
        SliderAction a = SliderNoAction;
        switch (e->key()) {
        case Qt::Key_Left: case Qt::Key_Up: a = SliderSingleStepSub; break;
        case Qt::Key_Right: case Qt::Key_Down: a = SliderSingleStepAdd; break;
        case Qt::Key_PageUp: a = SliderPageStepSub; break;
        case Qt::Key_PageDown: a = SliderPageStepAdd; break;
        case Qt::Key_Home: a = SliderToMinimum; break;
        case Qt::Key_End: a = SliderToMaximum; break;
        default: QScrollBar::keyPressEvent(e); return;
        }
        triggerAction(a); e->accept();
    }
};

/* The notifications every control has (v0.25.0, connectNotifyEvent): NM_CLICK, NM_DBLCLK, NM_RCLICK,
 * NM_RETURN, NM_SETFOCUS, NM_KILLFOCUS, sent only when connected, to each control that holds the widget
 * (as the page's events bubble through its elements). */
class NmFilter : public QObject {
public:
    using QObject::QObject;
    static Dlg *dlgOf(QWidget *w) { if (!w) return nullptr; for (auto &kv : dialogs) if (kv.second->win == w->window()) return kv.second; return nullptr; }
    static void noteAll(Dlg *d, QWidget *w, const QString &ev) {
        for (int id : std::vector<int>(d->order)) { auto c = d->ctrls.find(id); if (c != d->ctrls.end() && id > 0 && c->second.el && (c->second.el == w || c->second.el->isAncestorOf(w))) note(d, id, ev, ""); }
    }
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type t = e->type();
        if (t != QEvent::MouseButtonRelease && t != QEvent::MouseButtonDblClick && t != QEvent::ContextMenu && t != QEvent::KeyPress) return false;
        auto *w = qobject_cast<QWidget *>(o);
        if (!w) return false;
        if (t == QEvent::KeyPress) {
            const int key = static_cast<QKeyEvent *>(e)->key();
            if ((key != Qt::Key_Return && key != Qt::Key_Enter) || w != QApplication::focusWidget()) return false;
        } else if (t != QEvent::ContextMenu) {                // Qt passes an event no one takes on to the parents: count it once
            auto *me = static_cast<QMouseEvent *>(e);
            static quint64 lastStamp = 0; static int lastType = 0; static QPointF lastGlobal;
            if (me->timestamp() == lastStamp && (int)t == lastType && me->globalPosition() == lastGlobal) return false;
            lastStamp = me->timestamp(); lastType = (int)t; lastGlobal = me->globalPosition();
            if (me->button() != Qt::LeftButton) return false;
        } else {
            static QPoint lastAt; static QWidget *lastW = nullptr; static QElapsedTimer since;
            const QPoint g = static_cast<QContextMenuEvent *>(e)->globalPos();
            if (since.isValid() && since.elapsed() < 50 && g == lastAt && lastW && lastW->isAncestorOf(w)) return false;
            if (since.isValid() && since.elapsed() < 50 && g == lastAt && lastW && w->isAncestorOf(lastW)) return false;
            lastAt = g; lastW = w; since.start();
        }
        Dlg *d = dlgOf(w);
        if (!d) return false;
        noteAll(d, w, t == QEvent::MouseButtonRelease ? "NM_CLICK" : t == QEvent::MouseButtonDblClick ? "NM_DBLCLK" : t == QEvent::ContextMenu ? "NM_RCLICK" : "NM_RETURN");
        return false;
    }
    /* v0.49.0: GOTFOCUS and LOSTFOCUS of connectEditEvent, connectButtonEvent, connectListBoxEvent and connectComboBoxEvent
     * (EN_, BN_, LBN_ and CBN_SETFOCUS and KILLFOCUS).  First the one that loses it, then the one that gets it, as Windows does.
     * A list that drops down, or a menu, takes the keyboard in Qt and not for the program: it is passed over. */
    static void focusTold(QWidget *now) {
        static QPointer<QWidget> had;
        if (now && now->window()->windowType() == Qt::Popup) return;
        QWidget *old = had;
        if (old == now) return;
        had = now;
        for (int pass = 0; pass < 2; ++pass) {
            QWidget *w = pass ? now : old, *other = pass ? old : now;
            Dlg *d = dlgOf(w);
            if (!d) continue;
            for (int id : std::vector<int>(d->order)) {
                auto it = d->ctrls.find(id);
                if (it == d->ctrls.end() || id <= 0 || !it->second.el) continue;
                const Ctl &c = it->second;
                const int got = c.kind == "EDIT" ? 0x100 : c.kind == "BUTTON" || c.kind == "CHECK" || c.kind == "RADIO" ? 6 : c.kind == "LIST" ? 4 : c.kind == "COMBO" ? 3 : 0;
                if (!got || !(c.el == w || c.el->isAncestorOf(w)) || (other && (c.el == other || c.el->isAncestorOf(other)))) continue;
                cmd(d, c, pass ? got : got == 0x100 ? 0x200 : got + 1);
            }
        }
    }
    static void focusMoved(QWidget *old, QWidget *now) {
        focusTold(now);
        for (QWidget *w : {old, now}) {
            Dlg *d = dlgOf(w);
            if (!d || (w == now && old && dlgOf(old) == d)) continue;   // (one pass per dialog)
            for (int id : std::vector<int>(d->order)) {
                auto c = d->ctrls.find(id);
                if (c == d->ctrls.end() || id <= 0 || !c->second.el) continue;
                QWidget *el = c->second.el;
                const bool hadIt = old && (el == old || el->isAncestorOf(old)), hasIt = now && (el == now || el->isAncestorOf(now));
                if (hadIt && !hasIt) note(d, id, "NM_KILLFOCUS", "");
                if (hasIt && !hadIt) note(d, id, "NM_SETFOCUS", "");
            }
        }
    }
};

/* A read-only edit as Windows draws it: on the dialog's own colour, not white (EM_SETREADONLY, READONLY). */
template <class E> void editReadOnly(E *e, bool ro) {
    e->setReadOnly(ro);
    QPalette p = e->palette();
    p.setColor(QPalette::Base, ro ? QApplication::palette().color(QPalette::Window) : QApplication::palette().color(QPalette::Base));
    e->setPalette(p);
}

/* A static that reports clicks when it has the NOTIFY style. */
class ClickFilter : public QObject {
public:
    Dlg *d; int id;
    ClickFilter(Dlg *dlg, int cid, QObject *p) : QObject(p), d(dlg), id(cid) {}
    bool eventFilter(QObject *, QEvent *e) override {
        if (e->type() == QEvent::MouseButtonRelease) fire(d->key, "CMD", QString::number(id), "0");
        if (e->type() == QEvent::MouseButtonDblClick) fire(d->key, "CMD", QString::number(id), "1");
        return false;
    }
};

std::map<QString, QString> fields(const QString &record) {   // "k=v 1F k=v ..."
    std::map<QString, QString> out;
    for (const QString &f : record.split(FS)) {
        const int eq = f.indexOf('=');
        if (eq > 0) out[f.left(eq)] = f.mid(eq + 1);
    }
    return out;
}

void place(Dlg *d, QWidget *w, double x, double y, double cx, double cy) {
    w->setGeometry((int)std::lround(x * d->fx), (int)std::lround(y * d->fy), (int)std::lround(cx * d->fx), (int)std::lround(cy * d->fy));
}

/*---- list-view, tree-view, tab: behaviour as in oodialog-web.js ----*/
void note(Dlg *d, int id, const QString &ev, const QString &extra) {     // a WM_NOTIFY, if connected
    if (d->subs.count(QString::number(id) + "." + ev)) fire(d->key, "NOTIFY", QString::number(id), ev, extra);
}

QFont gdiFont(const QString &css, const QFont &dflt);
void cdApply(QTreeWidgetItem *item, int col, const CdPaint &p, const QFont &base) {   // '' is "as drawn"
    item->setForeground(col, p.fg.isEmpty() ? QBrush() : QBrush(cssColor(p.fg)));
    item->setBackground(col, p.bg.isEmpty() ? QBrush() : QBrush(cssColor(p.bg)));
    item->setFont(col, p.font.isEmpty() ? base : gdiFont(p.font, base));
}
const int CdPainted = Qt::UserRole + 7;                    // on an item: custom draw has coloured it
void cdPaintLv(Lv &L) {                                  // rows keep their paint until the next answer for them; rows move with it
    const bool was = L.rendering; L.rendering = true;
    QTreeWidget *w = L.w;
    const int n = std::max(1, w->columnCount());
    for (int i = 0; i < w->topLevelItemCount() && i < (int)L.rows.size(); ++i) {
        QTreeWidgetItem *item = w->topLevelItem(i);
        const LvRow &r = L.rows[i];
        if (r.cd.empty() && !item->data(0, CdPainted).toBool()) continue;
        for (int k = 0; k < n; ++k) cdApply(item, k, CdPaint(), w->font());
        for (const CdPaint &p : r.cd) {
            if (p.col < 0) for (int k = 0; k < n; ++k) cdApply(item, k, p, w->font());
            else if (p.col < n) cdApply(item, p.col, p, w->font());
        }
        item->setData(0, CdPainted, !r.cd.empty());
    }
    L.rendering = was;
}
void cdAsk(CdState &s) {                                  // one question at a time: the next waits for the answer
    if (!s.dlg || !s.timer || s.timer->isActive()) return;
    if (s.busy) { s.again = true; return; }
    s.timer->start();
}
QString cdRowsLv(Lv &L) {                                 // "first last": the rows in view
    QTreeWidget *w = L.w;
    const int n = w->topLevelItemCount();
    if (!n) return "";
    QTreeWidgetItem *top = w->itemAt(QPoint(1, 1));
    if (!top) return "";
    const int first = w->indexOfTopLevelItem(top);
    QTreeWidgetItem *bottom = w->itemAt(QPoint(1, w->viewport()->height() - 1));
    const int last = bottom ? w->indexOfTopLevelItem(bottom) : n - 1;
    return QString::number(first) + " " + QString::number(std::max(first, last));
}
Qt::Alignment lvAlign(const QString &fmt) {               // a column's format: left, right, center, in any case
    const QString f = fmt.toLower();
    return (f == "right" ? Qt::AlignRight : f == "center" ? Qt::AlignHCenter : Qt::AlignLeft) | Qt::AlignVCenter;
}
/* GRIDLINES (v0.23.1): the lines between a report view's cells, as Windows draws them and the page's ood-grid
 * table does.  QTreeView has no grid of its own: each cell is painted as before, then its bottom and right edges. */
class GridDelegate : public QStyledItemDelegate {
public:
    using QStyledItemDelegate::QStyledItemDelegate;
    void paint(QPainter *p, const QStyleOptionViewItem &o, const QModelIndex &i) const override {
        QStyledItemDelegate::paint(p, o, i);
        p->save();
        p->setPen(o.palette.color(QPalette::Mid));
        p->drawLine(o.rect.bottomLeft(), o.rect.bottomRight());
        p->drawLine(o.rect.topRight(), o.rect.bottomRight());
        p->restore();
    }
};

void lvRender(Lv &L, double fx) {
    // In place: the rows Qt has are updated, not made anew, so a press that a render falls between and its
    // release still make a click (a rebuilt row is another row to Qt), and the view keeps its scroll position.
    L.rendering = true;
    QTreeWidget *w = L.w;
    while (w->topLevelItemCount() > (int)L.rows.size()) delete w->takeTopLevelItem(w->topLevelItemCount() - 1);
    const bool report = L.view == "REPORT";
    if (report) {
        w->setColumnCount(std::max<int>(1, (int)L.cols.size()));
        w->header()->setStretchLastSection(false);         // v0.23.1: the last column keeps its width, as Windows' (Qt stretched it to the edge)
        QStringList heads;
        for (const LvCol &c : L.cols) heads << c.text;
        w->setHeaderLabels(heads);
        for (size_t k = 0; k < L.cols.size(); ++k) {
            // v0.23.1: a column's width is in pixels.  ListView~insertColumn converts its dialog units with the dialog's
            // factorX before oodWeb sends lv.insCol; insertColumnPx sends pixels; the page takes them as CSS pixels.
            // Before, the renderer multiplied them by fx again, and columns came out 1.75 times as wide as asked
            // (found with Shmuel Metz's manualsgui, 15 Dec 2026).  -1 (LVSCW_AUTOSIZE): as wide as the cells;
            // -2 (LVSCW_AUTOSIZE_USEHEADER): as wide as the cells or the header, whichever is wider.  Qt's
            // resizeColumnToContents takes the header into account for both.
            const double cw = L.cols[k].w;
            if (cw >= 0) w->setColumnWidth((int)k, (int)std::lround(cw));   // (one below 0 is sized after the rows are in)
            w->headerItem()->setTextAlignment((int)k, lvAlign(L.cols[k].fmt));   // (the column's alignment, as the page's th and td)
        }
    } else w->setColumnCount(1);
    w->setHeaderHidden(!report);
    const bool grid = report && L.ex.contains("GRIDLINES");       // v0.23.1
    if (grid != (dynamic_cast<GridDelegate *>(w->itemDelegate()) != nullptr)) {
        QAbstractItemDelegate *old = w->itemDelegate();
        w->setItemDelegate(grid ? static_cast<QAbstractItemDelegate *>(new GridDelegate(w)) : new QStyledItemDelegate(w));
        if (old && old->parent() == w) old->deleteLater();
    }
    const bool checks = L.ex.contains("CHECKBOXES");
    const bool large = L.view == "ICON";                      // the ICON view draws from NORMAL, the others from SMALL (v0.32.0)
    const QString which = large ? "NORMAL" : "SMALL";
    const bool stateList = L.il->lists.count("STATE") > 0;    // a STATE list: its pictures are the check boxes, and the state images
    QSize pics = iconSize(L.il.get(), which);
    if (stateList && (checks || std::any_of(L.rows.begin(), L.rows.end(), [](const LvRow &r) { return r.simg > 0; }))) {
        const QSize st = iconSize(L.il.get(), "STATE"); pics = QSize(st.width() + 2 + pics.width(), std::max(st.height(), pics.height()));
    }
    if (w->iconSize() != pics) w->setIconSize(pics);
    for (size_t i = 0; i < L.rows.size(); ++i) {
        QTreeWidgetItem *item = (int)i < w->topLevelItemCount() ? w->topLevelItem((int)i) : new QTreeWidgetItem(w);
        const LvRow &r = L.rows[i];
        const int n = report ? std::max<int>(1, (int)L.cols.size()) : 1;
        for (int k = 0; k < n; ++k) {
            const QString t = k < r.cells.size() ? r.cells[k] : QString(); if (item->text(k) != t) item->setText(k, t);
            const Qt::Alignment al = report && k < (int)L.cols.size() ? lvAlign(L.cols[k].fmt) : (Qt::AlignLeft | Qt::AlignVCenter);
            if (item->textAlignment(k) != int(al)) item->setTextAlignment(k, al);
        }
        // its state picture (v0.32.0): with check boxes and a STATE list, picture 0 not checked, 1 checked, in place
        // of the check box; else a state image index n > 0 shows picture n - 1; role + 8 keeps "state place"
        const IconCell *sc = !stateList ? nullptr : checks ? iconCell(L.il.get(), r.chk ? 1 : 0, "STATE") : r.simg > 0 ? iconCell(L.il.get(), r.simg - 1, "STATE") : nullptr;
        const IconCell *ic = iconCell(L.il.get(), r.icon, which);   // the row's picture, before its text (v0.30.0)
        const QString sKey = sc ? QString::number(checks ? (r.chk ? 2 : 1) : r.simg) + " " + iconAt(*sc) : QString();
        const QString iKey = ic ? ic->image + " " + iconAt(*ic) : QString();
        if (item->data(0, Qt::UserRole + 7).toString() != iKey || item->data(0, Qt::UserRole + 8).toString() != sKey || item->data(0, Qt::UserRole + 9).toString() != which) {
            const QPixmap px = sideBySide(sc ? iconPix(*sc) : QPixmap(), ic ? iconPix(*ic) : QPixmap());
            item->setIcon(0, px.isNull() ? QIcon() : QIcon(px));
            item->setData(0, Qt::UserRole + 7, ic ? QVariant(iKey) : QVariant());
            item->setData(0, Qt::UserRole + 8, sc ? QVariant(sKey) : QVariant());
            item->setData(0, Qt::UserRole + 9, which);
        }
        if (checks && !sc) { if (item->checkState(0) != (r.chk ? Qt::Checked : Qt::Unchecked)) item->setCheckState(0, r.chk ? Qt::Checked : Qt::Unchecked); }
        else if (item->data(0, Qt::CheckStateRole).isValid()) item->setData(0, Qt::CheckStateRole, QVariant());
        if (item->isSelected() != r.sel) item->setSelected(r.sel);
    }
    if (report) for (size_t k = 0; k < L.cols.size(); ++k) if (L.cols[k].w < 0) w->resizeColumnToContents((int)k);   // v0.23.1
    if (L.focusIdx >= 0 && L.focusIdx < w->topLevelItemCount())
        w->selectionModel()->setCurrentIndex(w->model()->index(L.focusIdx, 0), QItemSelectionModel::NoUpdate);
    if (L.iv) {                                               // v0.32.0: ICON, SMALLICON and LIST are laid out by a list view over the tree
        QListView *v = L.iv;
        if (report) v->hide();
        else {
            const int line = QFontMetrics(w->font()).height();
            v->setIconSize(pics);
            if (large) {                                      // pictures above their text, 76 px wide, rows that wrap (the page: 76 px and 4 px margins)
                v->setViewMode(QListView::IconMode); v->setFlow(QListView::LeftToRight); v->setWordWrap(true);
                v->setGridSize(QSize(80, pics.height() + 2 * line + 10));
            } else {                                          // SMALLICON: side by side, rows that wrap; LIST: down a column, then the next
                v->setViewMode(QListView::ListMode); v->setGridSize(QSize()); v->setWordWrap(false);
                v->setFlow(L.view == "LIST" ? QListView::TopToBottom : QListView::LeftToRight);
                v->setSpacing(L.view == "LIST" ? 1 : 2);
            }
            v->setWrapping(true); v->setMovement(QListView::Static); v->setResizeMode(QListView::Adjust);
            v->setSelectionMode(w->selectionMode());
            v->setGeometry(w->rect()); v->show(); v->raise();
            v->doItemsLayout();
        }
    }
    L.rendering = false;
    if (L.cd.dlg) { cdPaintLv(L); cdAsk(L.cd); }
}
void lvLater(std::shared_ptr<Lv> L, double fx) {
    if (L->dirty) return;
    L->dirty = true;
    QTimer::singleShot(0, L->w, [L, fx] { L->dirty = false; lvRender(*L, fx); });
}
void lvSel(Dlg *d, int id, std::shared_ptr<Lv> L, int i, bool on) {
    if (i < 0 || i >= (int)L->rows.size() || L->rows[i].sel == on) return;
    note(d, id, "CHANGING", QString::number(i));          // v0.29.0: LVN_ITEMCHANGING, before the change (oodialog-wasm v0.41.0)
    L->rows[i].sel = on;
    lvLater(L, d->fx);
    note(d, id, "SEL", QString::number(i) + FS + (on ? "SELECTED" : "UNSELECTED"));
}
void lvFocus(Dlg *d, int id, std::shared_ptr<Lv> L, int i) {
    if (L->focusIdx == i) return;
    const int old = L->focusIdx;
    L->focusIdx = i;
    lvLater(L, d->fx);
    if (old >= 0 && old < (int)L->rows.size()) note(d, id, "FOC", QString::number(old) + FS + "UNFOCUSED");
    if (i >= 0) note(d, id, "FOC", QString::number(i) + FS + "FOCUSED");
}
void lvPick(Dlg *d, int id, std::shared_ptr<Lv> L, int i, Qt::KeyboardModifiers m) {   // a click or key chooses row i
    const bool ctrl = m & Qt::ControlModifier, shift = m & Qt::ShiftModifier;
    const int n = (int)L->rows.size();
    if (i < 0) { for (int k = 0; k < n; ++k) lvSel(d, id, L, k, false); return; }
    if (L->single || (!ctrl && !shift)) {
        for (int k = 0; k < n; ++k) if (k != i) lvSel(d, id, L, k, false);
        lvSel(d, id, L, i, true);
        L->anchor = i;
    } else if (ctrl) { lvSel(d, id, L, i, !L->rows[i].sel); L->anchor = i; }
    else {
        const int a = L->anchor < 0 ? i : L->anchor, lo = std::min(a, i), hi = std::max(a, i);
        for (int k = 0; k < n; ++k) lvSel(d, id, L, k, k >= lo && k <= hi);
    }
    lvFocus(d, id, L, i);
}
QString keysOf(Qt::KeyboardModifiers m) {
    QStringList k;
    if (m & Qt::ShiftModifier) k << "SHIFT";
    if (m & Qt::ControlModifier) k << "CONTROL";
    if (m & Qt::AltModifier) k << "ALT";
    return k.isEmpty() ? "NONE" : k.join(' ');
}
bool syntheticMouse = false;                         // set by the steps player when it clicks an item
/* LvCover: a list-view's ICON, SMALLICON and LIST view (a QListView) covers its tree widget; it follows the
 * tree's size, and each view's presses are kept (the tree's property oodPressAt, in the tree's pixels) so a
 * click can tell a state picture from the rest of its row (v0.32.0). */
/* LvTree (v0.18.0): a list-view's REPORT view. Qt scrolls sideways to show the cell a click makes current;
 * Windows' list-view moves only up and down to show an item. With oodialog-wasm v0.33.0 a program hears
 * BEGINSCROLL (upstream's editControl hides its edit on it), so the sideways scroll is undone unseen. */
class LvTree : public QTreeWidget {
public:
    using QTreeWidget::QTreeWidget;
    void scrollTo(const QModelIndex &ix, ScrollHint hint = EnsureVisible) override {
        QScrollBar *h = horizontalScrollBar();
        const int x = h->value();
        { QSignalBlocker quiet(h); QTreeWidget::scrollTo(ix, hint); h->setValue(x); }
    }
};
class LvCover : public QObject {
public:
    LvCover(QTreeWidget *tw, QListView *v) : QObject(tw), tw(tw), v(v) { tw->viewport()->installEventFilter(this); v->viewport()->installEventFilter(this); }
    bool eventFilter(QObject *o, QEvent *e) override {
        if (o == tw && e->type() == QEvent::Resize) v->setGeometry(tw->rect());
        if (e->type() == QEvent::MouseButtonPress && (o == tw->viewport() || o == v->viewport()))
            tw->setProperty("oodPressAt", static_cast<QWidget *>(o)->mapTo(tw, static_cast<QMouseEvent *>(e)->position().toPoint()));
        return false;
    }
    QTreeWidget *tw; QListView *v;
};
/* lvOnState(L, row): did the press that made this click fall on the row's state picture (its first STATE
 * width of pictures)?  The player's check box click sets oodStateClick instead. */
bool lvOnState(Lv &L, int row) {
    QTreeWidget *tw = L.w;
    if (tw->property("oodStateClick").toBool()) { tw->setProperty("oodStateClick", false); return true; }
    QTreeWidgetItem *it = tw->topLevelItem(row);
    if (!it || !it->data(0, Qt::UserRole + 8).isValid() || !tw->property("oodPressAt").isValid()) return false;
    const QPoint at = tw->property("oodPressAt").toPoint();
    const int sw = iconSize(L.il.get(), "STATE").width();
    QAbstractItemView *v = L.iv && L.iv->isVisible() ? (QAbstractItemView *)L.iv : tw;
    const QRect r = v->visualRect(tw->model()->index(row, 0)).translated(v->viewport()->mapTo(tw, QPoint(0, 0)));
    int left = r.left() + (v == tw ? 6 : 3);                  // where the picture starts: the tree's item padding, the list view's margin
    if (L.iv && v == L.iv && L.iv->viewMode() == QListView::IconMode) left = r.center().x() - L.iv->iconSize().width() / 2;
    return at.x() >= left - 2 && at.x() <= left + sw + 1;
}
/* ItemEvents (v0.33.0): a list-view's or tree-view's label editing (the EDIT style), drags and keys.
 * Editing: F2, a click on the label of the item that was already selected (after 500 ms, unless a
 * double click follows), or the edit message starts it: BEGINEDIT (item), and an edit over the label.
 * The program may answer op editCancel (its BEGINEDIT handler said no): the edit goes, and no ENDEDIT.
 * Enter, or the edit losing the focus, ends it: ENDEDIT (item SEP 1 SEP text); Escape: ENDEDIT (item
 * SEP 0 SEP ""). The label is not changed here: the program sets it when it keeps the text.
 * A drag: once the pointer has moved 4 pixels with a button down (as Windows' SM_CXDRAG), BEGINDRAG
 * (left) or BEGINRDRAG (right): "item SEP x y", the point the button went down, in the control.
 * item: a list-view's row index, a tree-view's item handle. A tree-view also sends KEYDOWN (the
 * virtual key) for each key. */
void tvRender(Tv &T);
void tvLater(std::shared_ptr<Tv> T);
void tvSelect(Dlg *d, int id, std::shared_ptr<Tv> T, int h, const QString &action);
/* v0.29.0: KEYDOWNEX's arguments, as the page gives them: "vKey FS shift control alt FS info", info as
   "numOff capsOff lShift lControl lAlt scrollOff" (Qt says nothing of the lock keys or of the side: off and left). */
QString keyEx(QKeyEvent *ke) {
    const Qt::KeyboardModifiers m = ke->modifiers();
    QString info = "numOff capsOff";
    if (m & Qt::ShiftModifier) info += " lShift";
    if (m & Qt::ControlModifier) info += " lControl";
    if (m & Qt::AltModifier) info += " lAlt";
    info += " scrollOff";
    return QString::number(virtualKey(ke->key(), m)) + FS + QString("%1 %2 %3").arg(m & Qt::ShiftModifier ? 1 : 0).arg(m & Qt::ControlModifier ? 1 : 0).arg(m & Qt::AltModifier ? 1 : 0) + FS + info;
}

class ItemEvents : public QObject {
public:
    ItemEvents(Dlg *d, int id, QTreeWidget *tw, std::shared_ptr<Lv> L, std::shared_ptr<Tv> T, bool editLabels)
        : QObject(tw), d(d), id(id), tw(tw), L(L), T(T), editLabels(editLabels) {
        timer.setSingleShot(true); timer.setInterval(500);
        QObject::connect(&timer, &QTimer::timeout, this, [this] { if (pending != -1) { const int i = pending; pending = -1; edit(i); } });
        tw->installEventFilter(this); tw->viewport()->installEventFilter(this);
        if (L && L->iv) { L->iv->installEventFilter(this); L->iv->viewport()->installEventFilter(this); }
    }
    QAbstractItemView *view() const { return L && L->iv && L->iv->isVisible() ? (QAbstractItemView *)L->iv : (QAbstractItemView *)tw; }
    QTreeWidgetItem *itemOf(int item) const {
        if (L) return item >= 0 && item < tw->topLevelItemCount() ? tw->topLevelItem(item) : nullptr;
        for (QTreeWidgetItemIterator it(tw); *it; ++it) if ((*it)->data(0, Qt::UserRole).toInt() == item) return *it;
        return nullptr;
    }
    int itemAt(QAbstractItemView *v, QPoint vp) const {   // -1 none
        const QModelIndex ix = v->indexAt(vp);
        if (!ix.isValid()) return -1;
        if (L) return ix.row();
        QTreeWidgetItem *it = tw->itemAt(vp);
        return it ? it->data(0, Qt::UserRole).toInt() : -1;
    }
    void clicked(int item, bool was) {                    // a click on an item; was: it was the selected item before
        timer.stop(); pending = -1;
        if (editLabels && was && !editing) { pending = item; timer.start(); }
    }
    void doubleClicked() { timer.stop(); pending = -1; }
    bool edit(int item) {
        end(true);
        if (L && L->dirty) { L->dirty = false; lvRender(*L, d->fx); }
        if (T && T->dirty) { T->dirty = false; tvRender(*T); }
        QTreeWidgetItem *it = itemOf(item);
        if (!it) return false;
        QAbstractItemView *v = view();
        const QModelIndex ix = L ? tw->model()->index(item, 0) : tw->model()->index(0, 0);
        if (L) v->scrollTo(ix); else tw->scrollToItem(it);
        QRect r = L ? v->visualRect(ix) : tw->visualItemRect(it);
        const bool pic = it->data(0, Qt::UserRole + 7).isValid() || it->data(0, Qt::UserRole + 8).isValid();
        const int left = r.left() + (pic ? v->iconSize().width() + 4 : 0) + 2;
        auto *ed = new QLineEdit(v->viewport());
        ed->setObjectName("ood-labeledit");
        ed->setText(it->text(0));
        ed->setGeometry(left, r.top(), std::max(60, r.right() - left), std::max(18, r.height()));
        ed->installEventFilter(this);
        ed->show();
        editing = ed; editItem = item;
        note(d, id, "BEGINEDIT", QString::number(item));
        if (editing == ed) { ed->setFocus(); ed->selectAll(); }
        return true;
    }
    void end(bool ok, bool silent = false) {
        if (!editing) return;
        QLineEdit *ed = editing; editing = nullptr;
        const QString text = ed->text();
        ed->removeEventFilter(this);
        if (ed->hasFocus()) view()->setFocus();           // (focus first, as oodialog-wasm v0.34.0: removing the focused field would send KILLFOCUS)
        ed->hide(); ed->deleteLater();
        if (!silent) note(d, id, "ENDEDIT", QString::number(editItem) + FS + (ok ? "1" : "0") + FS + (ok ? text : QString()));
    }
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type t = e->type();
        if (editing && o == editing) {
            if (t == QEvent::KeyPress || t == QEvent::ShortcutOverride) {
                const int k = static_cast<QKeyEvent *>(e)->key();
                if (k == Qt::Key_Return || k == Qt::Key_Enter || k == Qt::Key_Escape) {
                    if (t == QEvent::ShortcutOverride) { e->accept(); return true; }   // (not the dialog's default button, nor its Escape)
                    end(k != Qt::Key_Escape); return true;
                }
            }
            if (t == QEvent::FocusOut) end(true);
            return false;
        }
        QAbstractItemView *v = view();
        if (o == v->viewport() || o == tw->viewport() || (L && L->iv && o == L->iv->viewport())) {
            auto *vp = static_cast<QWidget *>(o);
            if (t == QEvent::MouseButtonPress && !editing) {
                auto *me = static_cast<QMouseEvent *>(e);
                const QPoint at = me->position().toPoint();
                const int item = itemAt(qobject_cast<QAbstractItemView *>(vp->parentWidget()) ? qobject_cast<QAbstractItemView *>(vp->parentWidget()) : v, at);
                press = {item >= 0, item, vp->mapTo(tw, at), me->button(), false, me->globalPosition().toPoint()};
                if (T) { T->pressing = true; T->pressSel = 0; }
                if (L) L->pressing = true;
            } else if (t == QEvent::MouseMove && press.on && !press.sent && static_cast<QMouseEvent *>(e)->buttons() != Qt::NoButton) {
                const QPoint g = static_cast<QMouseEvent *>(e)->globalPosition().toPoint();
                if (std::abs(g.x() - press.g.x()) >= 4 || std::abs(g.y() - press.g.y()) >= 4) {
                    press.sent = true;
                    timer.stop(); pending = -1;
                    if (L) lvLater(L, d->fx);             // (v0.18.1: Qt highlighted the pressed row; the program's selection is drawn again)
                    note(d, id, press.b == Qt::RightButton ? "BEGINRDRAG" : "BEGINDRAG", QString::number(press.item) + FS + QString::number(press.at.x()) + " " + QString::number(press.at.y()));
                }
            } else if (t == QEvent::MouseButtonRelease) {
                const bool dragged = press.sent, right = static_cast<QMouseEvent *>(e)->button() == Qt::RightButton;
                press.on = false;
                if (L) L->pressing = false;
                if (T && T->pressing) {                   // v0.18.1: the press's item is selected now, by a left click that did not drag
                    T->pressing = false;
                    const int h = T->pressSel; T->pressSel = 0;
                    if (h && !dragged && !right) tvSelect(d, id, T, h, "MOUSE");
                    else tvLater(T);
                }
                if (L && right) lvLater(L, d->fx);        // (a right press highlighted a row the program did not select)
            }
            else if (t == QEvent::MouseButtonDblClick) doubleClicked();
            return false;
        }
        if (t == QEvent::KeyPress && (o == tw || (L && L->iv && o == L->iv))) {
            auto *ke = static_cast<QKeyEvent *>(e);
            if (T) note(d, id, "KEYDOWN", QString::number(virtualKey(ke->key(), ke->modifiers())));
            note(d, id, "KEYDOWNEX", keyEx(ke));          // v0.29.0: the key and what upstream reads with GetAsyncKeyState
            if (ke->key() == Qt::Key_F2 && editLabels) {
                const int item = L ? L->focusIdx : T->selH;
                if ((L && item >= 0) || (T && item)) edit(item);
                return true;
            }
        }
        return false;
    }
    Dlg *d; int id; QTreeWidget *tw; std::shared_ptr<Lv> L; std::shared_ptr<Tv> T;
    bool editLabels;
    QPointer<QLineEdit> editing; int editItem = 0;
    QTimer timer; int pending = -1;
    struct { bool on = false; int item = 0; QPoint at; Qt::MouseButton b = Qt::LeftButton; bool sent = false; QPoint g; } press;
};
std::map<QTreeWidget *, ItemEvents *> itemEvents;
ItemEvents *itemEventsOf(QTreeWidget *w) { auto it = itemEvents.find(w); return it == itemEvents.end() ? nullptr : it->second; }
void lvWire(Dlg *d, int id, std::shared_ptr<Lv> L) {
    QTreeWidget *w = L->w;
    {                                                     // LVN_BEGINSCROLL when the view starts to move, LVN_ENDSCROLL when it rests 150 ms
        auto *rest = new QTimer(w); rest->setSingleShot(true); rest->setInterval(150);
        auto last = std::make_shared<QPoint>(0, 0), moved = std::make_shared<QPoint>(0, 0);
        auto scrolled = [d, id, w, L, rest, last, moved] {
            if (L->rendering) return;                     // rows the program puts in move nothing it should hear of
            const QPoint now(w->horizontalScrollBar()->value(), w->verticalScrollBar()->value());
            *moved = now - *last; *last = now;
            if (!rest->isActive()) note(d, id, "BEGINSCROLL", QString::number(moved->x()) + FS + QString::number(moved->y()));
            rest->start();
        };
        QObject::connect(rest, &QTimer::timeout, [d, id, moved] { note(d, id, "ENDSCROLL", QString::number(moved->x()) + FS + QString::number(moved->y())); });
        QObject::connect(w->verticalScrollBar(), &QScrollBar::valueChanged, scrolled);
        QObject::connect(w->horizontalScrollBar(), &QScrollBar::valueChanged, scrolled);
    }
    QObject::connect(w, &QTreeWidget::itemClicked, [d, id, L, w](QTreeWidgetItem *item, int col) {
        if (qEnvironmentVariableIsSet("OODQT_DEBUG")) fprintf(stderr, "oodqt: list-view %d itemClicked row %d col %d%s\n", id, w->indexOfTopLevelItem(item), col, L->rendering ? " (rendering)" : "");
        if (L->rendering) return;
        const int i = w->indexOfTopLevelItem(item);
        if (L->ex.contains("CHECKBOXES") && i >= 0 && item->data(0, Qt::UserRole + 8).isValid() && lvOnState(*L, i)) {   // v0.32.0: a STATE picture is the check box
            L->rows[i].chk = !L->rows[i].chk;
            note(d, id, "CHECK", QString::number(i) + FS + (L->rows[i].chk ? "CHECKED" : "UNCHECKED"));
            lvLater(L, d->fx);                            // (Windows draws the item again)
            return;
        }
        if (L->ex.contains("CHECKBOXES") && i >= 0 && (item->checkState(0) == Qt::Checked) != L->rows[i].chk) {
            L->rows[i].chk = item->checkState(0) == Qt::Checked;
            note(d, id, "CHECK", QString::number(i) + FS + (L->rows[i].chk ? "CHECKED" : "UNCHECKED"));
            if (L->cd.dlg) cdAsk(L->cd);                  // (Windows draws the item again)
            return;
        }
        const auto m = QApplication::keyboardModifiers();
        const bool was = i >= 0 && L->rows[i].sel && L->focusIdx == i;   // (before this click picks it)
        lvPick(d, id, L, i, m);
        note(d, id, "CLICK", QString::number(i) + FS + QString::number(col) + FS + keysOf(m));
        if (ItemEvents *ie = itemEventsOf(w)) ie->clicked(i, was && col == 0 && !(m & (Qt::ShiftModifier | Qt::ControlModifier)));
    });
    QObject::connect(w, &QTreeWidget::itemDoubleClicked, [d, id, L, w](QTreeWidgetItem *item, int col) {
        if (L->rendering) return;
        const int i = w->indexOfTopLevelItem(item);
        if (ItemEvents *ie = itemEventsOf(w)) ie->doubleClicked();
        // the second click of a double click is a click too, as the page's (Qt reports only the double click)
        const auto mods = QApplication::keyboardModifiers();
        lvPick(d, id, L, i, mods);
        note(d, id, "CLICK", QString::number(i) + FS + QString::number(col) + FS + keysOf(mods));
        note(d, id, "DBLCLK", QString::number(i) + FS + QString::number(col) + FS + keysOf(QApplication::keyboardModifiers()));
        if (i >= 0) note(d, id, "ACTIVATE", QString::number(i));
    });
    QObject::connect(w->header(), &QHeaderView::sectionClicked, [d, id](int col) { note(d, id, "COLUMNCLICK", QString::number(col)); });
    QObject::connect(w, &QTreeWidget::currentItemChanged, [d, id, L, w](QTreeWidgetItem *cur, QTreeWidgetItem *prev) {
        // no previous row: Qt making a row current on focus, which Windows does not report
        if (L->rendering || syntheticMouse || L->pressing || !cur || !prev || QApplication::mouseButtons() != Qt::NoButton) return;     // keyboard moves only; clicks pick above
        lvPick(d, id, L, w->indexOfTopLevelItem(cur), QApplication::keyboardModifiers());
    });
}
int lvNext(const Lv &L, int start, const QString &flags) {
    const bool back = flags.contains("PREV");
    const int n = (int)L.rows.size();
    for (int i = start + (back ? -1 : 1); i >= 0 && i < n; i += back ? -1 : 1) {
        if (flags.contains("SELECTED") && !L.rows[i].sel) continue;
        if (flags.contains("FOCUSED") && i != L.focusIdx) continue;
        return i;
    }
    return -1;
}
QString lvOp(Dlg *d, int id, std::shared_ptr<Lv> L, const QString &name, const QString &a, const QString &b, const QString &c2) {
    const int i = a.toInt();
    auto &cols = L->cols;
    auto &rows = L->rows;
    const int nc = (int)cols.size(), nr = (int)rows.size();
    if (name == "icon") { if (i < 0 || i >= nr) return "0"; rows[i].icon = b.toInt(); lvLater(L, d->fx); return "1"; }   // v0.30.0: the place of the item's picture, -1 none
    if (name == "getIcon") return i >= 0 && i < nr ? QString::number(rows[i].icon) : "-1";
    if (name == "simg") { if (i < 0 || i >= nr) return "0"; if (b.isEmpty()) return QString::number(rows[i].simg); rows[i].simg = b.toInt(); lvLater(L, d->fx); return "1"; }   // v0.32.0: the state image index, 0 none; b "" asks
    if (name == "insCol") {
        const QStringList p = b.split(FS);
        const int at = i < 0 || i > nc ? nc : i;
        cols.insert(cols.begin() + at, LvCol{p.value(0), p.value(1).toDouble(), p.value(2).isEmpty() ? "left" : p.value(2)});
        for (auto &r : rows) if (r.cells.size() > at) r.cells.insert(at, "");
        lvLater(L, d->fx); return QString::number(at);
    }
    if (name == "delCol") { if (i < 0 || i >= nc) return "0"; cols.erase(cols.begin() + i); for (auto &r : rows) if (i < r.cells.size()) r.cells.removeAt(i); lvLater(L, d->fx); return "1"; }
    if (name == "colCount") return QString::number(nc);
    if (name == "colInfo") return i >= 0 && i < nc ? cols[i].text + FS + QString::number(cols[i].w) + FS + cols[i].fmt : "";
    if (name == "setColWidth") { if (i < 0 || i >= nc) return "0"; cols[i].w = b.toDouble(); lvLater(L, d->fx); return "1"; }
    if (name == "setCol") {                               // v0.24.0: text FS width FS align [FS 1: an empty text is meant], each '' to leave it
        if (i < 0 || i >= nc) return "0";
        const QStringList q = b.split(FS);
        if (!q.value(0).isEmpty() || q.value(3) == "1") cols[i].text = q.value(0);
        if (!q.value(1).isEmpty()) cols[i].w = q.value(1).toDouble();
        if (!q.value(2).isEmpty()) cols[i].fmt = q.value(2);
        lvLater(L, d->fx); return "1";
    }
    if (name == "insRow") {
        const int at = i < 0 || i > nr ? nr : i;
        LvRow r; r.cells = b.split(FS); r.uid = ++L->uid;
        rows.insert(rows.begin() + at, r);
        if (L->focusIdx >= at) L->focusIdx++;
        note(d, id, "INSERTED", QString::number(at));     // v0.29.0: LVN_INSERTITEM
        lvLater(L, d->fx); return c2 == "U" ? QString::number(at) + " " + QString::number(r.uid) : QString::number(at);   // with 'U': the index and the new row's uid (v0.22.0)
    }
    if (name == "setCell") { if (i < 0 || i >= nr) return "0"; const int k = b.toInt(); while (rows[i].cells.size() <= k) rows[i].cells << ""; rows[i].cells[k] = c2; lvLater(L, d->fx); return "1"; }
    if (name == "cell") { const int k = b.toInt(); return i >= 0 && i < nr && k >= 0 && k < rows[i].cells.size() ? rows[i].cells[k] : ""; }
    if (name == "del") { if (i < 0 || i >= nr) return "0"; note(d, id, "DELETE", QString::number(i)); rows.erase(rows.begin() + i); if (L->focusIdx == i) L->focusIdx = -1; else if (L->focusIdx > i) L->focusIdx--; lvLater(L, d->fx); return "1"; }
    if (name == "clear") { note(d, id, "DELETEALL", ""); rows.clear(); L->focusIdx = -1; lvLater(L, d->fx); return "1"; }
    if (name == "next") return QString::number(lvNext(*L, i, b));
    if (name == "state") {
        if (i < 0 || i >= nr) return "0";
        if (b == "SELECT") { if (L->single) for (int k = 0; k < nr; ++k) if (k != i) lvSel(d, id, L, k, false); lvSel(d, id, L, i, true); }
        else if (b == "DESELECT") lvSel(d, id, L, i, false);
        else lvFocus(d, id, L, i);
        return "1";
    }
    if (name == "itemState") { if (i < 0 || i >= nr) return ""; QStringList s; if (rows[i].sel) s << "SELECTED"; if (i == L->focusIdx) s << "FOCUSED"; return s.join(' '); }
    if (name == "deselAll") { for (int k = 0; k < nr; ++k) lvSel(d, id, L, k, false); return "1"; }
    if (name == "check") {
        for (int k = 0; k < nr; ++k) if ((i < 0 || k == i) && rows[k].chk != (b == "1")) {
            rows[k].chk = b == "1";
            note(d, id, "CHECK", QString::number(k) + FS + (rows[k].chk ? "CHECKED" : "UNCHECKED"));
        }
        lvLater(L, d->fx); return "1";
    }
    if (name == "isChecked") return i >= 0 && i < nr && rows[i].chk ? "1" : "0";
    if (name == "ex") {
        if (a == "GET") { QStringList all(L->ex.begin(), L->ex.end()); return all.join(' '); }
        for (const QString &w : b.split(' ', Qt::SkipEmptyParts)) { if (a == "ADD") L->ex.insert(w); else L->ex.remove(w); }
        lvLater(L, d->fx); return "1";
    }
    if (name == "find") {
        const QString t = a.toLower();
        const int start = b.toInt();
        const bool partial = c2.contains('P'), wrap = c2.contains('W');
        for (int k = 1; k <= nr; ++k) {
            int j = start + k;
            if (j >= nr) { if (!wrap) break; j -= nr; }
            const QString v = rows[j].cells.value(0).toLower();
            if (partial ? v.startsWith(t) : v == t) return QString::number(j);
        }
        return "-1";
    }
    if (name == "view") { if (a.isEmpty()) return L->view; L->view = a; lvLater(L, d->fx); return "1"; }
    if (name == "uid") return i >= 0 && i < nr ? QString::number(rows[i].uid) : "0";
    if (name == "rect") {                               // getItemRect / getSubitemRect: a row, or one cell, in the control's client area
        QTreeWidgetItem *it = L->w->topLevelItem(a.toInt());
        if (!it) return "";
        QRect r = L->w->visualItemRect(it);
        if (!b.isEmpty() && b.toInt() >= 0) {
            const int col = b.toInt();
            if (col >= L->w->columnCount()) return "";
            r.setLeft(L->w->columnViewportPosition(col)); r.setWidth(L->w->columnWidth(col));
        }
        const int f = L->w->frameWidth();
        r.translate(L->w->viewport()->mapTo(L->w, QPoint(0, 0)) - QPoint(f, f));
        return QString("%1 %2 %3 %4").arg(r.left()).arg(r.top()).arg(r.left() + r.width()).arg(r.top() + r.height());
    }
    if (name == "hit") {                                // the row and column at a point of the control: "row col", row -1 for none
        QPoint vp = L->w->viewport()->mapFrom(L->w, QPoint(a.toInt(), b.toInt()));
        QTreeWidgetItem *it = L->w->itemAt(vp);
        if (!it) return "-1 0";
        const int col = std::max(0, L->w->columnAt(vp.x()));
        return QString::number(L->w->indexOfTopLevelItem(it)) + " " + QString::number(col);
    }
    if (name == "sort") {
        const int col = i, dir = b == "D" ? -1 : 1;
        std::stable_sort(rows.begin(), rows.end(), [col, dir](const LvRow &x, const LvRow &y) {
            QCollator coll; coll.setNumericMode(true);
            return dir * coll.compare(x.cells.value(col), y.cells.value(col)) < 0;
        });
        L->focusIdx = -1; lvLater(L, d->fx); return "1";
    }
    if (name == "order") {                              // v0.21.0: the rows in a new order, given as their uids; the others after, as they were
        std::vector<LvRow> out;
        std::vector<bool> taken(rows.size(), false);
        const int focusUid = L->focusIdx >= 0 && L->focusIdx < nr ? rows[L->focusIdx].uid : -1;
        for (const QString &u : a.split(' ', Qt::SkipEmptyParts))
            for (size_t k = 0; k < rows.size(); ++k) if (!taken[k] && rows[k].uid == u.toInt()) { out.push_back(rows[k]); taken[k] = true; break; }
        for (size_t k = 0; k < rows.size(); ++k) if (!taken[k]) out.push_back(rows[k]);
        rows = out;
        L->focusIdx = -1;
        for (size_t k = 0; k < rows.size(); ++k) if (rows[k].uid == focusUid) L->focusIdx = (int)k;
        lvLater(L, d->fx); return "1";
    }
    if (name == "uids") { QStringList v; for (auto &r : rows) v << QString::number(r.uid); return v.join(' '); }
    if (name == "row") return i >= 0 && i < nr ? rows[i].cells.join(FS) : QString();
    fprintf(stderr, "oodqt: op not implemented yet: lv.%s\n", qPrintable(name));
    return "";
}

void cdPaintTv(Tv &T) {
    const bool was = T.rendering; T.rendering = true;
    for (QTreeWidgetItemIterator it(T.w); *it; ++it) {
        auto nd = T.nodes.find((*it)->data(0, Qt::UserRole).toInt());
        if (nd == T.nodes.end() || !nd->second.painted) continue;
        QFont base = T.w->font(); if (nd->second.bold) base.setBold(true);
        cdApply(*it, 0, nd->second.cd, base);
    }
    T.rendering = was;
}
QString cdRowsTv(Tv &T) {                                  // the items in view, "item:level ..."
    QTreeWidget *w = T.w;
    QStringList out;
    for (QTreeWidgetItem *item = w->itemAt(QPoint(1, 1)); item; item = w->itemBelow(item)) {
        if (w->visualItemRect(item).top() >= w->viewport()->height()) break;
        int level = 0; for (QTreeWidgetItem *p = item->parent(); p; p = p->parent()) ++level;
        out << QString::number(item->data(0, Qt::UserRole).toInt()) + ":" + QString::number(level);
    }
    return out.join(' ');
}
void tvRender(Tv &T) {
    T.rendering = true;
    QTreeWidget *w = T.w;
    w->clear();
    {                                                 // the pictures' size: a state picture and the item's picture side by side, when there are state pictures
        QSize z = iconSize(T.il.get(), "NORMAL");
        bool anyState = false; for (auto &kv : T.nodes) if (kv.second.state > 0) anyState = true;
        if (anyState && T.il->lists.count("STATE")) { const QSize st = iconSize(T.il.get(), "STATE"); z = QSize(st.width() + 2 + z.width(), std::max(st.height(), z.height())); }
        if (w->iconSize() != z) w->setIconSize(z);
    }
    std::function<void(QTreeWidgetItem *, int)> add = [&](QTreeWidgetItem *parent, int h) {
        const TvNode &nd = T.nodes[h];
        auto *item = parent ? new QTreeWidgetItem(parent) : new QTreeWidgetItem(w);
        item->setText(0, nd.text);
        item->setData(0, Qt::UserRole, h);
        if (nd.bold) { QFont f = item->font(0); f.setBold(true); item->setFont(0, f); }
        if (h == T.dropH) { item->setBackground(0, QColor(0xcc, 0xe4, 0xff)); item->setData(0, Qt::UserRole + 10, true); }   // v0.33.0: the drop target
        {                                                 // its state picture (v0.32.0: picture n of STATE), then its picture, or its picture when selected (v0.30.0)
            const IconCell *sc = nd.state > 0 ? iconCell(T.il.get(), nd.state, "STATE") : nullptr;
            const IconCell *ic = iconCell(T.il.get(), h == T.selH && nd.simg >= 0 ? nd.simg : nd.img, "NORMAL");
            const QPixmap px = sideBySide(sc ? iconPix(*sc) : QPixmap(), ic ? iconPix(*ic) : QPixmap());
            if (!px.isNull()) item->setIcon(0, QIcon(px));
            if (ic) item->setData(0, Qt::UserRole + 7, ic->image + " " + iconAt(*ic));
            if (sc) item->setData(0, Qt::UserRole + 8, QString::number(nd.state) + " " + iconAt(*sc));
        }
        for (int k : nd.kids) add(item, k);
        item->setExpanded(nd.open);
        if (h == T.selH) { w->setCurrentItem(item); item->setSelected(true); }
    };
    for (int h : T.roots) add(nullptr, h);
    T.rendering = false;
    if (T.cd.dlg) { cdPaintTv(T); cdAsk(T.cd); }
}
void tvLater(std::shared_ptr<Tv> T) {
    if (T->dirty) return;
    T->dirty = true;
    QTimer::singleShot(0, T->w, [T] { T->dirty = false; tvRender(*T); });
}
bool tvOpen(Dlg *d, int id, std::shared_ptr<Tv> T, int h, const QString &how) {
    auto it = T->nodes.find(h);
    if (it == T->nodes.end()) return false;
    const bool open = how == "TOGGLE" ? !it->second.open : how == "EXPAND";
    if (it->second.open == open) return true;
    note(d, id, "EXPANDING", QString::number(h) + FS + (open ? "EXPANDED" : "COLLAPSED"));
    it->second.open = open;
    tvLater(T);
    note(d, id, "EXPANDED", QString::number(h) + FS + (open ? "EXPANDED" : "COLLAPSED"));
    return true;
}
void tvSelect(Dlg *d, int id, std::shared_ptr<Tv> T, int h, const QString &action) {
    if (T->selH == h) return;
    const int old = T->selH;
    note(d, id, "SELCHANGING", QString::number(old) + FS + QString::number(h) + FS + action);   // v0.29.0: TVN_SELCHANGING, before (oodWeb vetoes it, with willReply)
    T->selH = h;
    T->selSince.start();
    tvLater(T);
    note(d, id, "SELCHANGED", QString::number(old) + FS + QString::number(h) + FS + action);
}
std::vector<int> tvVisible(Tv &T) {
    std::vector<int> out;
    std::function<void(const std::vector<int> &)> walk = [&](const std::vector<int> &l) {
        for (int h : l) { out.push_back(h); if (T.nodes[h].open) walk(T.nodes[h].kids); }
    };
    walk(T.roots);
    return out;
}
void tvDrop(Tv &T, int h, const std::function<void(int)> &each = nullptr) {   // each: v0.29.0, TVN_DELETEITEM for the item and each below it, as Windows
    auto it = T.nodes.find(h);
    if (it == T.nodes.end()) return;
    const std::vector<int> kids = it->second.kids;
    for (int k : kids) tvDrop(T, k, each);
    if (each) each(h);
    T.nodes.erase(h);
    if (T.selH == h) T.selH = 0;
}
void tvWire(Dlg *d, int id, std::shared_ptr<Tv> T) {
    QTreeWidget *w = T->w;
    QObject::connect(w, &QTreeWidget::currentItemChanged, [d, id, T](QTreeWidgetItem *cur, QTreeWidgetItem *) {
        if (T->rendering || !cur) return;
        if (T->pressing && !syntheticMouse) { T->pressSel = cur->data(0, Qt::UserRole).toInt(); return; }   // (decided on release: ItemEvents)
        const bool mouse = syntheticMouse || QApplication::mouseButtons() != Qt::NoButton;
        tvSelect(d, id, T, cur->data(0, Qt::UserRole).toInt(), mouse ? "MOUSE" : "KEYBOARD");
    });
    auto toggled = [d, id, T](QTreeWidgetItem *item, bool open) {
        if (T->rendering) return;
        tvOpen(d, id, T, item->data(0, Qt::UserRole).toInt(), open ? "EXPAND" : "COLLAPSE");
    };
    QObject::connect(w, &QTreeWidget::itemClicked, [T, w](QTreeWidgetItem *item, int) {   // v0.33.0: a click on the selected item's label edits it
        if (T->rendering || !item) return;
        const int h = item->data(0, Qt::UserRole).toInt();
        if (ItemEvents *ie = itemEventsOf(w)) ie->clicked(h, h == T->selH && T->selSince.isValid() && T->selSince.elapsed() > 150);
    });
    QObject::connect(w, &QTreeWidget::itemDoubleClicked, [w](QTreeWidgetItem *, int) { if (ItemEvents *ie = itemEventsOf(w)) ie->doubleClicked(); });
    QObject::connect(w, &QTreeWidget::itemExpanded, [toggled](QTreeWidgetItem *i) { toggled(i, true); });
    QObject::connect(w, &QTreeWidget::itemCollapsed, [toggled](QTreeWidgetItem *i) { toggled(i, false); });
}
QString tvOp(Dlg *d, int id, std::shared_ptr<Tv> T, const QString &name, const QString &a, const QString &b, const QString &c2) {
    const int h = a.toInt();
    auto has = [&](int x) { return T->nodes.count(x) > 0; };
    auto sibs = [&](TvNode &x) -> std::vector<int> & { return x.parent ? T->nodes[x.parent].kids : T->roots; };
    if (name == "state") { if (!has(h)) return "0"; T->nodes[h].state = b.toInt(); tvLater(T); return "1"; }   // v0.32.0: picture b of the STATE list, 0 none
    if (name == "icon") {                                 // v0.30.0: the item's picture, and its picture when selected
        if (!has(h)) return "0";
        const QStringList q = b.split(' ', Qt::SkipEmptyParts);
        T->nodes[h].img = q.value(0).toInt(); T->nodes[h].simg = q.size() > 1 ? q[1].toInt() : T->nodes[h].img;
        tvLater(T); return "1";
    }
    if (name == "ins") {
        const QStringList p = c2.split(FS);
        const QString text = p.value(0), opts = p.value(1);
        const bool hasParent = has(h);
        const int nid = ++T->nextH;
        std::vector<int> &list = hasParent ? T->nodes[h].kids : T->roots;
        TvNode nd; nd.h = nid; nd.text = text; nd.parent = hasParent ? h : 0;
        nd.open = opts.contains("EXPANDED", Qt::CaseInsensitive); nd.bold = opts.contains("BOLD", Qt::CaseInsensitive);
        T->nodes[nid] = nd;
        if (b == "FIRST") list.insert(list.begin(), nid);
        else if (b == "SORT") { size_t k = 0; while (k < list.size() && sortCompare(T->nodes[list[k]].text, text) <= 0) ++k; list.insert(list.begin() + k, nid); }
        else if (b == "LAST" || b.isEmpty()) list.push_back(nid);
        else { auto at = std::find(list.begin(), list.end(), b.toInt()); if (at == list.end()) list.push_back(nid); else list.insert(at + 1, nid); }
        tvLater(T); return QString::number(nid);
    }
    if (name == "hit" || name == "rect") {              // v0.18.0: hitTestInfo and getItemRect, in the control's client area
        if (T->dirty) { T->dirty = false; tvRender(*T); }
        QTreeWidget *w = T->w;
        const int f = w->frameWidth();
        const QPoint vp = w->viewport()->mapTo(w, QPoint(0, 0)) - QPoint(f, f);   // the viewport in the client area
        auto textWidth = [&](QTreeWidgetItem *it) { return QFontMetrics(it->font(0)).horizontalAdvance(it->text(0)) + 6; };
        if (name == "hit") {
            const QPoint p = QPoint(a.toInt(), b.toInt()) - vp;
            QTreeWidgetItem *it = w->itemAt(p);
            if (!it) return "0 NOWHERE";
            const QRect cell = w->visualItemRect(it);
            QString where;
            if (p.x() >= cell.left() + textWidth(it)) where = "ONRIGHT";
            else if (p.x() >= cell.left()) where = "ONITEM ONLABEL";
            else if (p.x() >= cell.left() - w->indentation()) where = "ONBUTTON";
            else where = "ONINDENT";
            return QString::number(it->data(0, Qt::UserRole).toInt()) + " " + where;
        }
        for (QTreeWidgetItemIterator i(w); *i; ++i) {
            if ((*i)->data(0, Qt::UserRole).toInt() != h) continue;
            QRect r = w->visualItemRect(*i);
            if (r.isEmpty()) return "";                  // (the item is not shown)
            if (b == "1") r.setWidth(textWidth(*i));     // only its text
            else { r.setLeft(0); r.setWidth(w->viewport()->width()); }   // the whole row, as the page's row
            r.translate(vp);
            return QString("%1 %2 %3 %4").arg(r.left()).arg(r.top()).arg(r.left() + r.width()).arg(r.top() + r.height());
        }
        return "";
    }
    if (name == "del") { if (!has(h)) return "0"; auto &l = sibs(T->nodes[h]); l.erase(std::find(l.begin(), l.end(), h)); tvDrop(*T, h, [d, id](int k) { note(d, id, "DELETE", QString::number(k)); }); tvLater(T); return "1"; }
    if (name == "clear") { for (int r : std::vector<int>(T->roots)) tvDrop(*T, r, [d, id](int k) { note(d, id, "DELETE", QString::number(k)); }); T->nodes.clear(); T->roots.clear(); T->selH = 0; tvLater(T); return "1"; }
    if (name == "expand") return tvOpen(d, id, T, h, b) ? "1" : "0";
    if (name == "find") {
        const QString t = a.toLower();
        bool go = b.toInt() == 0;
        std::vector<int> all;
        std::function<void(const std::vector<int> &)> walk = [&](const std::vector<int> &l) { for (int x : l) { all.push_back(x); walk(T->nodes[x].kids); } };
        walk(T->roots);
        for (int x : all) {
            if (!go) { if (x == b.toInt()) go = true; continue; }
            const QString v = T->nodes[x].text.toLower();
            if (c2 == "1" ? v.startsWith(t) : v == t) return QString::number(x);
        }
        return "0";
    }
    if (name == "rel") {
        if (!has(h)) return "0";
        TvNode &nd = T->nodes[h];
        if (b == "CHILD") return QString::number(nd.kids.empty() ? 0 : nd.kids[0]);
        if (b == "PARENT") return QString::number(nd.parent);
        const std::vector<int> l = b.endsWith("VISIBLE") ? tvVisible(*T) : sibs(nd);
        auto at = std::find(l.begin(), l.end(), h);
        if (at == l.end()) return "0";
        if (b.startsWith("NEXT")) return QString::number(at + 1 == l.end() ? 0 : *(at + 1));
        return QString::number(at == l.begin() ? 0 : *(at - 1));
    }
    if (name == "kids") {                               // the children of an item; of item 0: the root items (v0.22.0)
        const std::vector<int> &l = has(h) ? T->nodes[h].kids : T->roots;
        QStringList v; for (int k : l) v << QString::number(k);
        return v.join(' ');
    }
    if (name == "order") {                              // these children first, in this order; the others after, as they were
        std::vector<int> &l = has(h) ? T->nodes[h].kids : T->roots;
        std::vector<int> want, rest;
        for (const QString &x : b.split(' ', Qt::SkipEmptyParts)) { const int k = x.toInt(); if (std::find(l.begin(), l.end(), k) != l.end() && std::find(want.begin(), want.end(), k) == want.end()) want.push_back(k); }
        for (int k : l) if (std::find(want.begin(), want.end(), k) == want.end()) rest.push_back(k);
        l = want; l.insert(l.end(), rest.begin(), rest.end());
        tvLater(T); return "1";
    }
    if (name == "special") {
        if (a == "FIRSTVISIBLE") {                        // v0.33.0: the first item whose row is in view
            if (T->dirty) { T->dirty = false; tvRender(*T); }
            if (QTreeWidgetItem *it = T->w->itemAt(QPoint(4, 1))) return QString::number(it->data(0, Qt::UserRole).toInt());
            return QString::number(T->roots.empty() ? 0 : T->roots[0]);
        }
        return QString::number(a == "ROOT" ? (T->roots.empty() ? 0 : T->roots[0]) : a == "SELECTED" ? T->selH : a == "DROPHIGHLIGHTED" ? T->dropH : 0);
    }
    if (name == "drop") {                                 // v0.33.0: the item drawn as a drop target, 0 none
        if (h != 0 && !has(h)) return "0";
        if (T->dropH != h) { T->dropH = h; tvLater(T); }
        return "1";
    }
    if (name == "top") {                                  // v0.33.0 makeFirstVisible: its parents open, its row at the top
        if (!has(h)) return "0";
        for (int p = T->nodes[h].parent; p; p = T->nodes[p].parent) T->nodes[p].open = true;
        T->dirty = false; tvRender(*T);
        for (QTreeWidgetItemIterator it(T->w); *it; ++it) if ((*it)->data(0, Qt::UserRole).toInt() == h) { T->w->scrollToItem(*it, QAbstractItemView::PositionAtTop); break; }
        return "1";
    }
    if (name == "info") {
        if (!has(h)) return "";
        TvNode &nd = T->nodes[h];
        QStringList s; if (nd.open) s << "EXPANDED"; if (nd.bold) s << "BOLD"; if (h == T->selH) s << "SELECTED"; if (h == T->dropH) s << "INDROP";
        return nd.text + FS + QString::number(nd.kids.size()) + FS + s.join(' ');
    }
    if (name == "text") return has(h) ? T->nodes[h].text : "";
    if (name == "modify") {
        if (!has(h)) return "0";
        TvNode &nd = T->nodes[h];
        const QStringList p = b.split(FS);
        const QString flag = p.value(0), text = p.value(1), opts = p.value(2);
        if (flag.contains('T')) nd.text = text;
        if (flag.contains('O')) {
            if (opts.contains("NOTBOLD")) nd.bold = false; else if (opts.contains("BOLD")) nd.bold = true;
            if (opts.contains("EXPANDED")) nd.open = !opts.contains("NOTEXPANDED");
        }
        tvLater(T); return "1";
    }
    if (name == "select") {
        if (h != 0 && !has(h)) return "0";
        int p = h ? T->nodes[h].parent : 0;
        while (p) { T->nodes[p].open = true; p = T->nodes[p].parent; }
        tvSelect(d, id, T, h, "UNKNOWN");
        tvLater(T); return "1";
    }
    fprintf(stderr, "oodqt: op not implemented yet: tv.%s\n", qPrintable(name));
    return "";
}

/* A tab control: the strip along the top at its own height, the page frame below.  Placed by
 * hand, not by a layout: a short control (only the strip, as the designer makes it) keeps its strip. */
/* cd.on: the program wants to colour this control's rows; cd.paint JSON: its answer.  A list-view's answer is
 * rows of [uid, [[column or -1 for the row, text colour, background, font], ...]]; a tree-view's rows of
 * [item, text colour, background, font].  '' leaves a value as drawn.  As oodialog-web.js v0.22.0. */
void cdOn(Dlg *d, int id, CdState &s, QTreeWidget *w, std::function<QString()> rows) {
    if (s.dlg) return;
    s.dlg = d; s.id = id;
    s.timer = new QTimer(w); s.timer->setSingleShot(true); s.timer->setInterval(30);
    CdState *ps = &s;
    QObject::connect(s.timer, &QTimer::timeout, [ps, rows] {
        const QString r = rows();
        if (r.isEmpty()) return;
        ps->busy = true;
        fire(ps->dlg->key, "CD", QString::number(ps->id), "ROWS", r);
    });
    QObject::connect(w->verticalScrollBar(), &QScrollBar::valueChanged, [ps] { cdAsk(*ps); });
}
QString cdOp(Dlg *d, int id, Ctl &c, const QString &name, const QString &a) {
    CdState &s = c.lv ? c.lv->cd : c.tv->cd;
    if (name == "on") {
        if (c.lv) { auto L = c.lv; cdOn(d, id, s, L->w, [L] { return cdRowsLv(*L); }); }
        else { auto T = c.tv; cdOn(d, id, s, T->w, [T] { return cdRowsTv(*T); }); }
        cdAsk(s); return "1";
    }
    if (name == "paint") {                               // the answer; '[]' says "as drawn"
        s.busy = false;
        if (s.again) { s.again = false; cdAsk(s); }
        const QJsonArray rows = QJsonDocument::fromJson(a.toUtf8()).array();
        if (c.lv) {
            std::map<int, LvRow *> by; for (LvRow &r : c.lv->rows) by[r.uid] = &r;
            for (const QJsonValue &row : rows) {
                const QJsonArray x = row.toArray();
                auto r = by.find(x.at(0).toInt()); if (r == by.end()) continue;
                r->second->cd.clear();
                for (const QJsonValue &cell : x.at(1).toArray()) { const QJsonArray p = cell.toArray(); r->second->cd.push_back(CdPaint{p.at(0).toInt(), p.at(1).toString(), p.at(2).toString(), p.at(3).toString()}); }
            }
            cdPaintLv(*c.lv);
        } else {
            for (const QJsonValue &row : rows) {
                const QJsonArray x = row.toArray();
                auto nd = c.tv->nodes.find(x.at(0).toInt()); if (nd == c.tv->nodes.end()) continue;
                nd->second.cd = CdPaint{0, x.at(1).toString(), x.at(2).toString(), x.at(3).toString()};
                nd->second.painted = true;
            }
            cdPaintTv(*c.tv);
        }
        return "1";
    }
    return "";
}

class TabBox : public QWidget {
public:
    QTabBar *bar = nullptr;
    QFrame *frame = nullptr;
    using QWidget::QWidget;
    void lay() {
        if (!bar || !frame) return;
        const int h = std::min(height(), bar->sizeHint().height());
        bar->setGeometry(0, 0, width(), h);
        frame->setGeometry(0, h, width(), std::max(0, height() - h));
    }
protected:
    void resizeEvent(QResizeEvent *) override { lay(); }
};

void tabRender(TabC &t) {
    t.rendering = true;
    while (t.bar->count()) t.bar->removeTab(0);
    for (const QString &s : t.tabs) t.bar->addTab(s);
    t.imgs.resize(t.tabs.size(), -1);
    t.bar->setIconSize(iconSize(t.il.get(), "NORMAL"));
    for (int i = 0; i < (int)t.tabs.size(); ++i)                       // each tab's picture, before its text (v0.30.0)
        if (const IconCell *ic = iconCell(t.il.get(), t.imgs[i], "NORMAL")) { t.bar->setTabIcon(i, QIcon(iconPix(*ic))); t.bar->setTabData(i, ic->image + " " + iconAt(*ic)); }
    if (t.cur >= 0) t.bar->setCurrentIndex(t.cur);
    t.bar->setStyleSheet(t.minTab >= 0 ? QString("QTabBar::tab { min-width: %1px; }").arg(t.minTab) : QString());   // TCM_SETMINTABWIDTH
    t.rendering = false;
    if (auto *tb = dynamic_cast<TabBox *>(t.box)) tb->lay();
}
QString tabOp(Dlg *d, std::shared_ptr<TabC> t, const QString &name, const QString &a, const QString &b) {
    const int i = a.toInt(), n = t->tabs.size();
    if (name == "ins") {
        const int at = i < 0 || i > n ? n : i;
        t->tabs.insert(at, b);
        t->imgs.resize(n, -1); t->imgs.insert(t->imgs.begin() + at, -1);
        if (t->cur < 0) t->cur = 0; else if (at <= t->cur) t->cur++;
        tabRender(*t); return QString::number(at);
    }
    if (name == "text") return i >= 0 && i < n ? t->tabs[i] : "";
    if (name == "icon") { if (i < 0 || i >= n) return "0"; t->imgs.resize(n, -1); t->imgs[i] = b.toInt(); tabRender(*t); return "1"; }   // v0.30.0: the place of its picture
    if (name == "setText") { if (i < 0 || i >= n) return "0"; t->tabs[i] = b; tabRender(*t); return "1"; }
    if (name == "selectText") {
        const QString want = a.toLower();
        for (int k = 0; k < n; ++k) if (plain(t->tabs[k]).toLower() == want || t->tabs[k].toLower() == want) { t->cur = k; tabRender(*t); return QString::number(k); }
        return "-1";
    }
    if (name == "itemRect") {                             // v0.24.0: one tab, in the control's own area
        if (i < 0 || i >= n || i >= t->bar->count()) return "";
        const QRect r = t->bar->tabRect(i).translated(t->bar->mapTo(t->box, QPoint(0, 0)));
        return QString("%1 %2 %3 %4").arg(r.left()).arg(r.top()).arg(r.right() + 1).arg(r.bottom() + 1);
    }
    if (name == "outer") { const QRect g = t->box->geometry(); return QString("%1 %2 %3 %4").arg(g.left()).arg(g.top()).arg(g.right() + 1).arg(g.bottom() + 1); }   // the whole control, in the client area
    if (name == "rect") {                                // the page area, relative to the dialog's client area
        const QRect g = t->box->geometry();
        const int top = g.top() + t->bar->sizeHint().height();
        return QString("%1 %2 %3 %4").arg(g.left() + 2).arg(top + 2).arg(g.right() + 1 - 2).arg(g.bottom() + 1 - 2);
    }
    Q_UNUSED(d);
    fprintf(stderr, "oodqt: op not implemented yet: tab.%s\n", qPrintable(name));
    return "";
}

/*---- date-time picker (v0.19.0, as the page draws its own from oodialog-wasm v0.34.0; before, Qt's QDateTimeEdit) ----
 * The text is a Windows date-time format string: d dd ddd dddd, M MM MMM MMMM, y yy yyy yyyy, h hh H HH, m mm,
 * s ss, t tt; X, XX, XXX ... are callback fields, whose text the program gives; 'text' is shown as it is ('' is
 * a quote); every other character too. Without a format the style decides, as Windows in English (United
 * States): SHORT and CENTURY M/d/yyyy, LONG dddd, MMMM d, yyyy, TIME h:mm:ss tt.
 * Keys: Left and Right go from field to field; Up and Down change the field (it wraps inside itself); digits
 * type a number; A and P set the half of the day; F4 or Alt+Down opens the calendar; F2 with CANPARSE edits the
 * text, which goes to the program (USERSTRING); Space with SHOWNONE ticks the box. In a callback field every key
 * but Left, Right and Tab goes to the program (WMKEYDOWN).
 * Notices: DATETIMECHANGE (iso SEP 1, or iso SEP 0 when SHOWNONE's box is clear) when the user changes the date;
 * DROPDOWN and CLOSEUP; FORMATQUERY (the callback fields, joined by spaces) once for a format; FORMAT (iso SEP
 * fields) whenever the date or format changes; WMKEYDOWN (field SEP iso SEP key code); USERSTRING (iso SEP text).
 * The program answers with the ops dtp.cbSize, dtp.cb and dtp.setUser. */
const char *DAY_NAMES[] = {"Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"};
const char *MONTH_NAMES[] = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"};
class OodDtp;
class OodDtpPop : public QWidget {                        // the calendar under the control: a head and 7 by 7 cells
public:
    OodDtpPop(QWidget *parent, OodDtp *owner) : QWidget(parent), owner(owner) { setObjectName("ood-dtp-pop"); setFocusPolicy(Qt::NoFocus); resize(7 * CW + 8, HH + 7 * CH + 8); }
    static constexpr int CW = 24, CH = 18, HH = 20;
    QDate first() const { const QDate m1(month.year(), month.month(), 1); return m1.addDays(-(m1.dayOfWeek() % 7)); }   // the Sunday on or before the 1st
    QString head() const { return QString::fromUtf8("◂") + MONTH_NAMES[month.month() - 1] + " " + QString::number(month.year()) + QString::fromUtf8("▸"); }
    QRect cellRect(int i) const { return QRect(4 + (i % 7) * CW, 4 + HH + CH + (i / 7) * CH, CW, CH); }
    void pressAt(QPoint p);
    void mousePressEvent(QMouseEvent *e) override { pressAt(e->position().toPoint()); }
    void paintEvent(QPaintEvent *) override;
    OodDtp *owner; QDate month;
};
class OodDtp : public QWidget {
public:
    struct Tok { bool lit; QString s; };
    OodDtp(QWidget *parent, Dlg *d, int id, const QString &opts) : QWidget(parent), d(d), id(id) {
        setObjectName("ood-dtp"); setFocusPolicy(Qt::StrongFocus);
        auto has = [&](const char *w) { return opts.split(' ', Qt::SkipEmptyParts).contains(w); };
        std_ = has("LONG") ? "LONG" : has("SHORT") ? "SHORT" : has("CENTURY") ? "SHORT" : has("TIME") ? "TIME" : "SHORT";
        canParse = has("CANPARSE"); showNone = has("SHOWNONE"); upDown = has("UPDOWN"); right = has("RIGHT");
        date = QDateTime::currentDateTime(); date.setTime(QTime(date.time().hour(), date.time().minute(), date.time().second()));
        if (showNone) {
            box = new QCheckBox(this); box->setObjectName("ood-dtp-check"); box->setChecked(true); box->setFocusPolicy(Qt::NoFocus);
            QObject::connect(box, &QCheckBox::clicked, this, [this] { boxChanged(); });
        }
        format("");
    }
    ~OodDtp() override { if (pop) qApp->removeEventFilter(this); }
    static QString iso(const QDateTime &t) { return t.toString("yyyy-MM-ddTHH:mm:ss"); }
    static int daysIn(const QDate &q) { return q.daysInMonth(); }
    bool spins() const { return upDown || std_ == "TIME"; }
    void boxChanged() { valid = box->isChecked(); update(); note(d, id, "DATETIMECHANGE", iso(date) + FS + (valid ? "1" : "0")); }
    static std::vector<Tok> tokens(const QString &f) {
        std::vector<Tok> out; int i = 0; const int n = f.size();
        while (i < n) {
            const QChar ch = f[i];
            if (ch == '\'') {
                int j = i + 1; QString t;
                while (j < n) { if (f[j] == '\'') { if (j + 1 < n && f[j + 1] == '\'') { t += '\''; j += 2; continue; } ++j; break; } t += f[j++]; }
                out.push_back({true, j == i + 2 && t.isEmpty() ? QString("'") : t}); i = j; continue;
            }
            if (QString("dMyhHmstXg").contains(ch)) { int j = i; while (j < n && f[j] == ch) ++j; out.push_back({false, f.mid(i, j - i)}); i = j; continue; }
            out.push_back({true, QString(ch)}); ++i;
        }
        return out;
    }
    QString text(const QString &f) const {
        const QChar k = f[0]; const int n = f.size();
        auto two = [](int v) { return QString("%1").arg(v, 2, 10, QChar('0')); };
        auto two2 = [&](int v) { return n == 1 ? QString::number(v) : two(v); };
        const QDate q = date.date(); const QTime t = date.time();
        if (k == 'd') return n <= 2 ? two2(q.day()) : n == 3 ? QString(DAY_NAMES[q.dayOfWeek() % 7]).left(3) : QString(DAY_NAMES[q.dayOfWeek() % 7]);
        if (k == 'M') return n <= 2 ? two2(q.month()) : n == 3 ? QString(MONTH_NAMES[q.month() - 1]).left(3) : QString(MONTH_NAMES[q.month() - 1]);
        if (k == 'y') return n == 1 ? QString::number(q.year() % 10) : n == 2 ? two(q.year() % 100) : QString::number(q.year());
        if (k == 'h') return two2(t.hour() % 12 ? t.hour() % 12 : 12);
        if (k == 'H') return two2(t.hour());
        if (k == 'm') return two2(t.minute());
        if (k == 's') return two2(t.second());
        if (k == 't') return QString(t.hour() < 12 ? "AM" : "PM").left(n == 1 ? 1 : 2);
        if (k == 'X') return cb.count(f) ? cb.at(f) : QString();
        return QString();                                 // g, gg: the era, not shown
    }
    QString viewText() const { QString s; for (const Tok &t : toks) s += t.lit ? t.s : text(t.s); return s; }
    QStringList cbFields() const { QStringList fs; for (const Tok &t : toks) if (!t.lit && t.s[0] == 'X' && !fs.contains(t.s)) fs << t.s; return fs; }
    void format(const QString &f) {                       // a new format: "" for the style's own
        fmt = f;
        toks = tokens(f.isEmpty() ? QString(std_ == "LONG" ? "dddd, MMMM d, yyyy" : std_ == "TIME" ? "h:mm:ss tt" : "M/d/yyyy") : f);
        cb.clear(); cbSize.clear(); asked.clear(); queried = false;
        fields.clear();
        for (int i = 0; i < (int)toks.size(); ++i) if (!toks[i].lit && toks[i].s[0] != 'g') fields.push_back(i);
        fieldIdx = fields.empty() ? -1 : fields[0];
        typed.clear(); typedAt = -1;
        update(); ask();
    }
    void ask() {                                          // ask the program for the text of the callback fields, once for a date and a format
        const QStringList fs = cbFields(); if (fs.isEmpty()) return;
        if (!queried) { queried = true; note(d, id, "FORMATQUERY", fs.join(' ')); }
        const QString key = iso(date) + "|" + fmt; if (asked == key) return; asked = key;
        note(d, id, "FORMAT", iso(date) + FS + fs.join(' '));
    }
    QDateTime clamp(const QDateTime &t) const {
        if (!dmin.isEmpty()) { const QDateTime lo(QDate::fromString(dmin.left(10), Qt::ISODate), QTime(0, 0, 0)); if (lo.isValid() && t < lo) return lo; }
        if (!dmax.isEmpty()) { const QDateTime hi(QDate::fromString(dmax.left(10), Qt::ISODate), QTime(23, 59, 59)); if (hi.isValid() && t > hi) return hi; }
        return t;
    }
    void user(QDateTime t) {                              // the user (or the program's answer to the user) changes the date
        t = clamp(t);
        const bool changed = t != date || (showNone && !valid);
        date = t; if (showNone) { valid = true; QSignalBlocker hush(box); box->setChecked(true); }
        update();
        if (changed) note(d, id, "DATETIMECHANGE", iso(t) + FS + "1");
        ask();
    }
    void program(const QDateTime &t) {                    // the program sets it: no DATETIMECHANGE; the callback fields are asked again
        if (!t.isValid()) return;
        date = clamp(t); if (showNone) { valid = true; QSignalBlocker hush(box); box->setChecked(true); }
        asked.clear(); update(); ask();
    }
    void none(bool tell) { if (!showNone) return; valid = false; { QSignalBlocker hush(box); box->setChecked(false); } update(); if (tell) note(d, id, "DATETIMECHANGE", iso(date) + FS + "0"); }
    static QDateTime withDate(const QDateTime &t, int y, int m, int day) { const QDate first(y, m, 1); return QDateTime(QDate(y, m, std::min(day, first.daysInMonth())), t.time()); }
    QDateTime step(const QString &f, const QDateTime &t, int delta) const {   // one field changed by delta; a field wraps inside itself
        auto wrap = [delta](int v, int lo, int hi) { const int n = hi - lo + 1; return ((v - lo + delta) % n + n) % n + lo; };
        const QChar k = f[0]; const QDate q = t.date(); const QTime c = t.time();
        if (k == 'd' && f.size() >= 3) return t.addDays(delta);
        if (k == 'd') return QDateTime(QDate(q.year(), q.month(), wrap(q.day(), 1, q.daysInMonth())), c);
        if (k == 'M') return withDate(t, q.year(), wrap(q.month(), 1, 12), q.day());
        if (k == 'y') return withDate(t, std::max(1601, std::min(9999, q.year() + delta)), q.month(), q.day());
        if (k == 'h' || k == 'H') return QDateTime(q, QTime(wrap(c.hour(), 0, 23), c.minute(), c.second()));
        if (k == 'm') return QDateTime(q, QTime(c.hour(), wrap(c.minute(), 0, 59), c.second()));
        if (k == 's') return QDateTime(q, QTime(c.hour(), c.minute(), wrap(c.second(), 0, 59)));
        if (k == 't') return QDateTime(q, QTime((c.hour() + 12) % 24, c.minute(), c.second()));
        return t;
    }
    bool digit(const QString &f, const QString &dg, QDateTime *out) {   // the date after a digit typed in a field; false to wait for more digits
        const QChar k = f[0];
        if (!QString("dMyhHms").contains(k) || (k == 'd' && f.size() > 2)) return false;
        const QDate q = date.date(); const QTime c = date.time();
        const int max = k == 'd' ? q.daysInMonth() : k == 'M' ? 12 : k == 'y' ? 9999 : k == 'h' ? 12 : k == 'H' ? 23 : 59, width = k == 'y' ? 4 : 2;
        QString t = typedAt == fieldIdx ? typed + dg : dg;
        if (t.size() > width || t.toInt() > max) t = dg;
        typed = t; typedAt = fieldIdx;
        const int v = t.toInt();
        if (k == 'y') { if (t.size() < 4) return false; *out = withDate(date, std::max(1601, v), q.month(), q.day()); return true; }
        if (v == 0 && QString("dMh").contains(k)) return false;
        if (k == 'd') *out = QDateTime(QDate(q.year(), q.month(), v), c);
        else if (k == 'M') *out = withDate(date, q.year(), v, q.day());
        else if (k == 'h') *out = QDateTime(q, QTime((v % 12) + (c.hour() >= 12 ? 12 : 0), c.minute(), c.second()));
        else if (k == 'H') *out = QDateTime(q, QTime(v, c.minute(), c.second()));
        else if (k == 'm') *out = QDateTime(q, QTime(c.hour(), v, c.second()));
        else *out = QDateTime(q, QTime(c.hour(), c.minute(), v));
        return true;
    }
    bool key(int k, Qt::KeyboardModifiers mods, const QString &txt) {   // true: the key was the picker's
        const bool isField = fieldIdx >= 0 && fieldIdx < (int)toks.size() && !toks[fieldIdx].lit;
        const QString f = isField ? toks[fieldIdx].s : QString();
        if (k == Qt::Key_Left || k == Qt::Key_Right) {
            auto it = std::find(fields.begin(), fields.end(), fieldIdx);
            if (it != fields.end()) { if (k == Qt::Key_Left && it != fields.begin()) fieldIdx = *(it - 1); if (k == Qt::Key_Right && it + 1 != fields.end()) fieldIdx = *(it + 1); }
            typed.clear(); typedAt = -1; update(); return true;
        }
        if (k == Qt::Key_Tab || k == Qt::Key_Backtab) return false;
        if (k == Qt::Key_F4 || (k == Qt::Key_Down && (mods & Qt::AltModifier))) { if (!spins()) drop(!pop); return true; }
        if (k == Qt::Key_Escape && pop) { drop(false); return true; }
        if (k == Qt::Key_F2 && canParse) { parse(); return true; }
        if (k == Qt::Key_Space && showNone) { box->setChecked(!box->isChecked()); boxChanged(); return true; }
        if (!isField) return false;
        if (f[0] == 'X') { note(d, id, "WMKEYDOWN", f + FS + iso(date) + FS + QString::number(virtualKey(k, mods))); return true; }
        if (k == Qt::Key_Up || k == Qt::Key_Down) { typed.clear(); typedAt = -1; user(step(f, date, k == Qt::Key_Up ? 1 : -1)); return true; }
        if (txt.size() == 1 && txt[0].isDigit()) { QDateTime n; if (digit(f, txt, &n)) user(n); else update(); return true; }
        if (f[0] == 't' && txt.size() == 1 && QString("apAP").contains(txt[0])) {
            const bool pm = txt[0].toLower() == 'p'; QDateTime n = date;
            if ((n.time().hour() >= 12) != pm) n.setTime(QTime((n.time().hour() + 12) % 24, n.time().minute(), n.time().second()));
            user(n); return true;
        }
        return false;
    }
    void keyPressEvent(QKeyEvent *e) override { if (!edit && key(e->key(), e->modifiers(), e->text())) e->accept(); else QWidget::keyPressEvent(e); }
    void spin(int delta) { setFocus(); key(delta > 0 ? Qt::Key_Up : Qt::Key_Down, Qt::NoModifier, QString()); }
    void pickField(int tokIdx) { if (tokIdx >= 0 && tokIdx < (int)toks.size() && !toks[tokIdx].lit) fieldIdx = tokIdx; typed.clear(); typedAt = -1; setFocus(); update(); }
    int fieldOfCb(const QString &name) const { for (int i = 0; i < (int)toks.size(); ++i) if (!toks[i].lit && toks[i].s == name) return i; return -1; }
    int cbWidth(const QString &name) const { return cbSize.count(name) ? cbSize.at(name) : 0; }
    void parse() {                                        // CANPARSE: the user types a text, the program makes a date of it (USERSTRING)
        if (edit) return;
        auto *in = new QLineEdit(this); in->setObjectName("ood-dtp-parse"); in->setFrame(false); in->setText(viewText());
        in->setGeometry(viewRect().adjusted(0, 1, 0, -1)); in->installEventFilter(this);
        edit = in; in->show(); in->setFocus(); in->selectAll(); update();
    }
    void endParse(bool send) {
        if (!edit) return;
        QLineEdit *in = edit; edit = nullptr;
        const QString t = in->text();
        in->removeEventFilter(this);
        setFocus();                                       // (focus first: removing the focused field would send KILLFOCUS)
        in->hide(); in->deleteLater(); update();
        if (send) note(d, id, "USERSTRING", iso(date) + FS + t);
    }
    void drop(bool open) {                                // the calendar under the control
        if (open == (pop != nullptr)) return;
        if (!open) { OodDtpPop *p = pop; pop = nullptr; qApp->removeEventFilter(this); p->hide(); p->deleteLater(); note(d, id, "CLOSEUP", ""); return; }
        note(d, id, "DROPDOWN", "");
        QWidget *host = window();
        pop = new OodDtpPop(host, this); pop->month = QDate(date.date().year(), date.date().month(), 1);
        QPoint at = mapTo(host, QPoint(0, height()));
        if (right) at.setX(at.x() + width() - pop->width());
        pop->move(at); pop->show(); pop->raise();
        qApp->installEventFilter(this);                   // a press anywhere else closes it
    }
    bool eventFilter(QObject *o, QEvent *e) override {
        if (edit && o == edit) {
            if (e->type() == QEvent::KeyPress || e->type() == QEvent::ShortcutOverride) {
                const int k = static_cast<QKeyEvent *>(e)->key();
                if (k == Qt::Key_Return || k == Qt::Key_Enter || k == Qt::Key_Escape) {
                    if (e->type() == QEvent::ShortcutOverride) { e->accept(); return true; }
                    endParse(k != Qt::Key_Escape); return true;
                }
            }
            if (e->type() == QEvent::FocusOut) endParse(true);
            return false;
        }
        if (pop && e->type() == QEvent::MouseButtonPress) {
            auto *w = qobject_cast<QWidget *>(o);
            if (w && w != pop && !pop->isAncestorOf(w) && w != this && !isAncestorOf(w) && !w->inherits("QWindow")) drop(false);
        }
        return false;
    }
    QRect buttonRect() const { return QRect(width() - 17, 1, 16, height() - 2); }
    QRect viewRect() const { const int x = 3 + (box ? 19 : 0); return QRect(x, 0, width() - 17 - x, height()); }
    void resizeEvent(QResizeEvent *) override { if (box) box->setGeometry(3, (height() - 16) / 2, 16, 16); if (edit) edit->setGeometry(viewRect().adjusted(0, 1, 0, -1)); }
    void mousePressEvent(QMouseEvent *e) override {
        const QPoint p = e->position().toPoint();
        setFocus();
        if (buttonRect().contains(p)) { if (spins()) spin(p.y() < height() / 2 ? 1 : -1); else drop(!pop); return; }
        for (auto &fr : fieldRects) if (fr.second.contains(p)) { pickField(fr.first); return; }
        typed.clear(); typedAt = -1; update();
    }
    void focusInEvent(QFocusEvent *) override { update(); }
    void focusOutEvent(QFocusEvent *) override { typed.clear(); typedAt = -1; update(); }
    void paintEvent(QPaintEvent *) override {
        QPainter p(this);
        p.fillRect(rect(), isEnabled() ? Qt::white : palette().window().color());
        p.setPen(QColor(0x7a, 0x7a, 0x7a)); p.drawRect(rect().adjusted(0, 0, -1, -1));
        const QRect v = viewRect(); const QFontMetrics fm(font());
        const bool focused = (hasFocus() || (box && box->hasFocus())) && !edit;
        fieldRects.clear();
        if (!edit) {
            p.setClipRect(v);
            int x = v.left();
            for (int i = 0; i < (int)toks.size(); ++i) {
                const Tok &t = toks[i];
                const QString s = t.lit ? t.s : text(t.s);
                int w = fm.horizontalAdvance(s);
                if (!t.lit && t.s[0] == 'X') w = std::max(w, cbWidth(t.s));
                const QRect r(x, (height() - fm.height()) / 2, w, fm.height());
                if (!t.lit) fieldRects.push_back({i, r.adjusted(0, -3, 0, 3)});
                const bool sel = !t.lit && focused && i == fieldIdx;
                if (sel) p.fillRect(r, QColor(0x00, 0x60, 0xc0));
                p.setPen(sel ? QColor(Qt::white) : showNone && !valid ? QColor(0x88, 0x88, 0x88) : isEnabled() ? QColor(Qt::black) : palette().color(QPalette::Disabled, QPalette::Text));
                p.drawText(r, Qt::AlignLeft | Qt::AlignVCenter, s);
                x += w;
            }
            p.setClipping(false);
        }
        const QRect b = buttonRect();
        p.setPen(QColor(0xcc, 0xcc, 0xcc)); p.drawLine(b.left(), b.top(), b.left(), b.bottom());
        p.setPen(Qt::NoPen); p.setBrush(QColor(0x33, 0x33, 0x33));
        auto tri = [&](QPoint c, bool up) { const int s = 3; QPolygon g; if (up) g << QPoint(c.x() - s, c.y() + 2) << QPoint(c.x() + s, c.y() + 2) << QPoint(c.x(), c.y() - 2); else g << QPoint(c.x() - s, c.y() - 2) << QPoint(c.x() + s, c.y() - 2) << QPoint(c.x(), c.y() + 2); p.drawPolygon(g); };
        if (spins()) { tri(QPoint(b.center().x() + 1, b.top() + b.height() / 4), true); tri(QPoint(b.center().x() + 1, b.top() + 3 * b.height() / 4), false); }
        else tri(QPoint(b.center().x() + 1, b.center().y()), false);
        if (focused) { QPen dot(Qt::black, 1, Qt::DotLine); p.setPen(dot); p.setBrush(Qt::NoBrush); p.drawRect(rect().adjusted(3, 3, -4, -4)); }
    }
    QSize sizeHint() const override { return QSize(QFontMetrics(font()).horizontalAdvance(viewText()) + 30 + (box ? 19 : 0), QFontMetrics(font()).height() + 8); }
    Dlg *d; int id;
    QString std_; bool canParse = false, showNone = false, upDown = false, right = false;
    QDateTime date; bool valid = true;
    std::map<QString, QString> cb; std::map<QString, int> cbSize;
    QString dmin, dmax, fmt, asked; bool queried = false;
    std::vector<Tok> toks; std::vector<int> fields; int fieldIdx = -1;
    QString typed; int typedAt = -1;
    QCheckBox *box = nullptr; QPointer<QLineEdit> edit; OodDtpPop *pop = nullptr;
    std::vector<std::pair<int, QRect>> fieldRects;
};
void OodDtpPop::pressAt(QPoint p) {
    if (p.y() < 4 + HH) {                                 // the head: the month before, the month after
        if (p.x() < 24) month = month.addMonths(-1); else if (p.x() > width() - 24) month = month.addMonths(1);
        update(); return;
    }
    for (int i = 0; i < 42; ++i) if (cellRect(i).contains(p)) {
        const QDate day = first().addDays(i);
        OodDtp *o = owner; const QDateTime n(day, o->date.time());
        o->drop(false); o->user(n);                       // (this is deleted later: nothing of it is used after)
        return;
    }
}
void OodDtpPop::paintEvent(QPaintEvent *) {
    QPainter p(this);
    p.fillRect(rect(), Qt::white); p.setPen(QColor(0x7a, 0x7a, 0x7a)); p.drawRect(rect().adjusted(0, 0, -1, -1));
    QFont f = font(); f.setPixelSize(12); p.setFont(f);
    QFont bold = f; bold.setBold(true);
    p.setPen(Qt::black);
    p.drawText(QRect(4, 4, 20, HH), Qt::AlignCenter, QString::fromUtf8("◂")); p.drawText(QRect(width() - 24, 4, 20, HH), Qt::AlignCenter, QString::fromUtf8("▸"));
    p.setFont(bold); p.drawText(QRect(24, 4, width() - 48, HH), Qt::AlignCenter, QString(MONTH_NAMES[month.month() - 1]) + " " + QString::number(month.year())); p.setFont(f);
    p.setPen(QColor(0x55, 0x55, 0x55));
    for (int k = 0; k < 7; ++k) p.drawText(QRect(4 + k * CW, 4 + HH, CW, CH), Qt::AlignCenter, QString(DAY_NAMES[k]).left(2));
    for (int i = 0; i < 42; ++i) {
        const QDate day = first().addDays(i); const QRect r = cellRect(i);
        const bool sel = day == owner->date.date();
        if (sel) p.fillRect(r, QColor(0x00, 0x60, 0xc0));
        p.setPen(sel ? QColor(Qt::white) : day.month() != month.month() ? QColor(0xaa, 0xaa, 0xaa) : QColor(Qt::black));
        p.drawText(r, Qt::AlignCenter, QString::number(day.day()));
    }
}
OodDtp *dtpOf(Ctl *c) { return c ? dynamic_cast<OodDtp *>(c->main) : nullptr; }
QString dtpViewText(QWidget *w) { auto *p = dynamic_cast<OodDtp *>(w); return p ? p->viewText() : QString(); }
QList<OodDtp *> dtpsIn(QWidget *root) {                   // the pickers shown under a widget, in creation order (OodDtp has no meta object of its own: by name)
    QList<OodDtp *> out;
    if (root) for (QWidget *w : root->findChildren<QWidget *>("ood-dtp")) if (auto *p = dynamic_cast<OodDtp *>(w); p && p->isVisible()) out << p;
    return out;
}
void udSet(Dlg *d, Ctl &u, int pos) {
    u.pos = std::max(u.lo, std::min(u.hi, pos));
    auto b = d->ctrls.find(u.buddy);
    if (b == d->ctrls.end() || !u.buddyInt || b->second.kind != "EDIT") return;
    if (auto *e = qobject_cast<QLineEdit *>(b->second.main)) {
        QSignalBlocker hush(e);
        e->setText(QString::number(u.pos));
    }
    cmd(d, b->second, 0x400); cmd(d, b->second, 0x300);
}

/*---- month calendar (MONTHCALENDAR): behaviour as in oodialog-web.js v0.16.0 ----
 * A QCalendarWidget with a "Today:" line under it (NOTODAY leaves it out).  The days shown are 42 from
 * the first cell; Qt starts a month that begins on the first day of the week one row down, so the first
 * cell is the week before, and GETDAYSTATE and dayState count months from the month of that first cell.
 * Bold days are one bit mask a month (bit 0 is the 1st), as MCN_GETDAYSTATE has them. */
struct Mc {
    QCalendarWidget *cal = nullptr;
    QToolButton *foot = nullptr;
    QDate sel, today, min, max;
    std::map<int, quint32> bold;                    // year * 12 + month - 1 -> mask
    int firstDay = 0;                               // 0 Sunday ... 6 Saturday, as the page counts
    bool noToday = false, dayState = false, quiet = false;
    QDate shownMonth;                               // the first of the month shown
    int delta = 0;                                  // v0.28.0: MCM_SETMONTHDELTA, months a scroll moves; 0 is the default, the months shown (one)
    QString mode = "month";                         // v0.29.0: the view, as Windows' calendar from Vista: month, year, decade, century
    QDate view;                                     // the year (and month) the year, decade and century views show
    QWidget *views = nullptr; QToolButton *vTitle = nullptr; QGridLayout *vGrid = nullptr;
};
const char *MONTHS[] = {"January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"};
QString mcIso(const QDate &d) { return d.toString("yyyy-MM-dd") + "T00:00:00"; }
QDate mcDate(const QString &v) { return QDate::fromString(v.trimmed().left(10), Qt::ISODate); }
QDate mcFirstShown(const Mc &m) {
    const QDate first = m.shownMonth;
    int col = (first.dayOfWeek() % 7 - m.firstDay + 7) % 7;   // dayOfWeek: Monday 1 .. Sunday 7
    if (col == 0) col = 7;                                    // Qt shows the week before a month that starts a row
    return first.addDays(-col);
}
void mcPaint(Mc &m) {
    QSignalBlocker hush(m.cal);
    m.cal->setDateTextFormat(QDate(), QTextCharFormat());
    const QDate f = mcFirstShown(m);
    for (int k = 0; k < 42; ++k) {
        const QDate d = f.addDays(k);
        auto it = m.bold.find(d.year() * 12 + d.month() - 1);
        if (it == m.bold.end() || !((it->second >> (d.day() - 1)) & 1)) continue;
        QTextCharFormat b; b.setFontWeight(QFont::Bold);
        m.cal->setDateTextFormat(d, b);
    }
    if (m.foot) { m.foot->setText("Today: " + QString("%1/%2/%3").arg(m.today.month()).arg(m.today.day()).arg(m.today.year())); m.foot->setVisible(!m.noToday); }
}
/* v0.29.0: the year, decade and century views (oodialog-wasm v0.42.0): the year's months; the decade's years,
   with one either side; the century's decades, with one either side.  The title goes up a view, a cell down
   one; MCN_VIEWCHANGE goes to the program at each change ("new FS old").  In the month view the title is
   QCalendarWidget's month and year buttons. */
void mcShow(Dlg *d, int id, Mc &m, const QDate &day, bool ask);
void mcRenderViews(Dlg *d, int id, Mc &m);
const QStringList MC_VIEWS = {"month", "year", "decade", "century"};
void mcSetView(Dlg *d, int id, Mc &m, const QString &view) {
    const QString old = m.mode;
    if (view == old || !MC_VIEWS.contains(view)) return;
    if (old == "month") m.view = m.shownMonth.isValid() ? m.shownMonth : QDate(m.sel.year(), m.sel.month(), 1);
    m.mode = view;
    if (view == "month") { m.views->hide(); m.cal->show(); mcShow(d, id, m, m.view, true); }
    else { m.cal->hide(); m.views->show(); mcRenderViews(d, id, m); }
    note(d, id, "VIEWCHANGE", view + FS + old);
}
void mcRenderViews(Dlg *d, int id, Mc &m) {
    while (QLayoutItem *it = m.vGrid->takeAt(0)) { if (it->widget()) it->widget()->deleteLater(); delete it; }
    const int y = m.view.year();
    auto cell = [&](int k, const QString &text, bool other, bool sel, std::function<void()> down) {
        auto *b = new QToolButton(m.views);
        b->setObjectName("ood-mc-cell"); b->setText(text); b->setAutoRaise(true); b->setFocusPolicy(Qt::NoFocus);
        b->setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Expanding);
        b->setStyleSheet(QString("QToolButton{border:1px solid %1;%2%3}").arg(sel ? "#3399ff" : "transparent").arg(other ? "color:#999;" : "").arg(sel ? "background:#cce4f7;" : ""));
        QObject::connect(b, &QToolButton::clicked, b, [down] { down(); });
        m.vGrid->addWidget(b, k / 4, k % 4);
    };
    Mc *mp = &m;
    if (m.mode == "year") {
        m.vTitle->setText(QString::number(y));
        for (int k = 0; k < 12; ++k)
            cell(k, QLocale(QLocale::English).monthName(k + 1, QLocale::ShortFormat), false, k + 1 == m.sel.month() && y == m.sel.year(),
                 [d, id, mp, y, k] { mp->view = QDate(y, k + 1, 1); mcSetView(d, id, *mp, "month"); });
    } else if (m.mode == "decade") {
        const int d0 = y / 10 * 10;
        m.vTitle->setText(QString("%1-%2").arg(d0).arg(d0 + 9));
        for (int k = -1; k < 11; ++k) {
            const int yy = d0 + k;
            cell(k + 1, QString::number(yy), k < 0 || k > 9, yy == m.sel.year(), [d, id, mp, yy] { mp->view = QDate(yy, mp->view.month(), 1); mcSetView(d, id, *mp, "year"); });
        }
    } else {
        const int c0 = y / 100 * 100;
        m.vTitle->setText(QString("%1-%2").arg(c0).arg(c0 + 99));
        for (int k = -1; k < 11; ++k) {
            const int dd = c0 + k * 10;
            cell(k + 1, QString("%1-%2").arg(dd).arg(dd + 9), k < 0 || k > 9, false, [d, id, mp, dd, y] { mp->view = QDate(dd + y % 10, mp->view.month(), 1); mcSetView(d, id, *mp, "decade"); });
        }
    }
}
void mcViewsMake(Dlg *d, int id, Mc &m, QWidget *box, QVBoxLayout *lay) {
    m.views = new QWidget(box);
    m.views->setObjectName("ood-mc-views");
    auto *v = new QVBoxLayout(m.views); v->setContentsMargins(2, 2, 2, 2); v->setSpacing(2);
    auto *head = new QHBoxLayout; head->setSpacing(2);
    auto *prev = new QToolButton(m.views); prev->setObjectName("ood-mc-vprev"); prev->setText(QString::fromUtf8("\u2039")); prev->setAutoRaise(true); prev->setFocusPolicy(Qt::NoFocus);
    auto *next = new QToolButton(m.views); next->setObjectName("ood-mc-vnext"); next->setText(QString::fromUtf8("\u203a")); next->setAutoRaise(true); next->setFocusPolicy(Qt::NoFocus);
    m.vTitle = new QToolButton(m.views); m.vTitle->setObjectName("ood-mc-title"); m.vTitle->setAutoRaise(true); m.vTitle->setFocusPolicy(Qt::NoFocus);
    m.vTitle->setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Preferred);
    head->addWidget(prev); head->addWidget(m.vTitle, 1); head->addWidget(next);
    v->addLayout(head);
    m.vGrid = new QGridLayout; m.vGrid->setSpacing(2);
    v->addLayout(m.vGrid, 1);
    Mc *mp = &m;
    auto step = [d, id, mp](int by) {
        const int months = mp->mode == "year" ? 12 : mp->mode == "decade" ? 120 : 1200;
        mp->view = mp->view.addMonths(by * months); mcRenderViews(d, id, *mp);
    };
    QObject::connect(prev, &QToolButton::clicked, prev, [step] { step(-1); });
    QObject::connect(next, &QToolButton::clicked, next, [step] { step(1); });
    QObject::connect(m.vTitle, &QToolButton::clicked, m.vTitle, [d, id, mp] {
        const int i = MC_VIEWS.indexOf(mp->mode);
        if (i >= 0 && i + 1 < MC_VIEWS.size()) mcSetView(d, id, *mp, MC_VIEWS[i + 1]);
    });
    lay->insertWidget(1, m.views, 1);
    m.views->hide();
    // the month view's title, QCalendarWidget's month and year buttons, goes up to the year view, as Windows' title does
    struct Up : QObject {
        Dlg *d; int id; Mc *m;
        Up(Dlg *d, int id, Mc *m, QObject *p) : QObject(p), d(d), id(id), m(m) {}
        bool eventFilter(QObject *, QEvent *e) override {
            if (e->type() == QEvent::MouseButtonPress && static_cast<QMouseEvent *>(e)->button() == Qt::LeftButton) { mcSetView(d, id, *m, "year"); return true; }
            return false;
        }
    };
    auto *up = new Up(d, id, mp, m.cal);
    for (const char *n : {"qt_calendar_monthbutton", "qt_calendar_yearbutton"}) if (QWidget *w = m.cal->findChild<QWidget *>(n)) w->installEventFilter(up);
}
void mcShow(Dlg *d, int id, Mc &m, const QDate &day, bool ask) {    // bring the month of day into view; the program is asked for its bold days
    const QDate month(day.year(), day.month(), 1);
    const bool moved = month != m.shownMonth;
    m.shownMonth = month;
    m.quiet = true;
    m.cal->setCurrentPage(day.year(), day.month());
    m.quiet = false;
    mcPaint(m);
    if (moved && ask && m.dayState) {
        const QDate f = mcFirstShown(m);
        note(d, id, "GETDAYSTATE", mcIso(QDate(f.year(), f.month(), 1)) + FS + "3");
    }
}
void mcPick(Dlg *d, int id, Mc &m, const QDate &day, bool byUser) {
    if (!day.isValid() || (m.min.isValid() && day < m.min) || (m.max.isValid() && day > m.max)) return;
    m.sel = day;
    { QSignalBlocker hush(m.cal); m.cal->setSelectedDate(day); }
    mcShow(d, id, m, day, byUser);
    if (byUser) { const QString e = mcIso(day) + FS + mcIso(day); note(d, id, "SELCHANGE", e); note(d, id, "SELECT", e); }
}
void mcBold(Mc &m, const QDate &from, const QString &masks) {
    int k = 0;
    for (const QString &v : masks.split(' ', Qt::SkipEmptyParts)) {
        const QDate d = from.addMonths(k++);
        m.bold[d.year() * 12 + d.month() - 1] = (quint32)v.toLongLong();
    }
    mcPaint(m);
}
QString mcOp(Dlg *d, int id, Mc &m, const QString &name, const QString &a, const QString &b) {
    if (name == "get") return mcIso(m.sel);
    if (name == "view") {                                 // v0.29.0: MCM_SETCURRENTVIEW with a, MCM_GETCURRENTVIEW without
        if (a.isEmpty()) return m.mode;
        if (!MC_VIEWS.contains(a)) return "0";
        mcSetView(d, id, m, a); return "1";
    }
    if (name == "set") { const QDate v = mcDate(a); if (!v.isValid()) return "0"; m.sel = v; { QSignalBlocker hush(m.cal); m.cal->setSelectedDate(v); } mcShow(d, id, m, v, false); return "1"; }
    if (name == "today") { if (!a.isEmpty()) { m.today = mcDate(a); mcPaint(m); } return mcIso(m.today); }
    if (name == "range") {
        m.min = mcDate(a); m.max = mcDate(b);
        { QSignalBlocker hush(m.cal); m.cal->setDateRange(m.min.isValid() ? m.min : QDate(1601, 1, 1), m.max.isValid() ? m.max : QDate(9999, 12, 31)); }
        if (m.min.isValid() && m.sel < m.min) m.sel = m.min;
        if (m.max.isValid() && m.sel > m.max) m.sel = m.max;
        { QSignalBlocker hush(m.cal); m.cal->setSelectedDate(m.sel); }
        mcShow(d, id, m, m.sel, false);
        return "1";
    }
    if (name == "getRange") return (m.min.isValid() ? mcIso(m.min) : QString()) + FS + (m.max.isValid() ? mcIso(m.max) : QString());
    if (name == "months") {                                  // P: with the days of the months before and after; else the whole month
        if (a != "P") return mcIso(m.shownMonth) + FS + mcIso(m.shownMonth.addMonths(1).addDays(-1)) + FS + "1";
        const QDate f = mcFirstShown(m), l = f.addDays(41);
        return mcIso(f) + FS + mcIso(l) + FS + QString::number((l.year() - f.year()) * 12 + l.month() - f.month() + 1);
    }
    if (name == "dayState") { const QDate f = mcFirstShown(m); mcBold(m, QDate(f.year(), f.month(), 1), a); return "1"; }
    if (name == "dayStateFrom") { const QDate f = mcDate(a); if (!f.isValid()) return "0"; mcBold(m, QDate(f.year(), f.month(), 1), b); return "1"; }
    if (name == "firstDay") {                                // Windows: 0 is Monday
        if (!a.isEmpty()) {
            m.firstDay = (a.toInt() + 1) % 7;
            QSignalBlocker hush(m.cal);
            m.cal->setFirstDayOfWeek(Qt::DayOfWeek(m.firstDay == 0 ? 7 : m.firstDay));
            mcPaint(m);
        }
        return QString::number((m.firstDay + 6) % 7);
    }
    if (name == "minRect") { const QSize s = m.cal->parentWidget()->minimumSizeHint().expandedTo(m.cal->parentWidget()->sizeHint()); return QString::number(s.width()) + " " + QString::number(s.height()); }
    if (name == "todayWidth") return m.noToday ? "0" : QString::number(QFontMetrics(m.foot->font()).horizontalAdvance(m.foot->text()) + 12);
    if (name == "grid") {                                    // v0.29.0 getGridInfo: rect SEP first date SEP last date SEP name SEP selected; "" if no such part
        QWidget *box = m.cal->parentWidget();                // a = the part, b = "row col" from 0; the cells are those Qt shows (see mcFirstShown)
        auto *view = m.cal->findChild<QTableView *>("qt_calendar_calendarview");
        const QStringList q = b.split(' ', Qt::SkipEmptyParts);
        const int r0 = m.cal->horizontalHeaderFormat() == QCalendarWidget::NoHorizontalHeader ? 0 : 1;
        const int c0 = m.cal->verticalHeaderFormat() == QCalendarWidget::NoVerticalHeader ? 0 : 1;
        auto of = [&](QWidget *w) { return QRect(w->mapTo(box, QPoint(0, 0)), w->size()); };
        auto cell = [&](int row, int col) { const QRect r = view->visualRect(view->model()->index(row + r0, col + c0)); return QRect(view->viewport()->mapTo(box, r.topLeft()), r.size()); };
        const QDate f = mcFirstShown(m), end = m.shownMonth.addMonths(1).addDays(-1);
        const QString title = QString(MONTHS[m.shownMonth.month() - 1]) + " " + QString::number(m.shownMonth.year());
        QRect rect; QString from, to, nm; int sel = 0;
        const int row = q.value(0).toInt(), col = q.value(1).toInt();
        if (!view) return "";
        if (a == "CONTROL") { rect = QRect(QPoint(0, 0), box->size()); from = mcIso(f); to = mcIso(f.addDays(41)); }
        else if (a == "NEXT" || a == "PREV") { QWidget *w = m.cal->findChild<QWidget *>(a == "NEXT" ? "qt_calendar_nextmonth" : "qt_calendar_prevmonth"); if (!w) return ""; rect = of(w); }
        else if (a == "FOOTER") { if (!m.foot || m.noToday) return ""; rect = of(m.foot); }
        else if (a == "CALENDAR") { rect = QRect(QPoint(0, 0), box->size()); from = mcIso(m.shownMonth); to = mcIso(end); nm = title; }
        else if (a == "HEADER") { QWidget *w = m.cal->findChild<QWidget *>("qt_calendar_navigationbar"); if (!w) return ""; rect = of(w); from = mcIso(m.shownMonth); to = mcIso(end); nm = title; }
        else if (a == "BODY") { rect = cell(0, 0).united(cell(5, 6)); from = mcIso(f); to = mcIso(f.addDays(41)); }
        else if (a == "ROW") { if (row < 0 || row > 5) return ""; rect = cell(row, 0).united(cell(row, 6)); from = mcIso(f.addDays(row * 7)); to = mcIso(f.addDays(row * 7 + 6)); }
        else if (a == "CELL") {
            if (row < 0 || row > 5 || col < 0 || col > 6) return "";
            const QDate day = f.addDays(row * 7 + col);
            rect = cell(row, col); from = to = mcIso(day); nm = QString::number(day.day()); sel = day == m.sel ? 1 : 0;
        } else return "";
        return QString("%1 %2 %3 %4").arg(rect.left()).arg(rect.top()).arg(rect.right() + 1).arg(rect.bottom() + 1) + FS + from + FS + to + FS + nm + FS + QString::number(sel);
    }
    if (name == "hit") {                                     // what is at a point of the client area
        QWidget *box = m.cal->parentWidget();
        QWidget *t = box->childAt(a.toInt(), b.toInt());
        if (!t) return "NOWHERE";
        if (t == m.foot) return "TODAY";
        if (t->objectName() == "qt_calendar_prevmonth") return "PREV";
        if (t->objectName() == "qt_calendar_nextmonth") return "NEXT";
        auto *view = m.cal->findChild<QTableView *>("qt_calendar_calendarview");
        if (view && (t == view->viewport() || view->isAncestorOf(t))) {
            const QModelIndex i = view->indexAt(view->viewport()->mapFrom(box, QPoint(a.toInt(), b.toInt())));
            const int row = i.row() - 1, col = i.column() - (m.cal->verticalHeaderFormat() == QCalendarWidget::NoVerticalHeader ? 0 : 1);
            if (!i.isValid() || row < 0 || col < 0) return "NOWHERE";
            return "DATE " + mcIso(mcFirstShown(m).addDays(row * 7 + col));
        }
        if (t->objectName().startsWith("qt_calendar")) return "TITLE";
        return "NOWHERE";
    }
    return "";
}

/* A list-view does not select rows by dragging over them: on Windows a drag with the button down is
 * LVN_BEGINDRAG, for the program; the selection stays.  Moves still reach the mouse layer (the
 * application's filter sees them first). */
class NoDragSelect : public QObject {
public:
    using QObject::QObject;
    bool eventFilter(QObject *, QEvent *e) override {
        return e->type() == QEvent::MouseMove && (static_cast<QMouseEvent *>(e)->buttons() & Qt::LeftButton);
    }
};

/*---- status bar (STATUSBAR): behaviour as in oodialog-web.js v0.21.0 ----
 * Docked along the bottom of the client area at its full width, whatever rectangle the program gave, as
 * Windows docks it.  Parts are numbered from 0; a part's edge is its right edge in the bar's pixels, -1
 * "to the end".  In simple mode the bar shows one text (part 255) and hides its parts. */
struct StbPart { int edge = -1; QString text, tip, icon; };   // icon: the name of an image, "" for none
struct Stb {
    QWidget *bar = nullptr;
    std::vector<StbPart> parts{StbPart()};
    bool simple = false;
    QString simpleText;
    int height = 22;
};
void stbRender(Stb &s) {
    QLayout *lay = s.bar->layout();
    while (QLayoutItem *i = lay->takeAt(0)) { delete i->widget(); delete i; }
    auto *h = static_cast<QHBoxLayout *>(lay);
    auto part = [&](const QString &text, const QString &tip, int width, int index, const QString &icon = QString()) {
        auto *l = new QLabel(text, s.bar);
        l->setObjectName("ood-stbpart");
        l->setProperty("oodPart", index);
        l->setToolTip(tip);
        l->setTextFormat(Qt::PlainText);
        l->setContentsMargins(6, 0, 6, 0);
        l->setFrameStyle(QFrame::NoFrame);
        if (!icon.isEmpty() && images.count(icon)) {      // v0.30.0: the part's icon, 16 by 16, before its text
            QPixmap px = svgImages.count(icon) ? svgAt(icon, 16) : images[icon].second.scaled(16, 16, Qt::KeepAspectRatio, Qt::SmoothTransformation);
            auto *im = new QLabel(l); im->setObjectName("ood-icon"); im->setPixmap(px); im->setGeometry(6, 3, 16, 16);
            im->setProperty("oodIconSvg", svgImages.count(icon) > 0); im->setProperty("oodIconDrawn", !px.isNull());
            l->setContentsMargins(6 + 16 + 4, 0, 6, 0);
        }
        if (width >= 0) { l->setFixedWidth(width); h->addWidget(l, 0); } else h->addWidget(l, 1);
        return l;
    };
    if (s.simple) { part(s.simpleText, QString(), -1, 255); return; }
    int left = 0;
    for (size_t i = 0; i < s.parts.size(); ++i) {
        const StbPart &p = s.parts[i];
        if (p.edge < 0) part(p.text, p.tip, -1, (int)i, p.icon);
        else { part(p.text, p.tip, std::max(0, p.edge - left), (int)i, p.icon); left = p.edge; }
    }
}
// QObject helpers without Q_OBJECT must use RTTI, not QObject::findChild<T>.
template<typename T> T *findDirectHelper(QObject *parent) {
    for (QObject *child : parent->children())
        if (auto *typed = dynamic_cast<T *>(child)) return typed;
    return nullptr;
}
class StbDock : public QObject {                          // keeps the bar along the bottom as the client area changes size
public:
    QWidget *bar; Stb *s;
    StbDock(QWidget *b, Stb *st, QObject *parent) : QObject(parent), bar(b), s(st) {}
    void dock() { QWidget *cl = bar->parentWidget(); bar->setGeometry(0, cl->height() - s->height, cl->width(), s->height); bar->raise(); }
    bool eventFilter(QObject *, QEvent *e) override { if (e->type() == QEvent::Resize || e->type() == QEvent::Show) dock(); return false; }
};
QString stbOp(Stb &s, const QString &name, const QString &a, const QString &b) {
    const int i = a.toInt();
    StbPart *part = (i >= 0 && i < (int)s.parts.size()) ? &s.parts[i] : nullptr;
    if (name == "setParts") {
        std::vector<StbPart> next;
        int k = 0;
        for (const QString &e : a.split(' ', Qt::SkipEmptyParts)) {
            bool ok = false; const int edge = e.toInt(&ok);
            if (!ok) return "0";
            StbPart p; p.edge = edge;
            if (k < (int)s.parts.size()) { p.text = s.parts[k].text; p.tip = s.parts[k].tip; p.icon = s.parts[k].icon; }
            next.push_back(p); ++k;
        }
        if (next.empty()) return "0";
        s.parts = next; stbRender(s); return "1";
    }
    if (name == "icon") { if (!part) return "0"; part->icon = b; stbRender(s); return "1"; }   // v0.30.0: the name of a part's image, "" for none
    if (name == "parts") { QStringList v; for (auto &p : s.parts) v << QString::number(p.edge); return v.join(' '); }
    if (name == "setText") {
        if (i == 255 || (s.simple && a.isEmpty())) { s.simpleText = b; stbRender(s); return "1"; }
        if (!part) return "0";
        part->text = b; stbRender(s); return "1";
    }
    if (name == "text") return i == 255 ? s.simpleText : part ? part->text : QString();
    if (name == "has") return part || i == 255 ? "1" : "0";      // (part 256 of Windows, here 255, is the simple mode's text)
    if (name == "setTip") { if (!part) return "0"; part->tip = b; stbRender(s); return "1"; }
    if (name == "tip") return part ? part->tip : QString();
    if (name == "simple") { s.simple = a == "1"; stbRender(s); return "1"; }
    if (name == "isSimple") return s.simple ? "1" : "0";
    if (name == "rect") {
        if (!part || s.simple) return "";               // from the edges, as Windows answers SB_GETRECT, not from the labels' layout
        const int left = i == 0 ? 0 : std::max(0, s.parts[i - 1].edge);
        const int right = part->edge < 0 ? s.bar->width() : part->edge;
        return QString("%1 %2 %3 %4").arg(left).arg(0).arg(std::max(left, right)).arg(s.height);
    }
    if (name == "minHeight") { s.height = std::max(s.height, a.toInt()); if (auto *dock = findDirectHelper<StbDock>(s.bar)) dock->dock(); return "1"; }
    if (name == "bk") {
        const QString old = s.bar->property("oodBk").toString();
        s.bar->setProperty("oodBk", a);
        s.bar->setStyleSheet(QString("#ood-stb{background:%1;border-top:1px solid #d0d0d0}").arg(a.isEmpty() ? "#f0f0f0" : a));
        return old;
    }
    return "";
}

/* An editable combo box selects the whole of its edit's text when it takes the focus, as Windows does. */
/* Tool bar (v0.22.0), as oodialog-web.js: a row of buttons along the top of the client area.  A button is
 * {cmd, text, style, state, image}; style and state are Windows keywords, kept in the order given (the page
 * keeps a JavaScript Set).  A click on an enabled button sends ('CMD', cmd, 0), as a push button does.  A
 * CHECK button turns CHECKED on and off; a CHECKGROUP button is checked and the others of its run are not.
 * Indexes are from 0.  Images are kept, not drawn: a button shows its text. */
struct TbBtn { int cmd = 0; QString text; QStringList style, state; int image = -1; };
struct Tb { QWidget *bar = nullptr; std::vector<TbBtn> btns; std::vector<QWidget *> items; std::shared_ptr<IconLists> il = std::make_shared<IconLists>();
            Dlg *d = nullptr; int key = 0; int id = 0; bool adjustable = false; QString dock = "top"; };   // v0.29.0: d, id, CCS_ADJUSTABLE for its mouse notices
/* v0.29.0: a tool bar's mouse notices (oodialog-wasm v0.42.0), in the order Wine's comctl32 sends them: on the
   left button's release over a pressed button, NM_RELEASEDCAPTURE, then the button's command, then NM_CLICK;
   NM_CLICK also off the buttons.  The right button: NM_RDBLCLK on its second press, NM_RCLICK on each release.
   No NM_DBLCLK: the second click of a double click is a click.  The item is the button's command id (-1 off
   the buttons), the point on the screen.  A double click off the buttons of a CCS_ADJUSTABLE tool bar asks for
   the Customize Toolbar dialog (TBCUSTOMIZE, which the ooDialog layer opens). */
class TbMouse : public QObject {
public:
    TbMouse(std::shared_ptr<Tb> tb, QObject *p) : QObject(p), wt(tb) {}
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type ty = e->type();
        if (ty != QEvent::MouseButtonPress && ty != QEvent::MouseButtonRelease && ty != QEvent::MouseButtonDblClick) return false;
        std::shared_ptr<Tb> keep = wt.lock();
        if (!keep || !keep->d || !dlgAlive(keep->key, keep->d)) return false;
        Tb *t = keep.get();
        auto *me = static_cast<QMouseEvent *>(e);
        auto *btn = qobject_cast<QToolButton *>(o);
        const QPoint g = me->globalPosition().toPoint();
        if (!btn && qobject_cast<QToolButton *>(t->bar->childAt(t->bar->mapFromGlobal(g)))) return false;   // a button's event Qt passes on to the bar: seen there already
        const QString item = btn ? QString::number(btn->property("oodCmd").toInt()) : QString("-1");
        const QString at = item + FS + QString::number(g.x()) + " " + QString::number(g.y());
        Dlg *d = t->d; const int id = t->id;
        if (!d) return false;
        if (me->button() == Qt::RightButton) {
            if (ty == QEvent::MouseButtonDblClick) note(d, id, "TBRDBLCLK", at);
            if (ty == QEvent::MouseButtonRelease) note(d, id, "TBRCLICK", at);
            return false;
        }
        if (me->button() != Qt::LeftButton) return false;
        if (ty == QEvent::MouseButtonDblClick && !btn && t->adjustable) customize = true;   // asked for after this click's release, as the browser's dblclick
        if (ty == QEvent::MouseButtonRelease) {
            if (btn) {
                if (btn->isDown()) note(d, id, "RELEASED", "");   // before the command (the button's clicked comes after this filter)
                QPointer<QWidget> bar = t->bar;
                QTimer::singleShot(0, bar, [d, id, at] { note(d, id, "TBCLICK", at); });   // and NM_CLICK after it
            } else note(d, id, "TBCLICK", at);            // off the buttons: no command to wait for
            if (customize) { customize = false; fire(d->key, "NOTIFY", QString::number(id), "TBCUSTOMIZE", ""); }
        }
        return false;
    }
    std::weak_ptr<Tb> wt; bool customize = false;
};   // items: the buttons and separators shown, in order
int tbFlow(Tb &T, int width) {                            // the page's flex-wrap: left to right, a new line when one is full; the height
    const int padX = 3, padY = 2, gap = 2;
    int x = padX, y = padY, lineH = 0;
    int btnH = 20; for (QWidget *w : T.items) if (w->objectName() == "ood-tbbtn") { btnH = w->sizeHint().height(); break; }
    for (QWidget *w : T.items) {
        const bool sep = w->objectName() == "ood-tbsep";
        const QSize sz = sep ? QSize(7, btnH) : w->sizeHint();
        if (x > padX && x + sz.width() > width - padX) { x = padX; y += lineH + gap; lineH = 0; }
        w->setGeometry(x, y, sz.width(), sz.height());
        x += sz.width() + gap; lineH = std::max(lineH, sz.height());
    }
    return std::max(24, y + lineH + padY + 1);
}
/* A push button's pictures (v0.21.0, as the page's v0.36.0): in order normal, hot (the pointer over it),
 * pushed, disabled, the default button (or the focused one), stylus hot; a list of one picture serves every
 * state.  The button is drawn here: its bevel by the style, then the picture at its side (oodIlAlign: LEFT
 * RIGHT TOP BOTTOM CENTER, CENTER as TOP) with its margins (oodIlMargin "l t r b"), then the text.
 * Watches the application, as TbStateWatch, so a pointer moving onto another widget leaves it. */
class BtnPics : public QObject {
public:
    QPushButton *pb; std::vector<IconCell> cells; bool hot = false;
    static void on(QPushButton *pb, const std::vector<IconCell> &cells) {
        BtnPics *bp = findDirectHelper<BtnPics>(pb);
        if (cells.empty()) { delete bp; pb->setProperty("oodIconAt", QVariant()); pb->setProperty("oodIconState", QVariant()); pb->update(); return; }
        if (!bp) { bp = new BtnPics(pb); pb->installEventFilter(bp); qApp->installEventFilter(bp); }
        bp->cells = cells; pb->setIcon(QIcon()); bp->state(); pb->update();
    }
    explicit BtnPics(QPushButton *b) : QObject(b), pb(b) {}
    int state() {
        int i = !pb->isEnabled() ? 3 : pb->isDown() ? 2 : hot ? 1 : (pb->isDefault() || pb->hasFocus()) ? 4 : 0;
        if (i >= (int)cells.size()) i = 0;
        pb->setProperty("oodIconState", i);
        pb->setProperty("oodIconAt", cells[i].image + " " + iconAt(cells[i]));
        return i;
    }
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type t = e->type();
        if (o != pb) {
            if (t == QEvent::MouseMove && hot && o->isWidgetType() && !static_cast<QWidget *>(o)->isAncestorOf(pb)) { hot = false; state(); pb->update(); }
            return false;
        }
        switch (t) {
        case QEvent::Enter: case QEvent::MouseMove: if (!hot) { hot = true; state(); pb->update(); } break;
        case QEvent::Leave: hot = false; state(); pb->update(); break;
        case QEvent::MouseButtonPress: case QEvent::MouseButtonRelease: case QEvent::FocusIn: case QEvent::FocusOut:
        case QEvent::EnabledChange: QTimer::singleShot(0, pb, [this] { state(); pb->update(); }); break;
        case QEvent::Paint: paint(); return true;
        default: break;
        }
        return false;
    }
    void paint() {
        const int i = state();
        const IconCell &ic = cells[i];
        QStylePainter p(pb);
        QStyleOptionButton o; o.initFrom(pb);
        o.state |= pb->isDown() ? QStyle::State_Sunken : QStyle::State_Raised;
        if (pb->isDefault()) o.features |= QStyleOptionButton::DefaultButton;
        if (pb->isFlat()) o.features |= QStyleOptionButton::Flat;
        p.drawControl(QStyle::CE_PushButtonBevel, o);
        const QRect r = pb->style()->subElementRect(QStyle::SE_PushButtonContents, &o, pb);
        const QStringList m = pb->property("oodIlMargin").toString().split(' ', Qt::SkipEmptyParts);
        auto mg = [&](int k) { return k < m.size() ? m[k].toInt() : 0; };
        const QSize is(ic.w + mg(0) + mg(2), ic.h + mg(1) + mg(3));
        const QString text = pb->text();
        const QSize ts = text.isEmpty() ? QSize(0, 0) : pb->fontMetrics().size(Qt::TextShowMnemonic, text);
        const QString al = pb->property("oodIlAlign").toString().isEmpty() ? QString("LEFT") : pb->property("oodIlAlign").toString();
        const bool col = al == "TOP" || al == "BOTTOM" || al == "CENTER", rev = al == "RIGHT" || al == "BOTTOM";
        const int gap = text.isEmpty() ? 0 : 4;
        QRect ir, tr;
        if (col) {
            const int h = is.height() + gap + ts.height(), y0 = r.top() + (r.height() - h) / 2;
            ir = QRect(r.left() + (r.width() - is.width()) / 2, rev ? y0 + ts.height() + gap : y0, is.width(), is.height());
            tr = QRect(r.left(), rev ? y0 : y0 + is.height() + gap, r.width(), ts.height());
        } else {
            const int w = is.width() + gap + ts.width(), x0 = r.left() + (r.width() - w) / 2;
            ir = QRect(rev ? x0 + ts.width() + gap : x0, r.top() + (r.height() - is.height()) / 2, is.width(), is.height());
            tr = QRect(rev ? x0 : x0 + is.width() + gap, r.top(), ts.width(), r.height());
        }
        if (pb->isDown()) { const int dx = pb->style()->pixelMetric(QStyle::PM_ButtonShiftHorizontal, &o, pb), dy = pb->style()->pixelMetric(QStyle::PM_ButtonShiftVertical, &o, pb); ir.translate(dx, dy); tr.translate(dx, dy); }
        p.drawPixmap(ir.left() + mg(0), ir.top() + mg(1), iconPix(ic));
        if (!text.isEmpty()) pb->style()->drawItemText(&p, tr, Qt::AlignCenter | Qt::TextShowMnemonic, pb->palette(), pb->isEnabled(), text, QPalette::ButtonText);
        if (pb->hasFocus()) { QStyleOptionFocusRect f; f.initFrom(pb); f.rect = pb->style()->subElementRect(QStyle::SE_PushButtonFocusRect, &o, pb); p.drawPrimitive(QStyle::PE_FrameFocusRect, f); }
    }
};

/* A tool bar button drawn from its HOT and PRESSED lists (v0.20.0): watches the application, so that a pointer
 * moving onto another widget is a leave even where no Leave comes (the player's mouse steps). */
class TbStateWatch : public QObject {
public:
    QToolButton *btn; std::function<void(const QString &)> set; QString now = "NORMAL";
    TbStateWatch(QToolButton *b, std::function<void(const QString &)> f) : QObject(b), btn(b), set(std::move(f)) { qApp->installEventFilter(this); }
    void to(const QString &which) { if (which != now) { now = which; set(which); } }
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type t = e->type();
        if (o == btn) {
            if (t == QEvent::Enter || (t == QEvent::MouseMove && now == "NORMAL")) to("HOT");
            else if (t == QEvent::Leave) to("NORMAL");
            else if (t == QEvent::MouseButtonPress) to("PRESSED");
            else if (t == QEvent::MouseButtonRelease) to(btn->rect().contains(static_cast<QMouseEvent *>(e)->position().toPoint()) ? "HOT" : "NORMAL");
        } else if (t == QEvent::MouseMove && now != "NORMAL" && o->isWidgetType() && !QApplication::mouseButtons()
                   && !static_cast<QWidget *>(o)->isAncestorOf(btn)) to("NORMAL");   // (a move the button let pass goes on to its parents)
        return false;
    }
};
void tbRender(Dlg *d, std::shared_ptr<Tb> T) {
    for (QWidget *w : T->items) { w->hide(); w->deleteLater(); }
    T->items.clear();
    for (size_t i = 0; i < T->btns.size(); ++i) {
        const TbBtn &b = T->btns[i];
        if (b.state.contains("HIDDEN")) continue;
        if (b.style.contains("SEP")) {
            auto *sep = new QFrame(T->bar); sep->setObjectName("ood-tbsep"); sep->setFrameShape(QFrame::VLine); sep->setFrameShadow(QFrame::Plain);
            sep->setStyleSheet("color:#bbb"); sep->setContentsMargins(3, 2, 3, 2); sep->show(); T->items.push_back(sep); continue;
        }
        auto *e = new QToolButton(T->bar);
        e->setObjectName("ood-tbbtn"); e->setText(b.text); e->setAutoRaise(true); e->setFocusPolicy(Qt::NoFocus);
        e->installEventFilter(new TbMouse(T, e));            // v0.29.0
        { QFont f = e->font(); f.setPixelSize(12); e->setFont(f); }          // the page's .ood-tbbtn: 12px, padding 2px 8px
        e->setProperty("oodCmd", b.cmd);
        e->setEnabled(b.state.contains("ENABLED"));
        {   // v0.30.0: its picture, above its text or alone; v0.20.0 (the page's v0.35.0): from the list for the button's state,
            // DISABLED, HOT (the pointer over it), PRESSED, else NORMAL when that list was not given
            const std::shared_ptr<IconLists> il = T->il; const int image = b.image; const bool alone = b.text.isEmpty();
            auto setIc = [e, il, image, alone](const QString &which) {
                const IconCell *ic = iconCell(il.get(), image, which);
                if (!ic) return;
                const QPixmap px = iconPix(*ic);
                QIcon icon(px);
                if (which == "DISABLED") icon.addPixmap(px, QIcon::Disabled);   // drawn as it is, not greyed by the style
                e->setIcon(icon); e->setIconSize(QSize(ic->w, ic->h));
                e->setToolButtonStyle(alone ? Qt::ToolButtonIconOnly : Qt::ToolButtonTextUnderIcon);
                e->setProperty("oodIconAt", ic->image + " " + iconAt(*ic));
                e->setProperty("oodIconList", il->lists.count(which) ? which : QString("NORMAL"));
            };
            setIc(e->isEnabled() ? "NORMAL" : "DISABLED");
            if (e->isEnabled() && (il->lists.count("HOT") || il->lists.count("PRESSED"))) new TbStateWatch(e, setIc);
        }
        e->setProperty("oodPushed", b.state.contains("CHECKED") || b.state.contains("PRESSED"));
        e->setStyleSheet("QToolButton{font-size:12px;padding:2px 6px;border:1px solid transparent;border-radius:2px}"
                         "QToolButton:hover:enabled{border-color:#7a9ac0;background:#e5f1fb}"
                         "QToolButton[oodPushed=\"true\"]{border-color:#7a9ac0;background:#cce4f7}");
        if (b.state.contains("INDETERMINATE")) { auto *fx = new QGraphicsOpacityEffect(e); fx->setOpacity(0.6); e->setGraphicsEffect(fx); }
        QObject::connect(e, &QToolButton::clicked, [d, T, i] {
            if (i >= T->btns.size()) return;
            TbBtn &x = T->btns[i];
            if (x.style.contains("CHECKGROUP")) {
                size_t lo = i, hi = i;
                while (lo > 0 && T->btns[lo - 1].style.contains("CHECKGROUP")) --lo;
                while (hi + 1 < T->btns.size() && T->btns[hi + 1].style.contains("CHECKGROUP")) ++hi;
                for (size_t k = lo; k <= hi; ++k) T->btns[k].state.removeAll("CHECKED");
                x.state << "CHECKED";
            } else if (x.style.contains("CHECK")) { if (x.state.contains("CHECKED")) x.state.removeAll("CHECKED"); else x.state << "CHECKED"; }
            const int cmd = x.cmd;
            if (x.style.contains("CHECK") || x.style.contains("CHECKGROUP")) QTimer::singleShot(0, T->bar, [d, T] { tbRender(d, T); });   // (not inside the button's own click)
            fire(d->key, "CMD", QString::number(cmd), "0");
        });
        e->show(); T->items.push_back(e);
    }
    QWidget *cl = T->bar->parentWidget();
    if (cl && cl->objectName() == "ood-rbband") tbFlow(*T, T->bar->width());   // in a re-bar's band: the band places the bar
    else if (cl && T->dock == "none") tbFlow(*T, T->bar->width());   // v0.29.0: its own rectangle
    else if (cl) { const int h = tbFlow(*T, cl->width()); T->bar->setGeometry(0, T->dock == "bottom" ? cl->height() - h : 0, cl->width(), h); }
}
class TbDock : public QObject {                           // keeps the bar along the top as the client area changes size
public:
    Tb *t;
    TbDock(Tb *tb, QObject *parent) : QObject(parent), t(tb) {}
    void dock() {
        QWidget *cl = t->bar->parentWidget(); if (cl->objectName() == "ood-rbband") return;
        if (t->dock == "none") { const QRect g = t->bar->geometry(); tbFlow(*t, g.width()); t->bar->raise(); return; }   // v0.29.0: CCS_NOPARENTALIGN, CCS_NORESIZE: its own rectangle
        const int h = tbFlow(*t, cl->width());
        t->bar->setGeometry(0, t->dock == "bottom" ? cl->height() - h : 0, cl->width(), h); t->bar->raise();   // CCS_BOTTOM: along the bottom
    }
    bool eventFilter(QObject *, QEvent *e) override { if (e->type() == QEvent::Resize || e->type() == QEvent::Show) dock(); return false; }
};
QString tbOp(Dlg *d, int, std::shared_ptr<Tb> T, const QString &name, const QString &a, const QString &b, const QString &c2) {
    auto words = [](const QString &t) { QStringList v; for (const QString &w : t.toUpper().split(' ', Qt::SkipEmptyParts)) if (!v.contains(w)) v << w; return v; };
    auto byCmd = [&](const QString &cmd) -> TbBtn * { for (TbBtn &x : T->btns) if (x.cmd == cmd.toInt() && !x.style.contains("SEP")) return &x; return nullptr; };
    auto show = [](const TbBtn &x) { return QString::number(x.cmd) + FS + x.text + FS + x.style.join(' ') + FS + x.state.join(' ') + FS + QString::number(x.image); };
    if (name == "insert") {                               // insert(index or -1, cmd FS text FS style FS state FS image)
        const QStringList p = b.split(FS);
        TbBtn x; x.cmd = p.value(0).toInt(); x.text = p.value(1); x.style = words(p.value(2).isEmpty() ? "BUTTON" : p.value(2)); x.state = words(p.value(3));
        x.image = p.value(4).isEmpty() ? -1 : p.value(4).toInt();
        const int at = a.toInt();
        if (at < 0 || at >= (int)T->btns.size()) T->btns.push_back(x); else T->btns.insert(T->btns.begin() + at, x);
        tbRender(d, T); return "1";
    }
    if (name == "count") return QString::number(T->btns.size());
    if (name == "delete") { const int i = a.toInt(); if (i < 0 || i >= (int)T->btns.size()) return "0"; T->btns.erase(T->btns.begin() + i); tbRender(d, T); return "1"; }   // TB_DELETEBUTTON (v0.29.0)
    if (name == "indexOf") { for (size_t i = 0; i < T->btns.size(); ++i) if (T->btns[i].cmd == a.toInt() && !T->btns[i].style.contains("SEP")) return QString::number(i); return "-1"; }
    if (name == "get") { const int i = a.toInt(); return i >= 0 && i < (int)T->btns.size() ? show(T->btns[i]) : ""; }
    if (name == "byCmd") { TbBtn *x = byCmd(a); return x ? show(*x) : ""; }
    if (name == "setText") { TbBtn *x = byCmd(a); if (!x) return "0"; x->text = b; tbRender(d, T); return "1"; }
    if (name == "setImage") { TbBtn *x = byCmd(a); if (!x) return "0"; x->image = b.toInt(); tbRender(d, T); return "1"; }   // v0.30.0: drawn
    if (name == "setState") { TbBtn *x = byCmd(a); if (!x) return "0"; if (c2 == "1") { if (!x->state.contains(b)) x->state << b; } else x->state.removeAll(b); tbRender(d, T); return "1"; }
    if (name == "has") { TbBtn *x = byCmd(a); return x && x->state.contains(b) ? "1" : "0"; }
    if (name == "height") return QString::number(T->bar->height());
    return "";
}

/* Re-bar (v0.23.0), as oodialog-web.js: bands along the top of the client area, each holding another control
 * of the same dialog.  A band: {id, text, style (Windows keywords, in the order given), child (a control's id
 * or 0), cx (pixels; 0: share what is left of its row), fg, bg}.  A band with BREAK starts a new row; HIDDEN
 * is not shown; HIDETITLE hides the text; NOGRIPPER the gripper.  The child leaves its own place for its
 * band, and goes back to the client area, hidden, when its band is deleted or given another child.  The
 * user cannot drag a band.  Indexes are from 0. */
class RbGrip : public QWidget {                           // the gripper: two dotted lines, as the page's .ood-rbgrip
public:
    using QWidget::QWidget;
    void paintEvent(QPaintEvent *) override {
        QPainter p(this);
        p.setPen(QPen(QColor(0x88, 0x88, 0x88), 1, Qt::DotLine));
        p.drawLine(1, 0, 1, height() - 1); p.drawLine(width() - 2, 0, width() - 2, height() - 1);
    }
};
struct RbBand { int id = 0; QString text; QStringList style; int child = 0; int cx = 0; QString fg, bg; };
struct Rb { QWidget *bar = nullptr; std::vector<RbBand> bands; std::vector<QWidget *> shown; QString bk, fg;
            int id = 0; QString dock = "top"; QObject *mouse = nullptr; };   // v0.29.0: dock top, bottom (CCS_BOTTOM) or none (CCS_NOPARENTALIGN, CCS_NORESIZE); mouse: its notices   // shown: a widget per band, nullptr when hidden
QString rbStyle(const Rb &R) {
    return QString("#ood-rb{background:%1;border-bottom:1px solid #d0d0d0} #ood-rbband{border-right:1px solid #d0d0d0} QLabel#ood-rbtext{color:%2;font-size:12px}"
                   "")
        .arg(R.bk.isEmpty() ? QString("#f0f0f0") : cssColor(R.bk).name()).arg(R.fg.isEmpty() ? QString("#222") : cssColor(R.fg).name());
}
int rbFlow(Dlg *d, Rb &R, int width) {                     // places the bands, row by row; answers the bar's height
    std::vector<std::vector<size_t>> rows(1);
    for (size_t i = 0; i < R.bands.size(); ++i) {
        if (R.bands[i].style.contains("BREAK") && i > 0 && !rows.back().empty()) rows.emplace_back();
        if (R.shown[i]) rows.back().push_back(i);
    }
    int y = 0;
    for (const auto &row : rows) {
        if (row.empty()) continue;
        int fixed = 0, flex = 0;
        for (size_t i : row) { if (R.bands[i].cx > 0) fixed += R.bands[i].cx; else ++flex; }
        const int left = std::max(0, width - fixed);
        int rowH = 26, x = 0, k = 0;
        struct Place { size_t i; int x, w, childX, childW; QWidget *child; };
        std::vector<Place> at;
        for (size_t i : row) {
            const RbBand &b = R.bands[i];
            int w = b.cx > 0 ? b.cx : (++k == flex ? left - (flex - 1) * (left / flex) : left / flex);
            QWidget *band = R.shown[i];
            int cx = 4;
            if (QWidget *g = band->findChild<QWidget *>("ood-rbgrip")) { g->setGeometry(cx + 1, 2, 5, 0); cx += 5 + 4; }
            if (QLabel *t = band->findChild<QLabel *>("ood-rbtext")) { t->setGeometry(cx, 0, t->sizeHint().width(), 0); cx += t->sizeHint().width() + 4; }
            QWidget *child = nullptr; int chH = 0;
            auto c = d->ctrls.find(b.child);
            if (c != d->ctrls.end() && c->second.el->parentWidget() == band) {
                child = c->second.el;
                const int cw = std::max(0, w - 1 - 4 - cx);
                chH = c->second.tb ? tbFlow(*c->second.tb, cw) : child->sizeHint().height();
            }
            rowH = std::max(rowH, chH + 4);
            at.push_back({i, x, w, cx, std::max(0, w - 1 - 4 - cx), child});
            x += w;
        }
        for (const Place &p : at) {
            QWidget *band = R.shown[p.i];
            band->setGeometry(p.x, y, p.w, rowH);
            if (QWidget *g = band->findChild<QWidget *>("ood-rbgrip")) g->setGeometry(g->x(), 2, 5, rowH - 4);
            if (QLabel *t = band->findChild<QLabel *>("ood-rbtext")) { const int th = t->sizeHint().height(); t->setGeometry(t->x(), (rowH - th) / 2, t->width(), th); }   // centred, as align-items
            if (p.child) {
                auto c = d->ctrls.find(R.bands[p.i].child);
                const int h = c->second.tb ? tbFlow(*c->second.tb, p.childW) : std::min(rowH - 4, p.child->sizeHint().height());
                p.child->setGeometry(p.childX, (rowH - h) / 2, p.childW, h);
            }
        }
        y += rowH;
    }
    return std::max(1, y + 1);
}
void rbDock(Dlg *d, Rb &R) {
    QWidget *cl = R.bar->parentWidget();
    if (R.dock == "none") { const QRect g = R.bar->geometry(); R.bar->setGeometry(g.x(), g.y(), g.width(), rbFlow(d, R, g.width())); R.bar->raise(); return; }   // v0.29.0: its own rectangle
    const int h = rbFlow(d, R, cl->width());
    R.bar->setGeometry(0, R.dock == "bottom" ? cl->height() - h : 0, cl->width(), h); R.bar->raise();
}
/* v0.29.0: a re-bar's notices (oodialog-wasm v0.42.0): NM_NCHITTEST at most every 50 ms while the pointer moves over it,
   the band's index + 1 (0 off the bands) and the point in the re-bar; NM_RELEASEDCAPTURE when a pressed gripper is let go. */
class RbMouse : public QObject {
public:
    RbMouse(Dlg *d, std::shared_ptr<Rb> rb, QObject *p) : QObject(p), d(d), key(d->key), wr(rb) {}
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type t = e->type();
        if (t != QEvent::MouseMove && t != QEvent::MouseButtonPress && t != QEvent::MouseButtonRelease) return false;
        std::shared_ptr<Rb> keep = wr.lock();
        if (!keep || !dlgAlive(key, d)) return false;
        Rb *r = keep.get();
        if (t == QEvent::MouseMove) {
            if (since.isValid() && since.elapsed() < 50) return false;
            since.start();
            int band = 0;
            for (QObject *w = o; w && w != r->bar; w = w->parent()) if (w->objectName() == "ood-rbband") { band = w->property("oodBand").toInt() + 1; break; }
            const QPoint at = r->bar->mapFromGlobal(static_cast<QMouseEvent *>(e)->globalPosition().toPoint());
            note(d, r->id, "NCHITTEST", QString::number(band) + FS + QString::number(at.x()) + " " + QString::number(at.y()));
        } else if (t == QEvent::MouseButtonPress && o->objectName() == "ood-rbgrip" && static_cast<QMouseEvent *>(e)->button() == Qt::LeftButton) gripped = true;
        else if (t == QEvent::MouseButtonRelease && gripped) { gripped = false; note(d, r->id, "RELEASED", ""); }
        return false;
    }
    Dlg *d; int key; std::weak_ptr<Rb> wr; QElapsedTimer since; bool gripped = false;
};
void rbRelease(Dlg *d, const RbBand &b) {                  // a child whose band is gone: back to the dialog, hidden
    auto c = d->ctrls.find(b.child);
    if (c == d->ctrls.end()) return;
    c->second.el->hide(); c->second.el->setParent(d->client);
    if (c->second.tb) c->second.el->setStyleSheet("#ood-tb{background:#f0f0f0;border-bottom:1px solid #d0d0d0}");   // its own look again
}
void rbRender(Dlg *d, Rb &R) {
    for (QWidget *band : R.shown) if (band) {             // the children leave their old bands before those go
        for (const RbBand &b : R.bands) { auto c = d->ctrls.find(b.child); if (c != d->ctrls.end() && c->second.el->parentWidget() == band) c->second.el->setParent(R.bar); }
        for (QWidget *k : band->findChildren<QWidget *>(QString(), Qt::FindDirectChildrenOnly)) {
            bool isChild = false; for (auto &c : d->ctrls) if (c.second.el == k) isChild = true;
            if (isChild) { k->hide(); k->setParent(d->client); }
        }
        band->hide(); band->deleteLater();
    }
    R.shown.assign(R.bands.size(), nullptr);
    for (size_t i = 0; i < R.bands.size(); ++i) {
        const RbBand &b = R.bands[i];
        if (b.style.contains("HIDDEN")) continue;
        auto *band = new QWidget(R.bar);
        band->setObjectName("ood-rbband"); band->setProperty("oodBand", (int)i); band->setAttribute(Qt::WA_StyledBackground, true);
        QString css;
        if (!b.bg.isEmpty()) css += "background:" + cssColor(b.bg).name() + ";";
        if (!b.fg.isEmpty()) css += "color:" + cssColor(b.fg).name() + ";";
        if (!css.isEmpty()) band->setStyleSheet("#ood-rbband{" + css + "border-right:1px solid #d0d0d0}");
        if (!b.style.contains("NOGRIPPER")) { auto *g = new RbGrip(band); g->setObjectName("ood-rbgrip"); }
        if (!b.text.isEmpty() && !b.style.contains("HIDETITLE")) { auto *t = new QLabel(b.text, band); t->setObjectName("ood-rbtext"); }
        auto c = d->ctrls.find(b.child);
        if (c != d->ctrls.end()) {
            c->second.el->setParent(band); c->second.el->show();
            if (c->second.tb) c->second.el->setStyleSheet("#ood-tb{background:transparent;border:0}");   // .ood-rb .ood-tb
        }
        band->show();
        R.shown[i] = band;
        if (R.mouse) for (QWidget *w : QList<QWidget *>{band} + band->findChildren<QWidget *>()) { w->setMouseTracking(true); w->installEventFilter(R.mouse); }   // v0.29.0
    }
    rbDock(d, R);
}
class RbDock : public QObject {
public:
    Dlg *d; Rb *r;
    RbDock(Dlg *dl, Rb *rb, QObject *parent) : QObject(parent), d(dl), r(rb) {}
    bool eventFilter(QObject *, QEvent *e) override { if (e->type() == QEvent::Resize || e->type() == QEvent::Show) rbDock(d, *r); return false; }
};
QString rbJson(const RbBand &b) {                        // in the page's order: oodWeb reads it by position
    auto str = [](const QString &v) { return QString::fromUtf8(QJsonDocument(QJsonArray{v}).toJson(QJsonDocument::Compact)).mid(1).chopped(1); };
    return "{\"id\":" + QString::number(b.id) + ",\"text\":" + str(b.text) + ",\"style\":" + str(b.style.join(' ')) + ",\"child\":" + QString::number(b.child)
         + ",\"cx\":" + QString::number(b.cx) + ",\"fg\":" + str(b.fg) + ",\"bg\":" + str(b.bg) + "}";
}
QString rbOp(Dlg *d, Rb &R, const QString &name, const QString &a, const QString &b) {
    const int i = a.toInt();
    RbBand *band = i >= 0 && i < (int)R.bands.size() ? &R.bands[i] : nullptr;
    auto make = [](const QJsonObject &j, RbBand x) {
        if (j.contains("id")) x.id = j["id"].toVariant().toInt();
        if (j.contains("text")) x.text = j["text"].toString();
        if (j.contains("style")) { x.style.clear(); for (const QString &w : j["style"].toString().toUpper().split(' ', Qt::SkipEmptyParts)) if (!x.style.contains(w)) x.style << w; }
        if (j.contains("child")) x.child = j["child"].toVariant().toInt();
        if (j.contains("cx")) x.cx = j["cx"].toVariant().toInt();
        if (j.contains("fg")) x.fg = j["fg"].toString();
        if (j.contains("bg")) x.bg = j["bg"].toString();
        return x;
    };
    if (name == "insert") {
        const RbBand n = make(QJsonDocument::fromJson(b.toUtf8()).object(), RbBand());
        if (i < 0 || i >= (int)R.bands.size()) R.bands.push_back(n); else R.bands.insert(R.bands.begin() + i, n);
        rbRender(d, R); return "1";
    }
    if (name == "del") { if (!band) return "0"; const RbBand gone = *band; R.bands.erase(R.bands.begin() + i); rbRender(d, R); rbRelease(d, gone); return "1"; }
    if (name == "count") return QString::number(R.bands.size());
    if (name == "get") return band ? rbJson(*band) : "";
    if (name == "set") {
        if (!band) return "0";
        const RbBand was = *band;
        *band = make(QJsonDocument::fromJson(b.toUtf8()).object(), *band);
        const bool released = band->child != was.child;
        rbRender(d, R); if (released) rbRelease(d, was); return "1";
    }
    if (name == "indexOf") { for (size_t k = 0; k < R.bands.size(); ++k) if (R.bands[k].id == a.toInt()) return QString::number(k); return "-1"; }
    if (name == "move") {
        const int to = b.toInt();
        if (!band || to < 0 || to >= (int)R.bands.size()) return "0";
        const RbBand x = *band; R.bands.erase(R.bands.begin() + i); R.bands.insert(R.bands.begin() + to, x);
        rbRender(d, R); return "1";
    }
    if (name == "show") { if (!band) return "0"; band->style.removeAll("HIDDEN"); if (b != "1") band->style << "HIDDEN"; rbRender(d, R); return "1"; }
    if (name == "rect") {
        if (!band || !R.shown[i]) return "";
        const QRect g = R.shown[i]->geometry();
        return QString("%1 %2 %3 %4").arg(g.left()).arg(g.top()).arg(g.left() + g.width()).arg(g.top() + g.height());
    }
    if (name == "height") return QString::number(R.bar->height());
    if (name == "rows") { QSet<int> tops; for (QWidget *w : R.shown) if (w) tops.insert(w->y()); return QString::number(tops.size()); }
    if (name == "hit") {                                  // by the bands' rectangles: the dialog may not be shown yet
        const QPoint at(a.toInt(), b.toInt());
        for (size_t k = 0; k < R.shown.size(); ++k) if (QWidget *w = R.shown[k]) if (w->geometry().contains(at)) {
            const QPoint in = at - w->pos();
            QWidget *g = w->findChild<QWidget *>("ood-rbgrip"), *t = w->findChild<QLabel *>("ood-rbtext");
            return QString::number(k) + " " + (g && g->geometry().contains(in) ? "GRABBER" : t && t->geometry().contains(in) ? "CAPTION" : "CLIENT");
        }
        return "-1 NOWHERE";
    }
    if (name == "colors") { if (!a.isEmpty()) R.bk = a; if (!b.isEmpty()) R.fg = b; R.bar->setStyleSheet(rbStyle(R)); return "1"; }
    return "";
}

class SelectOnFocus : public QObject {
public:
    using QObject::QObject;
    bool eventFilter(QObject *o, QEvent *e) override {
        if (e->type() == QEvent::FocusIn) if (auto *cb = qobject_cast<QComboBox *>(o)) if (cb->lineEdit()) QTimer::singleShot(0, cb->lineEdit(), &QLineEdit::selectAll);
        return false;
    }
};

/*---- tool tips: behaviour as in oodialog-web.js v0.18.0 ----
 * A ToolTip is not a control: it is a set of tools kept by its dialog under the tool tip's ID, and one
 * floating box for the whole process.  A tool is a control (host its ID), the dialog's client area (host 0),
 * or a rectangle of either; its text is fixed, or asked each time with NEEDTEXT.  The pointer resting on a
 * tool for the delay makes the tip due.  Events go to Rexx as TT ttId SHOW|POP|NEEDTEXT toolKey, and
 * RELAY toolKey SEP x SEP y for a tool the program manages.  A tree-view asks GETINFOTIP for its items. */
struct TipTool { QString key; int host = 0; bool hasRect = false; QRect rect; bool hasText = false; QString text; bool relay = false; };
struct Tip {
    int id = 0;
    std::vector<TipTool> tools;
    int delay = 500, maxWidth = 0;
    QString title, events;
    QString bk, fg;                                 // v0.24.0: CSS colours, '' for the usual ones
    std::vector<int> margin;                        // v0.24.0: top right bottom left, added to the usual padding; empty for none
    bool active = true;
    std::set<int> hosts, relayHosts;
    std::map<int, QString> current;                 // host -> the key of the tool the pointer is on
    std::map<int, QTimer *> timers;                 // host -> its delay timer (each window has its own)
    int rearmHost = -1;
};
struct TipBox {
    QFrame *el = nullptr; QLabel *title = nullptr, *body = nullptr;
    Dlg *d = nullptr; int tt = 0; QString tool; bool shown = false;
    QPoint at;                                      // the pointer, in screen pixels
} tipBox;
QFrame *tipEl() {
    if (!tipBox.el) {
        tipBox.el = new QFrame(nullptr, Qt::ToolTip | Qt::FramelessWindowHint | Qt::WindowTransparentForInput);   // as a Windows tip, it takes no input
        tipBox.el->setAttribute(Qt::WA_TransparentForMouseEvents);
        tipBox.el->setAttribute(Qt::WA_ShowWithoutActivating);
        tipBox.el->setObjectName("ood-tip");
        tipBox.el->setStyleSheet("#ood-tip{background:#fff;color:#333;border:1px solid #767676;border-radius:3px}");
        auto *lay = new QVBoxLayout(tipBox.el); lay->setContentsMargins(7, 3, 7, 3); lay->setSpacing(2);
        tipBox.title = new QLabel(tipBox.el); QFont f = tipBox.title->font(); f.setBold(true); tipBox.title->setFont(f);
        tipBox.body = new QLabel(tipBox.el); tipBox.body->setTextFormat(Qt::PlainText);
        lay->addWidget(tipBox.title); lay->addWidget(tipBox.body);
    }
    return tipBox.el;
}
bool tipHas(const Tip &t, const char *event) { return t.events.split(' ', Qt::SkipEmptyParts).contains(event); }
void tipHide(bool silent) {
    if (tipBox.shown) {
        tipBox.shown = false; tipEl()->hide();
        if (!silent && tipBox.d && dialogs.count(tipBox.d->key) && tipBox.d->tips.count(tipBox.tt) && tipHas(*tipBox.d->tips[tipBox.tt], "POP"))
            fire(tipBox.d->key, "TT", QString::number(tipBox.tt), "POP", tipBox.tool);
    }
    tipBox.tool.clear();
}
void tipLook(const Tip &tt) {                       // the tip's colours and margin (v0.24.0), as the page's: padding 3 7 plus the margin
    QFrame *el = tipEl();
    el->setStyleSheet(QString("#ood-tip{background:%1;color:%2;border:1px solid #767676;border-radius:3px} #ood-tip QLabel{color:%2}")
        .arg(tt.bk.isEmpty() ? QString("#fff") : cssColor(tt.bk).name()).arg(tt.fg.isEmpty() ? QString("#333") : cssColor(tt.fg).name()));
    const auto m = [&](int k) { return tt.margin.empty() ? 0 : tt.margin[k]; };
    el->layout()->setContentsMargins(7 + m(3), 3 + m(0), 7 + m(1), 3 + m(2));
}
void tipDisplay(Dlg *d, Tip &tt, const QString &tool, const QString &text) {
    if (text.isEmpty() || !tt.active) return;
    QFrame *el = tipEl();
    tipLook(tt);
    tipBox.title->setText(tt.title); tipBox.title->setVisible(!tt.title.isEmpty());
    tipBox.body->setText(text);
    tipBox.body->setWordWrap(tt.maxWidth > 0);
    tipBox.body->setMaximumWidth(tt.maxWidth > 0 ? tt.maxWidth : QWIDGETSIZE_MAX);
    el->adjustSize();
    QRect screen = QGuiApplication::primaryScreen() ? QGuiApplication::primaryScreen()->availableGeometry() : QRect(0, 0, 4096, 4096);
    if (QScreen *s = QGuiApplication::screenAt(tipBox.at)) screen = s->availableGeometry();
    el->move(std::min(tipBox.at.x() + 12, screen.right() - el->width() - 4), std::min(tipBox.at.y() + 20, screen.bottom() - el->height() - 4));
    el->show(); el->raise();
    tipBox.shown = true; tipBox.d = d; tipBox.tt = tt.id; tipBox.tool = tool;
    if (tipHas(tt, "SHOW")) fire(d->key, "TT", QString::number(tt.id), "SHOW", tool);
}
void tipDue(Dlg *d, Tip &tt, const TipTool &tool) {
    tipBox.d = d; tipBox.tt = tt.id; tipBox.tool = tool.key;
    if (tool.hasText) tipDisplay(d, tt, tool.key, tool.text);
    else fire(d->key, "TT", QString::number(tt.id), "NEEDTEXT", tool.key);
}
void tipTrackAll(Dlg *d) {                          // the pointer's moves must reach Qt with no button down
    d->win->setMouseTracking(true);
    for (QWidget *w : d->win->findChildren<QWidget *>()) w->setMouseTracking(true);
}
void tipLeave(Dlg *d, Tip &tt, int host) {
    if (auto t = tt.timers.find(host); t != tt.timers.end()) t->second->stop();
    const QString cur = tt.current[host];
    if (!cur.isEmpty() && tipBox.d == d && tipBox.tt == tt.id && tipBox.tool == cur) tipHide(false);
    tt.current[host].clear();
    if (tt.rearmHost == host) tt.rearmHost = -1;
}
void tipArm(Dlg *d, Tip &tt, int host, const QString &key) {
    QTimer *&tm = tt.timers[host];
    if (!tm) { tm = new QTimer(d->win); tm->setSingleShot(true); }
    tm->disconnect();
    const int dk = d->key, ttId = tt.id;
    QObject::connect(tm, &QTimer::timeout, [dk, ttId, host, key] {
        if (!dialogs.count(dk)) return;
        Dlg *dd = dialogs[dk];
        if (!dd->tips.count(ttId)) return;
        Tip &t = *dd->tips[ttId];
        if (t.current[host] != key) return;
        for (const TipTool &tool : t.tools) if (tool.key == key) { tipDue(dd, t, tool); return; }
    });
    tm->start(tt.delay);
}
/* The host a widget belongs to: the innermost control of its dialog that holds it; 0 the client area
 * itself (or a part of it that is no control); -1 not in the client area (the frame, another window). */
int tipHostOf(Dlg *d, QWidget *w, QWidget **hostWidget) {
    if (!w || !(w == d->client || d->client->isAncestorOf(w))) return -1;
    int best = 0; QWidget *bw = d->client;
    for (auto &kv : d->ctrls) {
        QWidget *el = kv.second.el;
        if (!el || !(el == w || el->isAncestorOf(w))) continue;
        if (bw == d->client || bw->isAncestorOf(el)) { best = kv.first; bw = el; }
    }
    *hostWidget = bw;
    return best;
}
void tipTreeMove(Dlg *d, int id, QPoint global);
class TipWatch : public QObject {
public:
    using QObject::QObject;
    Dlg *last = nullptr; int lastTreeH = 0;
    void leaveAll(Dlg *d) {
        if (!d || !dialogs.count(d->key)) return;
        for (auto &kv : d->tips) for (int h : std::set<int>(kv.second->hosts)) tipLeave(d, *kv.second, h);
        tipTreeMove(d, 0, QPoint());
    }
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type t = e->type();
        if (t != QEvent::MouseMove && t != QEvent::MouseButtonPress && t != QEvent::Leave) return false;
        auto *w = qobject_cast<QWidget *>(o);
        if (!w) return false;
        Dlg *d = nullptr, *top = nullptr;                 // top: the window's dialog; d: the innermost dialog holding w, a page (child dialog) too (v0.18.0)
        for (auto &kv : dialogs) if (kv.second->win && kv.second->win == w->window()) top = kv.second;
        for (auto &kv : dialogs) {
            QWidget *dw = kv.second->win;
            if (!dw || !(dw == w || dw->isAncestorOf(w))) continue;
            if (!d || d->win->isAncestorOf(dw)) d = kv.second;
        }
        // the pointer left the window, unless a crossing came from the tip box appearing (it takes no input) while the pointer is still in
        if (t == QEvent::Leave) { if (top && w == top->win && !top->win->frameGeometry().contains(QCursor::pos())) { leaveAll(top); if (last && last != top) leaveAll(last); } return false; }
        {                                                 // Qt passes an event no one takes on to the parents: only the widget under the pointer counts
            auto *me = static_cast<QMouseEvent *>(e);
            static quint64 lastStamp = 0; static int lastType = 0; static QPointF lastGlobal;
            if (me->timestamp() == lastStamp && (int)t == lastType && me->globalPosition() == lastGlobal) return false;
            lastStamp = me->timestamp(); lastType = (int)t; lastGlobal = me->globalPosition();
        }
        if (last && last != d) leaveAll(last);
        last = d;
        if (!d || (d->tips.empty() && d->infoTipTrees.empty())) return false;
        const QPoint g = static_cast<QMouseEvent *>(e)->globalPosition().toPoint();
        QWidget *hw = nullptr;
        const int host = tipHostOf(d, w, &hw);
        if (t == QEvent::MouseButtonPress) {             // a press ends the tip of the window pressed, and its wait
            for (auto &kv : d->tips) {
                Tip &tt = *kv.second;
                if (auto tm = tt.timers.find(host); tm != tt.timers.end()) tm->second->stop();
                if (!tt.current[host].isEmpty() && tipBox.tt == tt.id && tipBox.tool == tt.current[host]) tipHide(false);
            }
            tipTreeMove(d, 0, QPoint());
            return false;
        }
        tipBox.at = g;
        const bool held = static_cast<QMouseEvent *>(e)->buttons() != Qt::NoButton;   // (v0.33.0: a drag arms no item tip, as Windows shows none with a button down)
        tipTreeMove(d, d->infoTipTrees.count(host) && !held ? host : 0, g);
        for (auto &kv : d->tips) {
            Tip &tt = *kv.second;
            for (int h : std::set<int>(tt.hosts)) if (h != host) tipLeave(d, tt, h);
            if (host < 0 || !tt.hosts.count(host)) continue;
            QWidget *hostW = host ? d->ctrls[host].el : d->client;
            const QPoint p = hostW->mapFromGlobal(g);
            const TipTool *tool = nullptr;
            for (const TipTool &x : tt.tools) if (x.host == host && (!x.hasRect || (p.x() >= x.rect.left() && p.x() < x.rect.right() && p.y() >= x.rect.top() && p.y() < x.rect.bottom()))) { tool = &x; break; }
            if (tool && (tool->relay || tt.relayHosts.count(host))) fire(d->key, "TT", QString::number(tt.id), "RELAY", tool->key + FS + QString::number(p.x()) + FS + QString::number(p.y()));
            const QString key = tool ? tool->key : QString();
            if (key == tt.current[host]) continue;
            tipLeave(d, tt, host);
            tt.current[host] = key;
            if (tool && tt.active) { tipArm(d, tt, host, key); tt.rearmHost = host; }
        }
        return false;
    }
};
TipWatch *tipWatch = nullptr;
struct TreeTipState { Dlg *d = nullptr; int id = 0, h = 0; QTimer *timer = nullptr; } treeTip;
void tipTreeMove(Dlg *d, int id, QPoint global) {    // a tree-view's or (v0.33.0) list-view's own tips: GETINFOTIP for the item under the pointer
    int h = 0;                                       // a tree item's handle; a list-view row's index + 1 (0 is none), sent as the index
    bool isLv = false;
    if (id && d->ctrls.count(id) && d->ctrls[id].tv) {
        QTreeWidget *tw = d->ctrls[id].tv->w;
        if (QTreeWidgetItem *it = tw->itemAt(tw->viewport()->mapFromGlobal(global))) h = it->data(0, Qt::UserRole).toInt();
    } else if (id && d->ctrls.count(id) && d->ctrls[id].lv) {
        isLv = true;
        Lv &L = *d->ctrls[id].lv;
        QAbstractItemView *v = L.iv && L.iv->isVisible() ? (QAbstractItemView *)L.iv : L.w;
        const QModelIndex ix = v->indexAt(v->viewport()->mapFromGlobal(global));
        if (ix.isValid()) h = ix.row() + 1;
    }
    const QString tool = (isLv ? "lv" : "tv") + QString::number(id);
    if (treeTip.d == d && treeTip.id == id && treeTip.h == h) return;
    if (treeTip.timer) treeTip.timer->stop();
    if (tipBox.shown && tipBox.d == treeTip.d && (tipBox.tool == "tv" + QString::number(treeTip.id) || tipBox.tool == "lv" + QString::number(treeTip.id))) tipHide(false);
    treeTip.d = d; treeTip.id = id; treeTip.h = h;
    if (!h || !d->subs.count(QString::number(id) + ".GETINFOTIP")) return;
    if (!treeTip.timer) { treeTip.timer = new QTimer(); treeTip.timer->setSingleShot(true); }
    treeTip.timer->disconnect();
    const int dk = d->key, ttId = 60000 + id;
    QObject::connect(treeTip.timer, &QTimer::timeout, [dk, id, h, ttId, isLv, tool] {
        if (!dialogs.count(dk) || treeTip.h != h || treeTip.id != id) return;
        Dlg *dd = dialogs[dk];
        tipBox.d = dd; tipBox.tt = ttId; tipBox.tool = tool;
        note(dd, id, "GETINFOTIP", QString::number(isLv ? h - 1 : h));
    });
    const int delay = d->tips.count(ttId) ? d->tips[ttId]->delay : 500;
    treeTip.timer->start(delay);
}
Tip &tipSet(Dlg *d, int ttId) {
    auto &t = d->tips[ttId];
    if (!t) { t = std::make_shared<Tip>(); t->id = ttId; }
    if (!tipWatch) { tipWatch = new TipWatch(qApp); qApp->installEventFilter(tipWatch); }
    return *t;
}
QString tipOp(Dlg *d, int ttId, const QString &name, const QString &a, const QString &b) {
    Tip &tt = tipSet(d, ttId);
    if (name == "add") {
        const QJsonObject o = QJsonDocument::fromJson(a.toUtf8()).object();
        TipTool t;
        t.key = o["key"].toString(); t.host = o["host"].toInt();
        if (o["rect"].isArray()) { const QJsonArray r = o["rect"].toArray(); t.hasRect = true; t.rect = QRect(QPoint(r[0].toInt(), r[1].toInt()), QPoint(r[2].toInt() - 1, r[3].toInt() - 1)); }
        if (o["text"].isString()) { t.hasText = true; t.text = o["text"].toString(); }
        tt.tools.erase(std::remove_if(tt.tools.begin(), tt.tools.end(), [&](const TipTool &x) { return x.key == t.key; }), tt.tools.end());
        tt.tools.push_back(t);
        tt.hosts.insert(t.host);
        if (t.host && d->ctrls.count(t.host)) { QWidget *el = d->ctrls[t.host].el; el->setToolTip(QString()); if (d->ctrls[t.host].main) d->ctrls[t.host].main->setToolTip(QString()); }
        tipTrackAll(d);
        return "1";
    }
    if (name == "del") { tt.tools.erase(std::remove_if(tt.tools.begin(), tt.tools.end(), [&](const TipTool &x) { return x.key == a; }), tt.tools.end()); return "1"; }
    if (name == "text") {
        for (TipTool &x : tt.tools) if (x.key == a) { x.hasText = b != FS; x.text = x.hasText ? b : QString(); return "1"; }
        return "0";
    }
    if (name == "relay") { if (b == "1") tt.relayHosts.insert(a.toInt()); else tt.relayHosts.erase(a.toInt()); return "1"; }
    if (name == "count") return QString::number(tt.tools.size());
    if (name == "delay") { tt.delay = std::max(0, a.toInt()); return "1"; }
    if (name == "maxWidth") { const int old = tt.maxWidth; tt.maxWidth = a.toInt(); return QString::number(old ? old : -1); }
    if (name == "title") { tt.title = a; return "1"; }
    if (name == "active") { tt.active = a == "1"; if (!tt.active && tipBox.tt == tt.id && tipBox.d == d) tipHide(false); return "1"; }
    if (name == "events") { tt.events = a; return "1"; }
    if (name == "show") { if (tipBox.d == d && tipBox.tt == tt.id && !tipBox.tool.isEmpty()) tipDisplay(d, tt, tipBox.tool, a); return "1"; }   // the answer to NEEDTEXT or GETINFOTIP
    if (name == "pos") { tipEl()->move(a.toInt(), b.toInt()); return "1"; }                                                                    // screen pixels
    if (name == "pop") {
        if (tipBox.d == d && tipBox.tt == tt.id) tipHide(false);
        if (tt.rearmHost >= 0) { const QString cur = tt.current[tt.rearmHost]; if (!cur.isEmpty() && tt.active) tipArm(d, tt, tt.rearmHost, cur); }   // still on the tool: due again
        return "1";
    }
    if (name == "shown") return tipBox.shown && tipBox.d == d && tipBox.tt == tt.id ? tipBox.tool + FS + (tipBox.title->isVisible() ? tipBox.title->text() : QString()) + tipBox.body->text() : QString();
    if (name == "tree") { const int id = a.toInt(); if (!d->ctrls.count(id)) return "0"; d->infoTipTrees.insert(id); tipTrackAll(d); return "1"; }
    if (name == "colors") { tt.bk = a; tt.fg = b; return "1"; }                                   // v0.24.0
    if (name == "margin") {                               // "left top right bottom" in pixels; all 0: none
        const QStringList v = a.split(' ', Qt::SkipEmptyParts);
        tt.margin.clear();
        bool any = false; for (const QString &x : v) if (x.toInt()) any = true;
        if (any) tt.margin = {v.value(1).toInt(), v.value(2).toInt(), v.value(3).toInt(), v.value(0).toInt()};
        return "1";
    }
    if (name == "toolRect") {
        for (TipTool &x : tt.tools) if (x.key == a) {
            const QStringList r = b.split(' ', Qt::SkipEmptyParts);
            x.hasRect = true; x.rect = QRect(QPoint(r.value(0).toInt(), r.value(1).toInt()), QPoint(r.value(2).toInt() - 1, r.value(3).toInt() - 1));
            return "1";
        }
        return "0";
    }
    if (name == "measure") {                              // the size the tip of this text takes: "w h"
        const bool shown = tipBox.shown;
        QFrame *el = tipEl();
        const QString t0 = tipBox.title->text(), b0 = tipBox.body->text();
        tipLook(tt);
        tipBox.title->setText(tt.title); tipBox.title->setVisible(!tt.title.isEmpty());
        tipBox.body->setText(a); tipBox.body->setWordWrap(tt.maxWidth > 0); tipBox.body->setMaximumWidth(tt.maxWidth > 0 ? tt.maxWidth : QWIDGETSIZE_MAX);
        el->adjustSize();
        const QSize sz = el->sizeHint();
        if (shown) { tipBox.title->setText(t0); tipBox.body->setText(b0); el->adjustSize(); }
        return QString::number(sz.width()) + " " + QString::number(sz.height());
    }
    return "";
}

/* v0.29.0: the notices oodialog-wasm v0.41.0 sends that no Qt signal gives (its t51_events):
   a button's HOTITEM as the pointer comes and goes; a tab strip's KEYDOWN; a KEYINPUT list box's VKEYTOITEM (the key and the
   caret's index before it moves); a track bar's keys, moved as Windows' (left and up go down by the line size, Page Up down by
   the page size, Home to the low end), each with its TRACK code and ENDTRACK when the key is let go; a status bar's SBCLICK,
   SBDBLCLK, SBRCLICK and SBRDBLCLK (the part from 1, 0 off the parts, and the point); a month calendar's RELEASED. */
int tbPage(QSlider *s) {                                  // a track bar's page: a fifth of the range until TBM_SETPAGESIZE, as Windows
    return s->property("oodPageSet").toBool() ? s->pageStep() : std::max(1, (int)std::lround((s->maximum() - s->minimum()) / 5.0));
}
class NoteEvents : public QObject {
public:
    NoteEvents(Dlg *d, int id, QObject *parent) : QObject(parent), d(d), key(d->key), id(id) {}
    bool eventFilter(QObject *o, QEvent *e) override {
        const QEvent::Type t = e->type();
        switch (t) {                                      // only these: a widget being destroyed is sent others, and the control's pointers may be gone
        case QEvent::ChildAdded: case QEvent::Enter: case QEvent::Leave: case QEvent::KeyPress: case QEvent::KeyRelease:
        case QEvent::MouseButtonPress: case QEvent::MouseButtonDblClick: case QEvent::MouseButtonRelease: break;
        default: return false;
        }
        if (!dlgAlive(key, d)) return false;              // the dialog has gone; its widgets not yet
        auto it = d->ctrls.find(id);
        if (it == d->ctrls.end()) return false;
        Ctl &c = it->second;
        if (t == QEvent::ChildAdded) {                    // a status bar's parts and a calendar's insides are made again: they report too
            if (auto *w = qobject_cast<QWidget *>(static_cast<QChildEvent *>(e)->child())) w->installEventFilter(this);
            return false;
        }
        if (qobject_cast<QAbstractButton *>(c.main) && o == c.main && (t == QEvent::Enter || t == QEvent::Leave)) {
            note(d, id, "HOTITEM", t == QEvent::Enter ? "1" : "0");          // BCN_HOTITEMCHANGE
            return false;
        }
        if (t == QEvent::KeyPress) {
            auto *ke = static_cast<QKeyEvent *>(e);
            if (c.tab && o == c.tab->bar) note(d, id, "KEYDOWN", QString::number(virtualKey(ke->key(), ke->modifiers())));   // TCN_KEYDOWN
            if (auto *lw = qobject_cast<QListWidget *>(c.main); lw && o == lw && has(c.opts, "KEYINPUT"))
                note(d, id, "VKEYTOITEM", QString::number(virtualKey(ke->key(), ke->modifiers())) + FS + QString::number(std::max(0, lw->currentRow())));
            if (auto *sl = qobject_cast<QSlider *>(c.main); sl && o == sl) {
                const int lo = sl->minimum(), hi = sl->maximum(), v = sl->value(), line = sl->singleStep(), page = tbPage(sl);
                QString code; int to = v;
                switch (ke->key()) {
                case Qt::Key_Left: case Qt::Key_Up: code = "UP"; to = v - line; break;
                case Qt::Key_Right: case Qt::Key_Down: code = "DOWN"; to = v + line; break;
                case Qt::Key_PageUp: code = "PAGEUP"; to = v - page; break;
                case Qt::Key_PageDown: code = "PAGEDOWN"; to = v + page; break;
                case Qt::Key_Home: code = "TOP"; to = lo; break;
                case Qt::Key_End: code = "BOTTOM"; to = hi; break;
                default: return false;
                }
                { QSignalBlocker hush(sl); sl->setValue(std::clamp(to, lo, hi)); }
                sl->setProperty("oodKbdMoved", true);
                note(d, id, "TRACK", QString::number(sl->value()) + FS + code);
                return true;                              // not Qt's move as well
            }
        }
        if (t == QEvent::KeyRelease) {
            if (auto *sl = qobject_cast<QSlider *>(c.main); sl && o == sl && sl->property("oodKbdMoved").toBool() && !static_cast<QKeyEvent *>(e)->isAutoRepeat()) {
                sl->setProperty("oodKbdMoved", false);
                note(d, id, "TRACK", QString::number(sl->value()) + FS + "ENDTRACK");
            }
        }
        if (c.stb && (t == QEvent::MouseButtonPress || t == QEvent::MouseButtonDblClick)) {
            auto *me = static_cast<QMouseEvent *>(e);
            const QPoint at = c.stb->bar->mapFromGlobal(me->globalPosition().toPoint());
            int part = 1;
            if (!c.stb->simple) {
                part = 0; int k = 0;
                for (QObject *ch : c.stb->bar->children()) if (auto *w = qobject_cast<QWidget *>(ch)) {
                    ++k;
                    if (at.x() >= w->x() && at.x() < w->x() + w->width()) { part = k; break; }
                }
            }
            const bool dbl = t == QEvent::MouseButtonDblClick;
            QString ev;
            if (me->button() == Qt::LeftButton) ev = dbl ? "SBDBLCLK" : "SBCLICK";
            else if (me->button() == Qt::RightButton) ev = dbl ? "SBRDBLCLK" : "SBRCLICK";
            if (!ev.isEmpty()) note(d, id, ev, QString::number(part) + FS + QString::number(at.x()) + " " + QString::number(at.y()));
            return true;                                  // taken where it lands: a part ignores it, and Qt would give the same press to the bar again
        }
        if (c.mc && t == QEvent::MouseButtonRelease) note(d, id, "RELEASED", "");   // NM_RELEASEDCAPTURE
        return false;
    }
    Dlg *d; int key; int id;
};
void noteWire(Dlg *d, Ctl &c) {
    const bool wanted = qobject_cast<QAbstractButton *>(c.main) || c.tab || qobject_cast<QListWidget *>(c.main) || qobject_cast<QSlider *>(c.main) || c.stb || c.mc;
    if (!wanted || !c.el) return;
    auto *n = new NoteEvents(d, c.id, c.el);
    c.el->installEventFilter(n);
    if (c.main && c.main != c.el) c.main->installEventFilter(n);
    if (c.tab && c.tab->bar) c.tab->bar->installEventFilter(n);
    if (c.stb || c.mc) for (QWidget *w : c.el->findChildren<QWidget *>()) w->installEventFilter(n);
}

void addControl(Dlg *d, const std::map<QString, QString> &s) {
    auto get = [&](const char *k) { auto it = s.find(k); return it == s.end() ? QString() : it->second; };
    Ctl c;
    c.id = get("id").toInt();
    c.kind = get("kind").toUpper();
    c.opts = get("opts").toUpper();
    const QString text = get("text");
    c.rawText = text;
    if (has(c.opts, "GROUP")) d->group++;
    c.group = d->group;
    QWidget *parent = d->client;
    const int id = c.id;
    if (c.kind == "BUTTON") {
        auto *b = new QPushButton(text, parent);
        b->setAutoDefault(false);
        if (has(c.opts, "DEFAULT")) { b->setDefault(true); d->defId = id; }
        QObject::connect(b, &QPushButton::clicked, [d, id] { cmd(d, d->ctrls[id], 0, true); });
        c.el = c.main = b;
    } else if (c.kind == "CHECK" || c.kind == "RADIO") {
        QAbstractButton *b;
        if (c.kind == "RADIO") {
            b = new QRadioButton(text, parent);
            b->setAutoExclusive(false);
            auto &g = d->radioGroups[c.group];
            if (!g) { g = new QButtonGroup(d->client); g->setExclusive(true); }
            g->addButton(b);
        } else {
            auto *cb = new QCheckBox(text, parent);
            if (has(c.opts, "3STATE")) cb->setTristate(true);
            b = cb;
        }
        if (has(c.opts, "LTEXT")) b->setLayoutDirection(Qt::RightToLeft);
        QObject::connect(b, &QAbstractButton::clicked, [d, id] { cmd(d, d->ctrls[id], 0, true); });
        c.el = c.main = b;
    } else if (c.kind == "GROUP") {
        auto *g = new QGroupBox(plain(text), parent);
        c.el = c.main = g;
    } else if (c.kind == "STATIC") {
        auto *l = new QLabel(plain(text), parent);
        l->setWordWrap(true);
        Qt::Alignment a = Qt::AlignLeft;
        if (has(c.opts, "CENTER")) a = Qt::AlignHCenter; else if (has(c.opts, "RIGHT")) a = Qt::AlignRight;
        l->setAlignment(a | Qt::AlignTop);
        if (has(c.opts, "BORDER")) l->setFrameStyle(QFrame::Box | QFrame::Plain);
        if (has(c.opts, "NOTIFY")) l->installEventFilter(new ClickFilter(d, id, l));
        c.el = c.main = l;
    } else if (c.kind == "FRAME") {
        auto *f = new QFrame(parent);
        f->setFrameStyle((has(c.opts, "RECT") ? QFrame::Panel : QFrame::Box) | (has(c.opts, "ETCHED") ? QFrame::Sunken : QFrame::Plain));
        if (has(c.opts, "RECT")) {
            f->setAutoFillBackground(true);
            QPalette p = f->palette();
            p.setColor(QPalette::Window, has(c.opts, "WHITE") ? Qt::white : has(c.opts, "GRAY") ? QColor(160, 160, 160) : Qt::black);
            f->setPalette(p);
        }
        c.el = c.main = f;
    } else if (c.kind == "EDIT") {
        if (has(c.opts, "MULTILINE")) {
            auto *t = new QPlainTextEdit(text, parent);
            editReadOnly(t, has(c.opts, "READONLY"));
            if (has(c.opts, "NOBORDER")) t->setFrameShape(QFrame::NoFrame);          // v0.33.0, as the one-line edit
            if (has(c.opts, "HSCROLL") || has(c.opts, "AUTOSCROLLH")) { t->setLineWrapMode(QPlainTextEdit::NoWrap); if (!has(c.opts, "HSCROLL")) t->setHorizontalScrollBarPolicy(Qt::ScrollBarAlwaysOff); }   // (a bar only with HSCROLL) v0.38.0: no wrapping, as Windows (WS_HSCROLL, ES_AUTOHSCROLL) and the page; the designer chat, REQ-00016905
            if (has(c.opts, "NOWANTRETURN")) { t->setProperty("oodNoReturn", true); t->installEventFilter(new NoReturn(t)); }
            if (has(c.opts, "CENTER") || has(c.opts, "RIGHT")) {            // v0.42.0, ES_CENTER and ES_RIGHT: as the one-line edit
                QTextOption o = t->document()->defaultTextOption();
                o.setAlignment(has(c.opts, "CENTER") ? Qt::AlignHCenter : Qt::AlignRight);
                t->document()->setDefaultTextOption(o);
            }
            const bool number = has(c.opts, "NUMBER"), up = has(c.opts, "UPPER"), low = has(c.opts, "LOWER");
            QObject::connect(t, &QPlainTextEdit::textChanged, t, [d, id, t, number, up, low] {      // connected before the notices, which then read the text put right
                if (number || up || low) editPutRight(t, number, up, low);
                if (!t->property("oodByProgram").toBool() && t->document()->isModified()) d->ctrls[id].modified = true;      // v0.43.0, EM_GETMODIFY; a change of font alone does not count
            });
            QObject::connect(t, &QPlainTextEdit::textChanged, [d, id] { cmd(d, d->ctrls[id], 0x400); cmd(d, d->ctrls[id], 0x300); });
            c.el = c.main = t;
        } else {
            auto *e = new QLineEdit(text, parent);
            if (has(c.opts, "PASSWORD")) e->setEchoMode(QLineEdit::Password);
            editReadOnly(e, has(c.opts, "READONLY"));
            if (has(c.opts, "NUMBER")) e->setValidator(new QRegularExpressionValidator(QRegularExpression("[0-9]*"), e));
            if (has(c.opts, "CENTER")) e->setAlignment(Qt::AlignHCenter); else if (has(c.opts, "RIGHT")) e->setAlignment(Qt::AlignRight);
            if (has(c.opts, "NOBORDER")) e->setFrame(false);
            const bool up = has(c.opts, "UPPER"), low = has(c.opts, "LOWER");
            QObject::connect(e, &QLineEdit::textEdited, [d, id, e, up, low](const QString &t) {
                if (up && t != t.toUpper()) e->setText(t.toUpper());
                if (low && t != t.toLower()) e->setText(t.toLower());
                d->ctrls[id].modified = true;
            });
            QObject::connect(e, &QLineEdit::textChanged, [d, id] { cmd(d, d->ctrls[id], 0x400); cmd(d, d->ctrls[id], 0x300); });
            c.el = c.main = e;
        }
    } else if (c.kind == "LIST") {
        auto *l = new QListWidget(parent);
        if (has(c.opts, "MULTI") || has(c.opts, "EXTSEL")) l->setSelectionMode(has(c.opts, "EXTSEL") ? QAbstractItemView::ExtendedSelection : QAbstractItemView::MultiSelection);
        if (has(c.opts, "SORT")) l->setProperty("oodSort", true);      // v0.42.0: placed by "add" (LB_INSERTSTRING does not sort)
        QObject::connect(l, &QListWidget::currentRowChanged, [d, id, l] { if (!l->property("oodByProgram").toBool()) cmd(d, d->ctrls[id], 1); });   // LBN_SELCHANGE: the user's change only (v0.21.0)
        QObject::connect(l, &QListWidget::itemDoubleClicked, [d, id] { cmd(d, d->ctrls[id], 2); });
        c.el = c.main = l;
    } else if (c.kind == "COMBO") {
        auto *b = new QComboBox(parent);
        const bool droplist = has(c.opts, "LIST") && !has(c.opts, "SIMPLE");
        b->setEditable(!droplist);
        if (has(c.opts, "SORT")) { b->setProperty("oodSort", true); b->setInsertPolicy(QComboBox::InsertAlphabetically); }
        if (!droplist) {
            b->setInsertPolicy(QComboBox::NoInsert);     // Enter in the edit adds no item, as on Windows
            b->installEventFilter(new SelectOnFocus(b));  // and taking the focus selects the edit's text
        }
        QObject::connect(b, QOverload<int>::of(&QComboBox::activated), [d, id] { cmd(d, d->ctrls[id], 9); cmd(d, d->ctrls[id], 1); });
        if (!droplist) QObject::connect(b, &QComboBox::editTextChanged, [d, id] { cmd(d, d->ctrls[id], 6); cmd(d, d->ctrls[id], 5); });
        c.el = c.main = b;
    } else if (c.kind == "PROGRESS") {
        auto *p = new QProgressBar(parent);
        p->setRange(0, 100);
        p->setTextVisible(false);
        if (has(c.opts, "VERTICAL")) p->setOrientation(Qt::Vertical);
        c.el = c.main = p;
    } else if (c.kind == "LISTVIEW") {
        auto L = std::make_shared<Lv>();
        L->single = has(c.opts, "SINGLESEL");
        L->view = has(c.opts, "REPORT") ? "REPORT" : has(c.opts, "SMALLICON") ? "SMALLICON" : has(c.opts, "LIST") ? "LIST" : "ICON";
        L->w = new LvTree(parent);
        L->w->setObjectName("ood-lv");
        L->w->setRootIsDecorated(false);
        L->w->setSelectionMode(L->single ? QAbstractItemView::SingleSelection : QAbstractItemView::ExtendedSelection);
        c.lv = L;
        {                                                 // the page's geometry: rows a line and 2 px, the header a line and 5 px
            const int line = QFontMetrics(d->win->font()).height();
            L->w->setUniformRowHeights(true);
            L->w->setStyleSheet(QString("QTreeView::item { height: %1px; padding: 0px 6px; } QHeaderView::section { padding: 2px 6px; }").arg(line + 2));
            L->w->header()->setFixedHeight(line + 5);
            L->w->viewport()->installEventFilter(new NoDragSelect(L->w));
        }
        {                                                 // v0.32.0: the ICON, SMALLICON and LIST views: a list view over the tree, sharing its
            auto *v = new QListView(L->w);                // rows (model), selection and current row, so every op and notice is the tree's
            v->setObjectName("ood-lvicons");
            v->setModel(L->w->model()); v->setSelectionModel(L->w->selectionModel());
            v->setEditTriggers(QAbstractItemView::NoEditTriggers);
            v->viewport()->installEventFilter(new NoDragSelect(v));
            v->hide();
            L->iv = v;
            QTreeWidget *tw = L->w;
            QObject::connect(v, &QListView::clicked, tw, [tw](const QModelIndex &ix) { if (QTreeWidgetItem *it = tw->topLevelItem(ix.row())) emit tw->itemClicked(it, 0); });
            QObject::connect(v, &QListView::doubleClicked, tw, [tw](const QModelIndex &ix) { if (QTreeWidgetItem *it = tw->topLevelItem(ix.row())) emit tw->itemDoubleClicked(it, 0); });
            tw->installEventFilter(new LvCover(tw, v));
        }
        lvWire(d, id, L);
        itemEvents[L->w] = new ItemEvents(d, id, L->w, L, nullptr, has(c.opts, "EDIT"));   // v0.33.0: label editing, drags
        QObject::connect(L->w, &QObject::destroyed, [w = L->w] { itemEvents.erase(w); });
        lvRender(*L, d->fx);
        c.el = c.main = L->w;
    } else if (c.kind == "TREEVIEW") {
        auto T = std::make_shared<Tv>();
        T->w = new QTreeWidget(parent);
        T->w->setObjectName("ood-tv");
        T->w->setHeaderHidden(true);
        c.tv = T;
        tvWire(d, id, T);
        itemEvents[T->w] = new ItemEvents(d, id, T->w, nullptr, T, has(c.opts, "EDIT"));   // v0.33.0: label editing, drags, keys
        QObject::connect(T->w, &QObject::destroyed, [w = T->w] { itemEvents.erase(w); });
        c.el = c.main = T->w;
    } else if (c.kind == "TAB") {
        auto t = std::make_shared<TabC>();
        auto *tb = new TabBox(parent);
        t->box = tb;
        t->box->setObjectName("ood-tab");
        t->bar = new QTabBar(t->box);
        t->bar->setObjectName("ood-tabstrip");
        t->bar->setExpanding(false);
        if (!has(c.opts, "FOCUSNEVER")) t->bar->setFocusPolicy(Qt::StrongFocus);   // v0.29.0: a click gives the tab control the focus, as Windows and the page (TCS_FOCUSNEVER: never)
        auto *frame = new QFrame(t->box);
        frame->setFrameStyle(QFrame::StyledPanel | QFrame::Raised);
        tb->bar = t->bar; tb->frame = frame;
        QObject::connect(t->bar, &QTabBar::currentChanged, [d, id, t](int i) {
            if (t->rendering || i < 0) return;
            note(d, id, "SELCHANGING", "");
            t->cur = i;
            note(d, id, "SELCHANGE", "");
        });
        c.tab = t;
        c.el = c.main = t->box;
    } else if (c.kind == "IMAGE") {                      // createStaticImage: a bitmap or icon
        auto *l = new QLabel(parent);
        l->setObjectName("ood-image");
        if (has(c.opts, "CENTERIMAGE")) l->setAlignment(Qt::AlignCenter); else l->setAlignment(Qt::AlignLeft | Qt::AlignTop);
        if (has(c.opts, "SUNKEN") || has(c.opts, "BORDER")) l->setFrameStyle(QFrame::Box | QFrame::Plain);
        c.el = c.main = l;
    } else if (c.kind == "TRACKBAR") {
        auto *s = new SelSlider(has(c.opts, "VERTICAL") ? Qt::Vertical : Qt::Horizontal, parent);
        if (has(c.opts, "ENABLESELRANGE")) s->setProperty("oodSelRange", true);   // v0.37.0: the selection range is drawn
        s->setRange(0, 100); s->setPageStep(20); s->setSingleStep(1);
        s->autoTics = has(c.opts, "AUTOTICKS"); s->noTics = has(c.opts, "NOTICKS");   // v0.48.0
        if (!s->noTics) s->setTickPosition(has(c.opts, "BOTH") ? QSlider::TicksBothSides : has(c.opts, "TOP") || has(c.opts, "LEFT") ? QSlider::TicksAbove : QSlider::TicksBelow);
        s->setTics();
        if (has(c.opts, "VERTICAL")) s->setInvertedAppearance(true);
        QObject::connect(s, &QSlider::sliderMoved, [d, id](int v) { note(d, id, "TRACK", QString::number(v) + FS + "DRAG"); });
        QObject::connect(s, &QSlider::actionTriggered, [d, id, s](int action) {
            if (action == QAbstractSlider::SliderMove) return;          // a drag: sliderReleased gives its ENDTRACK
            QTimer::singleShot(0, s, [d, id, s] { if (!s->isSliderDown()) note(d, id, "TRACK", QString::number(s->value()) + FS + "ENDTRACK"); });
        });
        QObject::connect(s, &QSlider::sliderReleased, [d, id, s] { note(d, id, "TRACK", QString::number(s->value()) + FS + "ENDTRACK"); });
        c.el = c.main = s;
    } else if (c.kind == "SCROLLBAR") {                   // v0.24.0: a scroll bar of its own
        /* The thumb's place is the program's: it changes only by sb.pos.  What the user does is sent as
         * ('SB', id, code, position), codes as Windows' SB_ values: 0 line up, 1 line down, 2 page up,
         * 3 page down, 4 thumb released at position, 5 thumb dragged to position, 6 top, 7 bottom, 8 end.
         * After the event the thumb goes back to the program's place. */
        auto *sb = new OodScrollBar(has(c.opts, "VERTICAL") ? Qt::Vertical : Qt::Horizontal, parent);
        sb->setObjectName("ood-sbar");
        sb->setRange(0, 100); sb->setValue(0); sb->setProperty("oodPos", 0);
        sb->setPageStep(10); sb->setSingleStep(1);
        sb->setFocusPolicy(Qt::StrongFocus);
        auto send = [d, id](int code, int pos) { fire(d->key, "SB", QString::number(id), QString::number(code), QString::number(pos)); };
        QObject::connect(sb, &QAbstractSlider::actionTriggered, [sb, send](int action) {
            if (action == QAbstractSlider::SliderMove) {      // once for each place the thumb is dragged to, as the page's input events
                if (sb->isSliderDown() && sb->property("oodDragAt").toInt() != sb->sliderPosition() + 1) { sb->setProperty("oodDragAt", sb->sliderPosition() + 1); send(5, sb->sliderPosition()); }
                return;
            }
            int code = -1;
            switch (action) {
            case QAbstractSlider::SliderSingleStepSub: code = 0; break;
            case QAbstractSlider::SliderSingleStepAdd: code = 1; break;
            case QAbstractSlider::SliderPageStepSub: code = 2; break;
            case QAbstractSlider::SliderPageStepAdd: code = 3; break;
            case QAbstractSlider::SliderToMinimum: code = 6; break;
            case QAbstractSlider::SliderToMaximum: code = 7; break;
            }
            if (code < 0) return;
            sb->setSliderPosition(sb->property("oodPos").toInt());   // (the action has not moved the value yet: it stays the program's)
            send(code, 0); send(8, 0);
        });
        QObject::connect(sb, &QAbstractSlider::sliderReleased, [sb, send] {
            const int v = sb->sliderPosition();
            sb->setProperty("oodDragAt", 0);
            { QSignalBlocker hush(sb); sb->setValue(sb->property("oodPos").toInt()); }
            send(4, v); send(8, 0);
        });
        c.el = c.main = sb;
    } else if (c.kind == "DATETIMEPICKER") {
        auto *e = new OodDtp(parent, d, id, c.opts);     // v0.19.0: drawn here, as the page draws its own (oodialog-wasm v0.34.0)
        c.el = c.main = e;
    } else if (c.kind == "MONTHCALENDAR") {
        auto *box = new QWidget(parent);
        box->setObjectName("ood-mc");
        box->setAutoFillBackground(true);
        auto *lay = new QVBoxLayout(box); lay->setContentsMargins(0, 0, 0, 0); lay->setSpacing(0);
        auto m = std::make_shared<Mc>();
        m->cal = new QCalendarWidget(box);
        m->cal->setGridVisible(false);
        m->cal->setHorizontalHeaderFormat(QCalendarWidget::ShortDayNames);
        m->cal->setVerticalHeaderFormat(has(c.opts, "WEEKNUMBERS") ? QCalendarWidget::ISOWeekNumbers : QCalendarWidget::NoVerticalHeader);
        m->cal->setFirstDayOfWeek(Qt::Sunday);
        m->foot = new QToolButton(box);
        m->foot->setObjectName("ood-mc-foot");
        m->foot->setAutoRaise(true);
        m->foot->setFocusPolicy(Qt::NoFocus);
        lay->addWidget(m->cal, 1);
        lay->addWidget(m->foot, 0, Qt::AlignLeft);
        mcViewsMake(d, id, *m, box, lay);                 // v0.29.0
        m->noToday = has(c.opts, "NOTODAY");
        m->dayState = has(c.opts, "DAYSTATE");
        m->today = m->sel = QDate::currentDate();
        m->shownMonth = QDate(m->sel.year(), m->sel.month(), 1);
        m->cal->setSelectedDate(m->sel);
        mcPaint(*m);
        Mc *mp = m.get();
        QObject::connect(m->cal, &QCalendarWidget::clicked, [d, id, mp](QDate day) { mcPick(d, id, *mp, day, true); });
        QObject::connect(m->cal, &QCalendarWidget::activated, [d, id, mp](QDate day) { if (day != mp->sel) mcPick(d, id, *mp, day, true); });
        QObject::connect(m->cal, &QCalendarWidget::currentPageChanged, [d, id, mp](int y, int mo) {   // the user moved a month
            if (mp->quiet) return;
            QDate to(y, mo, 1);
            if (mp->delta > 1 && mp->shownMonth.isValid()) {   // v0.28.0: the arrows move by the delta (Qt's move one month)
                const int moved = (to.year() - mp->shownMonth.year()) * 12 + to.month() - mp->shownMonth.month();
                if (moved == 1 || moved == -1) {
                    to = mp->shownMonth.addMonths(moved * mp->delta);
                    mp->quiet = true; mp->cal->setCurrentPage(to.year(), to.month()); mp->quiet = false;
                }
            }
            mcShow(d, id, *mp, to, true);
        });
        QObject::connect(m->foot, &QToolButton::clicked, [d, id, mp] { mcPick(d, id, *mp, mp->today, true); });
        c.mc = m;
        c.el = box;
        c.main = m->cal;
    } else if (c.kind == "UPDOWN") {
        auto *box = new QWidget(parent);
        box->setObjectName("ood-ud");
        auto *lay = new QVBoxLayout(box); lay->setContentsMargins(0, 0, 0, 0); lay->setSpacing(0);
        auto *up = new QToolButton(box), *dn = new QToolButton(box);
        up->setArrowType(Qt::UpArrow); dn->setArrowType(Qt::DownArrow);
        for (auto *b : {up, dn}) { b->setFocusPolicy(Qt::NoFocus); b->setSizePolicy(QSizePolicy::Expanding, QSizePolicy::Expanding); lay->addWidget(b); }
        if (has(c.opts, "AUTOBUDDY") && !d->order.empty()) c.buddy = d->order.back();
        c.buddyInt = has(c.opts, "BUDDYINT"); c.wrap = has(c.opts, "WRAP");
        auto step = [d, id](int by) {
            Ctl &u = d->ctrls[id];
            int np = u.pos + by;
            if (np > u.hi) np = u.wrap ? u.lo : u.hi;
            if (np < u.lo) np = u.wrap ? u.hi : u.lo;
            note(d, id, "DELTAPOS", QString::number(u.pos) + FS + QString::number(np - u.pos));
            udSet(d, u, np);
        };
        // v0.21.0 (the page's v0.36.0): a click steps by the first row's increment.  While a button is held,
        // after half a second it steps ten times a second by the increment of the last row whose seconds have passed.
        for (auto [b, dir] : {std::pair<QToolButton *, int>{up, 1}, std::pair<QToolButton *, int>{dn, -1}}) {
            auto *hold = new QTimer(b);
            auto held = std::make_shared<bool>(false);
            auto t0 = std::make_shared<QElapsedTimer>();
            auto inc = [d, id](double sec) { int v = 1; auto it = d->ctrls.find(id); if (it != d->ctrls.end()) for (auto &r : it->second.accel) if (sec >= r.first) v = r.second; return v; };
            QObject::connect(b, &QToolButton::pressed, b, [hold, held, t0] { *held = false; t0->start(); hold->setInterval(500); hold->start(); });
            QObject::connect(hold, &QTimer::timeout, b, [hold, held, t0, step, inc, dir] { *held = true; hold->setInterval(100); step(dir * inc(t0->elapsed() / 1000.0)); });
            QObject::connect(b, &QToolButton::released, b, [hold] { hold->stop(); });
            QObject::connect(b, &QToolButton::clicked, b, [held, step, inc, dir] { if (*held) { *held = false; return; } step(dir * inc(0)); });
        }
        c.el = c.main = box;
    } else if (c.kind == "REBAR") {                       // v0.23.0: bands along the top of the dialog, each holding another control
        auto r = std::make_shared<Rb>();
        r->bar = new QWidget(parent);
        r->bar->setObjectName("ood-rb");
        r->bar->setAttribute(Qt::WA_StyledBackground, true);
        r->bar->setStyleSheet(rbStyle(*r));
        r->bar->setFocusPolicy(Qt::NoFocus);
        r->id = id;
        r->dock = has(c.opts, "CCS_NOPARENTALIGN") || has(c.opts, "CCS_NORESIZE") ? "none" : has(c.opts, "CCS_BOTTOM") ? "bottom" : "top";   // v0.29.0, as Windows
        r->mouse = new RbMouse(d, r, r->bar);
        r->bar->setMouseTracking(true); r->bar->installEventFilter(r->mouse);
        c.rb = r;
        c.el = c.main = r->bar;
    } else if (c.kind == "TOOLBAR") {                     // v0.22.0: a row of buttons along the top of the dialog
        auto t = std::make_shared<Tb>();
        t->bar = new QWidget(parent);
        t->bar->setObjectName("ood-tb");
        t->bar->setAttribute(Qt::WA_StyledBackground, true);
        t->bar->setStyleSheet("#ood-tb{background:#f0f0f0;border-bottom:1px solid #d0d0d0}");
        t->bar->setFocusPolicy(Qt::NoFocus);
        t->d = d; t->key = d->key; t->id = id; t->adjustable = has(c.opts, "CCS_ADJUSTABLE");
        t->dock = has(c.opts, "CCS_NOPARENTALIGN") || has(c.opts, "CCS_NORESIZE") ? "none" : has(c.opts, "CCS_BOTTOM") ? "bottom" : "top";
        t->bar->installEventFilter(new TbMouse(t, t->bar));         // v0.29.0: off the buttons
        c.tb = t;
        c.el = c.main = t->bar;
    } else if (c.kind == "STATUSBAR") {                   // v0.21.0: a bar along the bottom of the dialog, in parts
        auto s = std::make_shared<Stb>();
        s->bar = new QWidget(parent);
        s->bar->setObjectName("ood-stb");
        s->bar->setAttribute(Qt::WA_StyledBackground, true);
        s->bar->setStyleSheet("#ood-stb{background:#f0f0f0;border-top:1px solid #d0d0d0}");
        auto *lay = new QHBoxLayout(s->bar); lay->setContentsMargins(0, 1, 0, 0); lay->setSpacing(1);
        s->bar->setFocusPolicy(Qt::NoFocus);
        stbRender(*s);
        c.stb = s;
        c.el = c.main = s->bar;
    } else {                                              // not yet: shown as a labelled placeholder, as the page does
        auto *l = new QLabel(c.kind + " (not yet)", parent);
        l->setObjectName("ood-todo");
        l->setFrameStyle(QFrame::Box | QFrame::Plain);
        c.el = c.main = l;
    }
    place(d, c.el, get("x").toDouble(), get("y").toDouble(), get("cx").toDouble(), get("cy").toDouble());
    if (c.kind == "COMBO") c.el->resize(c.el->width(), qRound(12 * d->fy));   // cy is the dropped height; the box itself is one line, as the page draws it
    noteWire(d, c);
    if (c.stb) {                                          // Windows docks a status bar at the bottom, whatever rectangle is given
        if (c.el->height() > 0 && get("cy").toDouble() > 0) c.stb->height = std::max(18, c.el->height());
        auto *dock = new StbDock(c.el, c.stb.get(), c.el);
        c.el->parentWidget()->installEventFilter(dock);
        dock->dock();
    }
    if (c.rb) {                                           // and a re-bar
        auto *dock = new RbDock(d, c.rb.get(), c.el);
        c.el->parentWidget()->installEventFilter(dock);
        rbDock(d, *c.rb);
    }
    if (c.tb) {                                           // Windows puts a tool bar at the top
        auto *dock = new TbDock(c.tb.get(), c.el);
        c.el->parentWidget()->installEventFilter(dock);
        dock->dock();
    }
    if (c.kind == "UPDOWN" && c.buddy && (has(c.opts, "RIGHT") || has(c.opts, "LEFT"))) {   // sits inside its buddy's edge
        auto b = d->ctrls.find(c.buddy);
        if (b != d->ctrls.end()) {
            const QRect r = b->second.el->geometry();
            const int w = qRound(9 * d->fx);
            c.el->setGeometry(has(c.opts, "RIGHT") ? r.right() - w : r.left() + 1, r.top() + 1, w, r.height() - 2);
        }
    }
    if (c.kind == "TAB") c.el->lower();                  // the pages' controls are its siblings, drawn over it
    if (has(c.opts, "HIDDEN")) c.el->hide(); else c.el->show();
    if (has(c.opts, "DISABLED")) c.main->setEnabled(false);
    if (has(c.opts, "NOTAB")) c.main->setFocusPolicy(Qt::ClickFocus);
    if (c.kind == "STATIC" || c.kind == "GROUP" || c.kind == "FRAME") c.main->setFocusPolicy(Qt::NoFocus);
    d->ctrls[id] = c;
    d->order.push_back(id);
}

Dlg *dialog(const QString &key) {
    auto it = dialogs.find(key.toInt());
    return it == dialogs.end() ? nullptr : it->second;
}

/*---- menus: records "depth 1F id 1F text 1F flags", joined by 1E ----*/
void buildMenu(Dlg *d, QMenuBar *bar, const QString &data) {
    std::vector<QMenu *> path;
    std::vector<QStringList> recs;
    for (const QString &r : data.split(RS, Qt::SkipEmptyParts)) recs.push_back(r.split(FS));
    for (size_t i = 0; i < recs.size(); ++i) {
        const QStringList &r = recs[i];
        if (r.size() < 3) continue;
        const int depth = r[0].toInt(), id = r[1].toInt();
        const QString text = r[2], flags = " " + (r.size() > 3 ? r[3] : QString()) + " ";
        const bool popup = i + 1 < recs.size() && recs[i + 1][0].toInt() > depth;
        path.resize(depth);
        QWidget *owner = depth == 0 ? (QWidget *)bar : (QWidget *)path[depth - 1];
        if (!owner) continue;
        if (flags.contains(" SEPARATOR ")) {
            if (depth > 0) path[depth - 1]->addSeparator();
            continue;
        }
        if (popup) {
            QMenu *m = depth == 0 ? bar->addMenu(text) : path[depth - 1]->addMenu(text);
            path.push_back(m);
            continue;
        }
        QAction *a = depth == 0 ? bar->addAction(text) : path[depth - 1]->addAction(text);
        a->setEnabled(!flags.contains(" GRAYED ") && !flags.contains(" DISABLED "));
        if (flags.contains(" CHECKED ")) { a->setCheckable(true); a->setChecked(true); }
        const int key = d->key;
        QObject::connect(a, &QAction::triggered, [key, id] { fire(key, "CMD", QString::number(id), "0"); });
    }
}

/* A dialog with a sizing border (THICKFRAME): the client area reports WM_SIZE as RESIZE (width SEP height)
 * when connectResize asked, and SIZEMOVEENDED 250 ms after the last change, as the page does. */
/* A bitmap button's picture for its state: stretched over the button, drawn from the top left at
 * setBitmapPosition's offset (a sprite sheet moved under the button, as oowalker animates it), or centred. */
void bmpPaint(Ctl &c) {
    auto *b = qobject_cast<QPushButton *>(c.main);
    auto it = images.find(c.bmp);
    if (!b || it == images.end()) return;
    auto picture = [&](const QPixmap &src) {
        if (!c.bmpAt) return src;
        QPixmap out(b->size());
        out.fill(Qt::transparent);
        QPainter p(&out);
        p.drawPixmap(c.bmpX, c.bmpY, src);
        return out;
    };
    QIcon icon(picture(it->second.second));
    if (auto dis = images.find(c.bmpDis); dis != images.end()) icon.addPixmap(picture(dis->second.second), QIcon::Disabled);
    b->setIcon(icon);
    b->setIconSize(c.bmpStretch || c.bmpAt ? b->size() : it->second.second.size());
}

void raLayout(Dlg *d);

class SizeWatch : public QObject {
public:
    Dlg *d;
    QSize start;
    QTimer ended;
    SizeWatch(Dlg *dd, QSize s, QObject *parent) : QObject(parent), d(dd), start(s) {
        d->sizeWatched = true;
        ended.setSingleShot(true);
        ended.setInterval(250);
        QObject::connect(&ended, &QTimer::timeout, [this] {
            if (d->subs.count("0.SIZEMOVEENDED")) fire(d->key, "WM", "0", "SIZEMOVEENDED");
            if (d->ra && d->ra->ended) fire(d->key, "WM", "0", "RASIZEENDED");
        });
    }
    bool eventFilter(QObject *o, QEvent *e) override {
        if (e->type() != QEvent::Resize) return false;
        auto *c = static_cast<QWidget *>(o);
        if (d->ra) raLayout(d);                          // ResizingAdmin: the controls follow the dialog
        if (c->size() == start) return false;            // being shown at its own size is no change
        start = QSize();                                  // from now on, every change counts
        if (d->userSizing && d->subs.count("0.RESIZING")) {   // v0.20.0: the user sizes it: the whole window's l t r b, and the edge dragged
            const QRect f = d->win->frameGeometry();
            fire(d->key, "WM", "0", "RESIZING", QString("%1 %2 %3 %4").arg(f.left()).arg(f.top()).arg(f.left() + f.width()).arg(f.top() + f.height()) + FS + "BOTTOMRIGHT");
        }
        if (d->subs.count("0.RESIZE")) fire(d->key, "WM", "0", "RESIZE", QString::number(c->width()) + FS + QString::number(c->height()));
        if (d->userSizing && d->subs.count("0.POSCHANGED")) fire(d->key, "WM", "0", "POSCHANGED");
        ended.start();
        return false;
    }
};

RaBox raRect(QWidget *el) { const QRect g = el->geometry(); return {(double)g.left(), (double)g.top(), (double)g.left() + g.width(), (double)g.top() + g.height()}; }
RaEdge raEdge(const QJsonValue &v) { const QJsonArray a = v.toArray(); return {a[0].toString(), a[1].toString(), a[2].toInt()}; }
void raLimits(Dlg *d, const QJsonValue &min, const QJsonValue &max) {   // "initial": the size the dialog had; null: none
    QWidget *cl = d->client;
    QSize lo(60, 30), hi(QWIDGETSIZE_MAX, QWIDGETSIZE_MAX);
    if (min.isString() && min.toString() == "initial") lo = QSize((int)d->ra->orig.right, (int)d->ra->orig.bottom);
    else if (min.isArray()) lo = QSize(min.toArray()[0].toInt(), min.toArray()[1].toInt());
    if (max.isArray()) hi = QSize(max.toArray()[0].toInt(), max.toArray()[1].toInt());
    cl->setMinimumSize(lo);
    cl->setMaximumSize(hi);
}
QString raInit(Dlg *d, const QString &spec) {
    const QJsonObject o = QJsonDocument::fromJson(spec.toUtf8()).object();
    auto ra = std::make_shared<Ra>();
    const QJsonArray def = o["def"].toArray();
    for (int k = 0; k < 4; ++k) ra->def[k] = raEdge(def[k]);
    QWidget *cl = d->client;
    ra->orig = {0, 0, (double)cl->width(), (double)cl->height()};
    std::set<int> seen;
    auto add = [&](int id, const RaEdge *edges) {
        auto it = d->ctrls.find(id);
        if (it == d->ctrls.end() || seen.count(id) || it->second.el->parentWidget() != cl) return;
        seen.insert(id);
        RaItem item;
        item.id = id; item.el = it->second.el;
        for (int k = 0; k < 4; ++k) item.edges[k] = edges[k];
        item.orig = item.cur = raRect(item.el);
        ra->items.push_back(item);
    };
    for (const QJsonValue &row : o["ctrls"].toArray()) {
        const QJsonArray r = row.toArray();
        RaEdge e[4];
        for (int k = 0; k < 4; ++k) e[k] = raEdge(r[k + 1]);
        add(r[0].toInt(), e);
    }
    for (int id : d->order) if (!d->ctrls[id].parentCtl) add(id, ra->def);
    ra->ended = o["ended"].toInt() != 0;
    d->ra = ra;
    raLimits(d, o["min"], o["max"]);
    if (!d->sizeWatched) cl->installEventFilter(new SizeWatch(d, cl->size(), cl));   // a dialog with no sizing border becomes sizable
    return "1";
}
void raPages(Dlg *d);
void raLayout(Dlg *d) {
    Ra &ra = *d->ra;
    const RaBox now = {0, 0, (double)d->client->width(), (double)d->client->height()};
    auto rects = [&](int id) -> std::pair<RaBox, RaBox> {
        if (id) for (auto &it : ra.items) if (it.id == id) return {it.orig, it.cur};
        return {ra.orig, now};
    };
    auto coord = [](const QString &edge, const RaBox &r) {
        if (edge == "LEFT") return r.left;
        if (edge == "TOP") return r.top;
        if (edge == "RIGHT") return r.right;
        if (edge == "BOTTOM") return r.bottom;
        if (edge == "XCENTER") return (r.left + r.right) / 2;
        return (r.top + r.bottom) / 2;                    // YCENTER
    };
    auto side = [](const RaBox &r, int k) { return k == 0 ? r.left : k == 1 ? r.top : k == 2 ? r.right : r.bottom; };
    auto span = [](int k, const RaBox &r) { return k == 0 || k == 2 ? r.right - r.left : r.bottom - r.top; };
    for (auto &it : ra.items) {
        it.cur = RaBox();
        double v[4];
        for (int k = 0; k < 4; ++k) {
            const RaEdge &e = it.edges[k];
            const auto [pi, pc] = rects(e.to);
            double x;
            if (e.type == "S") x = side(it.orig, k) - coord(e.edge, pi) + coord(e.edge, pc);
            else if (e.type == "ML") x = it.cur.left + (it.orig.right - it.orig.left);
            else if (e.type == "MT") x = it.cur.top + (it.orig.bottom - it.orig.top);
            else {                                        // proportional: to the same edge of the window pinned to
                const double was = span(k, pi) ? span(k, pi) : 1;
                x = side(pc, k) + (side(it.orig, k) - side(pi, k)) * (span(k, pc) / was);
            }
            v[k] = std::trunc(x);
            if (k == 0) it.cur.left = v[0];
            if (k == 1) it.cur.top = v[1];
            if (k == 2) it.cur.right = v[2];
            if (k == 3) it.cur.bottom = v[3];
        }
        it.el->setGeometry((int)v[0], (int)v[1], std::max(0, (int)(v[2] - v[0])), std::max(0, (int)(v[3] - v[1])));
    }
    raPages(d);
}
/* pagedTab (v0.19.0): op(key, tabId, "ra.page", childKey) names an embedded dialog as a page of that tab
 * control.  After each layout every page takes the tab's display area, 2 pixels in (handleChildDialogs of
 * oodResizableDialog.cpp); a page with a ResizingAdmin definition of its own is laid out by its size change. */
void raPages(Dlg *d) {
    for (auto &kv : d->ctrls) {
        auto t = kv.second.tab;
        if (!t || t->raPages.empty()) continue;
        if (auto *tb = dynamic_cast<TabBox *>(t->box)) tb->lay();   // the strip and frame first, at the tab's new size
        const QRect g = t->box->geometry();
        const int strip = t->bar->sizeHint().height();
        const QRect area(g.left() + 2, g.top() + strip + 2, std::max(0, g.width() - 4), std::max(0, g.height() - strip - 4));
        for (int k : t->raPages) {
            if (!dialogs.count(k)) continue;
            Dlg *page = dialogs[k];
            page->client->setFixedSize(area.size());
            page->win->adjustSize();
            page->win->move(area.topLeft());
        }
    }
}

/* The client area of a control, as Windows has it: inside its frame (a list-view's includes its header). */
QPoint clientOrigin(QWidget *el) {
    int f = 0;
    if (auto *fr = qobject_cast<QFrame *>(el)) f = fr->frameWidth();
    return el->pos() + QPoint(f, f);
}

/* isGrandChild(): RETURN, ESCAPE and (when asked) TAB, and losing the focus, go to the dialog as GC events
 * rather than to the default button or Cancel; the program ends the in-place edit with them. */
class GrandChild : public QObject {
public:
    Dlg *d; int id; bool tab;
    GrandChild(Dlg *dd, int i, bool t, QObject *parent) : QObject(parent), d(dd), id(i), tab(t) {}
    bool eventFilter(QObject *o, QEvent *e) override {
        if (e->type() == QEvent::KeyPress || e->type() == QEvent::ShortcutOverride) {
            const int k = static_cast<QKeyEvent *>(e)->key();
            const QString key = k == Qt::Key_Return || k == Qt::Key_Enter ? "enter" : k == Qt::Key_Escape ? "escape" : k == Qt::Key_Tab ? "tab" : "";
            if (key.isEmpty()) return false;
            e->accept();
            if (e->type() == QEvent::KeyPress && (key != "tab" || tab)) fire(d->key, "GC", QString::number(id), key);
            return true;                                   // not the dialog's default button, not its Cancel
        }
        if (e->type() == QEvent::FocusOut) {
            auto *w = static_cast<QWidget *>(o);
            if (w->isVisible()) fire(d->key, "GC", QString::number(id), "killfocus");
        }
        return false;
    }
};

/* LB_SETTABSTOPS: a list box shows each tab filled out to the next stop; its items keep their own text. */
class TabStopDelegate : public QStyledItemDelegate {
public:
    QList<int> stops;
    using QStyledItemDelegate::QStyledItemDelegate;
    static int nextStop(const QList<int> &stops, int at) {
        for (int s : stops) if (s > at) return s;
        const int last = stops.isEmpty() ? 32 : stops.last();
        const int step = stops.size() > 1 ? last - stops[stops.size() - 2] : last;
        int s = last;
        while (s <= at) s += std::max(8, step);
        return s;
    }
    void paint(QPainter *p, const QStyleOptionViewItem &opt, const QModelIndex &ix) const override {
        const QString text = ix.data().toString();
        if (!text.contains('\t')) { QStyledItemDelegate::paint(p, opt, ix); return; }
        QStyleOptionViewItem o(opt);
        initStyleOption(&o, ix);
        o.text.clear();
        o.widget->style()->drawControl(QStyle::CE_ItemViewItem, &o, p, o.widget);   // background and selection
        const QFontMetrics fm(o.font);
        const int left = o.rect.left() + 3;
        int x = 0;
        p->save();
        p->setPen(o.palette.color(o.state & QStyle::State_Selected ? QPalette::HighlightedText : QPalette::Text));
        const QStringList parts = text.split('\t');
        for (int k = 0; k < parts.size(); ++k) {
            p->drawText(QPoint(left + x, o.rect.top() + (o.rect.height() + fm.ascent() - fm.descent()) / 2), parts[k]);
            x += fm.horizontalAdvance(parts[k]);
            if (k < parts.size() - 1) x = nextStop(stops, x);
        }
        p->restore();
    }
};

/*---- the mouse (oodWeb's Mouse class): as the page, Windows mouse messages for a dialog (id 0) or a control ----
 * An event goes to Rexx as MOUSE id NAME "state x y delta": state is getMouseArgs()'s words joined with commas
 * (None when nothing is down), x y are in the host's client area (the screen's for MOUSEWHEEL), delta the
 * wheel's +-120.  An event over a control reaches every connected host it is inside, as the page's do; while
 * a window has captured the mouse, moves and button releases anywhere are its own. */
struct MouseHost { Dlg *d; int id; };
std::map<QWidget *, MouseHost> mouseHosts;
struct { Dlg *d = nullptr; int id = 0; QWidget *host = nullptr; } mouseCapture;
QString cursorName;                                    // the page's body cursor: a CSS name or an image key
QWidget *mouseHostOf(Dlg *d, int id) {
    if (!id) return d->client;
    auto it = d->ctrls.find(id);
    return it == d->ctrls.end() ? nullptr : it->second.el;
}
QString mouseState(Qt::MouseButtons b, Qt::KeyboardModifiers m) {
    QStringList w;
    if (m & Qt::ControlModifier) w << "Control";
    if (b & Qt::LeftButton) w << "lButton";
    if (b & Qt::MiddleButton) w << "mButton";
    if (b & Qt::RightButton) w << "rButton";
    if (m & Qt::ShiftModifier) w << "Shift";
    return w.isEmpty() ? "None" : w.join(',');
}
class MouseHub : public QObject {
public:
    using QObject::QObject;
    std::map<QWidget *, qint64> lastMove;
    std::map<QWidget *, std::pair<QString, QPointF>> pendingMove;   // a move held back by the 30 ms rule
    std::map<QWidget *, QTimer *> moveTimer;
    std::map<QWidget *, QTimer *> hover;
    quint64 lastStamp = 0; int lastType = 0; QPointF lastGlobal;
    QPointF lastPointerAt; bool havePointer = false;   // v0.27.0: where the last mouse event that went through was
    QElapsedTimer lastPress; QPointF lastPressAt; Qt::MouseButton lastPressButton = Qt::NoButton; bool swallowDbl = false;   // v0.25.0: Windows' double click
    static QString button(Qt::MouseButton b) { return b == Qt::RightButton ? "R" : b == Qt::MiddleButton ? "M" : "L"; }
    bool deliver(QWidget *host, const QString &name, const QString &state, QPointF global, int delta) {
        auto h = mouseHosts.find(host);
        if (h == mouseHosts.end()) return false;
        MouseHost mh = h->second;
        if (!dialogs.count(mh.d->key) || !mh.d->mouseSubs.count(QString::number(mh.id) + "." + name)) return false;
        if (name == "MOUSEMOVE") {                         // at most one move in 30 ms, as the page; the last one is never lost
            const qint64 now = QDateTime::currentMSecsSinceEpoch();
            if (now - lastMove[host] < 30) {
                pendingMove[host] = {state, global};
                if (!moveTimer.count(host)) {
                    QTimer *tm = new QTimer(host); tm->setSingleShot(true);
                    QObject::connect(tm, &QTimer::timeout, [this, host] {
                        auto p = pendingMove.find(host);
                        if (p == pendingMove.end()) return;
                        const auto [st, g] = p->second;
                        pendingMove.erase(p);
                        lastMove[host] = 0;
                        deliver(host, "MOUSEMOVE", st, g, 0);
                    });
                    moveTimer[host] = tm;
                }
                if (!moveTimer[host]->isActive()) moveTimer[host]->start(int(30 - (now - lastMove[host])));
                return true;
            }
            lastMove[host] = now;
            pendingMove.erase(host);
        }
        const QPoint p = name == "MOUSEWHEEL" ? global.toPoint() : host->mapFromGlobal(global.toPoint());
        fire(mh.d->key, "MOUSE", QString::number(mh.id), name, state + " " + QString::number(p.x()) + " " + QString::number(p.y()) + " " + QString::number(delta));
        return true;
    }
    bool eventFilter(QObject *o, QEvent *e) override {
        const int t = e->type();
        auto *w = qobject_cast<QWidget *>(o);
        if (!w || mouseHosts.empty()) return false;
        if (t == QEvent::Leave || t == QEvent::Enter) {   // not propagated: only a host itself
            if (!mouseHosts.count(w)) return false;
            if (t == QEvent::Leave) {
                if (hover.count(w)) hover[w]->stop();
                deliver(w, "MOUSELEAVE", mouseState(QApplication::mouseButtons(), QApplication::keyboardModifiers()), QCursor::pos(), 0);
            } else {
                QTimer *&tm = hover[w];
                if (!tm) {
                    tm = new QTimer(w); tm->setSingleShot(true); tm->setInterval(400);
                    QObject::connect(tm, &QTimer::timeout, [this, w] { deliver(w, "MOUSEHOVER", mouseState(QApplication::mouseButtons(), QApplication::keyboardModifiers()), QCursor::pos(), 0); });
                }
                tm->start();
            }
            return false;
        }
        QString name; QPointF global; QString state; int delta = 0;
        quint64 stamp = 0;
        if (t == QEvent::MouseButtonPress || t == QEvent::MouseButtonRelease || t == QEvent::MouseButtonDblClick || t == QEvent::MouseMove) {
            auto *me = static_cast<QMouseEvent *>(e);
            global = me->globalPosition(); stamp = me->timestamp();
            state = mouseState(me->buttons() | playerButtons, me->modifiers());   // (the player's: moving the pointer makes Qt send a move of its own, with no button)
            name = t == QEvent::MouseMove ? "MOUSEMOVE" : button(me->button()) + (t == QEvent::MouseButtonPress ? "BUTTONDOWN" : t == QEvent::MouseButtonRelease ? "BUTTONUP" : "BUTTONDBLCLK");
        } else if (t == QEvent::Wheel) {
            auto *we = static_cast<QWheelEvent *>(e);
            global = we->globalPosition(); stamp = we->timestamp();
            state = mouseState(we->buttons(), we->modifiers());
            name = "MOUSEWHEEL"; delta = we->angleDelta().y() > 0 ? 120 : -120;
        } else return false;
        // Qt passes an event a child ignores on to its parent: the same event, seen once
        if (stamp == lastStamp && t == lastType && global == lastGlobal) return false;
        lastStamp = stamp; lastType = t; lastGlobal = global;
        /* v0.27.0: a move that does not move is not sent.  Qt sends a synthetic MouseMove (no buttons) to the widget under a
           still pointer when widgets under it are shown or hidden; neither the page nor X gives one.  The native designer's
           canvas (ns01_shell), mid-click, took it as a drag of no distance and snapped the control it had just selected:
           "move btnOk" in place of "selected btnOk". */
        if (t == QEvent::MouseMove && havePointer && global == lastPointerAt) return false;
        havePointer = true; lastPointerAt = global;
        /* v0.25.0: as Windows, the second press of a double click is xBUTTONDBLCLK in place of xBUTTONDOWN (DOWN UP DBLCLK UP).
           Qt sends the press and then its own double-click event, so DOWN UP DOWN DBLCLK UP went to the program, and a program
           that changes what is under the pointer on DBLCLK took the second press and release as a new click there (OodFlowChart's
           fc06: a trigger opened, then the release clicked the node that took its place).  The press is judged by Qt's own
           interval and distance; Qt's double-click event that follows it is then not sent again. */
        if (t == QEvent::MouseButtonDblClick) {
            if (swallowDbl) { swallowDbl = false; return false; }
        } else if (t == QEvent::MouseButtonPress) {
            const Qt::MouseButton b = static_cast<QMouseEvent *>(e)->button();
            const bool second = lastPress.isValid() && lastPressButton == b && lastPress.elapsed() < QApplication::doubleClickInterval()
                && (global - lastPressAt).manhattanLength() <= QApplication::styleHints()->mouseDoubleClickDistance();
            if (second) { name = button(b) + "BUTTONDBLCLK"; swallowDbl = true; lastPress.invalidate(); }
            else { swallowDbl = false; lastPress.start(); lastPressAt = global; lastPressButton = b; }
        }
        QWidget *under = w;
        if (t == QEvent::MouseMove || t == QEvent::MouseButtonRelease) {   // the page's pointer: the element under it, not Qt's grab
            if (QWidget *at = QApplication::widgetAt(global.toPoint())) under = at;
        }
        if (mouseCapture.host && name != "MOUSEWHEEL") {   // captured: the capturing window's alone
            if (!dialogs.count(mouseCapture.d->key)) { mouseCapture = {}; }
            else { deliver(mouseCapture.host, name, state, global, delta); return false; }
        }
        bool took = false;
        for (QWidget *x = under; x; x = x->isWindow() ? nullptr : x->parentWidget()) took = deliver(x, name, state, global, delta) || took;
        return name == "MOUSEWHEEL" && took;               // a connected MOUSEWHEEL takes the wheel, as the page's preventDefault
    }
};

QCursor cursorFor(const QString &n) {                  // a CSS cursor name, or the key of a .cur/.ico image Rexx sent
    auto it = images.find(n);
    if (it != images.end() && !it->second.second.isNull()) return QCursor(it->second.second);
    static const std::map<QString, Qt::CursorShape> css = {
        {"default", Qt::ArrowCursor}, {"auto", Qt::ArrowCursor}, {"", Qt::ArrowCursor}, {"not-allowed", Qt::ForbiddenCursor},
        {"no-drop", Qt::ForbiddenCursor}, {"crosshair", Qt::CrossCursor}, {"wait", Qt::WaitCursor}, {"progress", Qt::BusyCursor},
        {"pointer", Qt::PointingHandCursor}, {"text", Qt::IBeamCursor}, {"move", Qt::SizeAllCursor}, {"help", Qt::WhatsThisCursor},
        {"ns-resize", Qt::SizeVerCursor}, {"ew-resize", Qt::SizeHorCursor}, {"nesw-resize", Qt::SizeBDiagCursor},
        {"nwse-resize", Qt::SizeFDiagCursor}, {"col-resize", Qt::SplitHCursor}, {"row-resize", Qt::SplitVCursor},
        {"grab", Qt::OpenHandCursor}, {"grabbing", Qt::ClosedHandCursor}, {"none", Qt::BlankCursor}};
    auto s = css.find(n);
    return QCursor(s == css.end() ? Qt::ArrowCursor : s->second);
}

QString mouseOp(Dlg *d, int id, const QString &verb, const QString &a) {
    QWidget *host = mouseHostOf(d, id);
    auto who = [](Dlg *x, int i) { return x ? QString::number(x->key) + " " + QString::number(i) : QString(); };
    if (verb == "capture") { const QString old = who(mouseCapture.d, mouseCapture.id); mouseCapture = {d, id, host}; return old; }
    if (verb == "release") { const QString old = who(mouseCapture.d, mouseCapture.id); mouseCapture = {}; return old; }
    if (verb == "getCapture") return who(mouseCapture.d, mouseCapture.id);
    if (verb == "state") {                                  // where the pointer is and which buttons are down (1 left, 2 right, 4 middle)
        const QPoint p = QCursor::pos();
        const Qt::MouseButtons b = QApplication::mouseButtons() | playerButtons;
        const int bits = (b & Qt::LeftButton ? 1 : 0) | (b & Qt::RightButton ? 2 : 0) | (b & Qt::MiddleButton ? 4 : 0);
        return QString::number(p.x()) + " " + QString::number(p.y()) + " " + QString::number(bits);
    }
    if (verb == "cursor") {
        const QString old = cursorName;
        cursorName = a;
        const QCursor cur = cursorFor(a);
        for (auto &kv : dialogs) kv.second->win->setCursor(cur);
        return old;
    }
    return "";
}

/*---- GDI: a device context is a transparent layer over the client area or one control ----
 * As oodialog-web.js's canvas: Rexx (oodWeb.cls) keeps the DC's state, every call brings what it needs.
 * values: the call's numbers and text; style: stroke, width, dash, fill, font, textColour, bkMode (O|T),
 * bkColour, align words.  The layer takes no mouse events, so the control under it still works. */
/* One paint, one step (v0.24.0; the page's v0.39.0).  Every call draws on img, the back buffer; the layer shows front.
 * oodWeb calls gdiShow when a paint is done (at freeDC, after each event, at a sleep): every layer drawn on since
 * shows what was drawn, in one step, so an erase is never seen before what is drawn over it.  A paint that goes on
 * longer than 250 ms is shown then, so it is seen to progress.  Reads (getPixel, flood, scroll) read img.  Until
 * oodWeb has called gdiShow once (an oodWeb before v0.39.0 never does), each call is shown as it comes, as before. */
class GdiLayer;
struct { QPointer<QWidget> target; QPoint at; std::set<QString> seen; } gdiWatch;   // the player's watchpixel (v0.24.0): what was shown there
bool gdiBuffered = false;
std::set<GdiLayer *> gdiPending;
int gdiShowAll();
class GdiLayer : public QWidget {
public:
    QImage img, front;
    using QWidget::QWidget;
    ~GdiLayer() override { gdiPending.erase(this); }
    void fit(const QSize &s) {
        if (img.size() == s) return;
        auto grown = [&s](const QImage &old) {
            QImage n(s.expandedTo(QSize(1, 1)), QImage::Format_ARGB32_Premultiplied);
            n.fill(Qt::transparent);
            if (!old.isNull()) { QPainter p(&n); p.drawImage(0, 0, old); }
            return n;
        };
        img = grown(img);
        if (!front.isNull()) front = grown(front);
    }
    void drawn() {                                        // the back buffer has changed
        if (!gdiBuffered) { update(); return; }
        if (front.isNull()) { front = QImage(img.size(), QImage::Format_ARGB32_Premultiplied); front.fill(Qt::transparent); }
        const bool first = gdiPending.empty();
        gdiPending.insert(this);
        if (first) QTimer::singleShot(250, qApp, [] { gdiShowAll(); });   // (a long paint is seen to progress)
    }
    void show1() { front = img.copy(); update(); }
    const QImage &shownImage() const { return gdiBuffered && !front.isNull() ? front : img; }
protected:
    void paintEvent(QPaintEvent *) override {
        const QImage &shown = gdiBuffered && !front.isNull() ? front : img;
        QPainter p(this); p.drawImage(0, 0, shown);
        if (gdiWatch.target && parentWidget() && gdiWatch.target->isVisible()
            && gdiWatch.target->mapTo(window(), QPoint(0, 0)) == mapTo(window(), QPoint(0, 0)) && shown.valid(gdiWatch.at)) {
            const QColor c = shown.pixelColor(gdiWatch.at);   // (as the page's t47 reads its canvas at every animation frame)
            if (c.alpha()) gdiWatch.seen.insert(QString("%1,%2,%3").arg(c.red()).arg(c.green()).arg(c.blue()));
        }
    }
};
int gdiShowAll() {
    const int n = (int)gdiPending.size();
    for (GdiLayer *g : gdiPending) g->show1();
    gdiPending.clear();
    return n;
}

/* v0.48.0: a drawing goes with its control.  The layer lies over the client area, not in the control, so hiding the control
 * left the picture standing over whatever came in its place (found by the Designer chat, REQ-00018917).  Shown again in
 * another size, the control is asked to draw itself, as Windows does. */
class GdiFollow : public QObject {
public:
    QPointer<GdiLayer> layer; int key, id;
    GdiFollow(QWidget *el, GdiLayer *g, int k, int i) : QObject(el), layer(g), key(k), id(i) { el->installEventFilter(this); }
    bool eventFilter(QObject *o, QEvent *e) override {
        if (!layer || e->spontaneous()) return false;      // (spontaneous: the whole window was minimised)
        if (e->type() == QEvent::Hide) layer->hide();
        else if (e->type() == QEvent::Show) {
            auto *el = static_cast<QWidget *>(o);
            const bool other = el->size() != layer->size();
            layer->setGeometry(QRect(el->mapTo(layer->parentWidget(), QPoint(0, 0)), el->size()));
            layer->fit(el->size()); layer->show(); layer->raise();
            if (other) QTimer::singleShot(0, this, [this] { if (dialogs.count(key)) fire(key, "DRAW", QString::number(id), "SIZE"); });
        }
        return false;
    }
};

GdiLayer *gdiLayer(Dlg *d, Ctl *c) {
    const int id = c ? c->id : 0;
    GdiLayer *g = static_cast<GdiLayer *>(d->gdi.count(id) ? d->gdi[id] : nullptr);
    if (!g) {
        g = new GdiLayer(d->client);
        g->setObjectName("ood-gdi");
        g->setAttribute(Qt::WA_TransparentForMouseEvents);
        g->setAttribute(Qt::WA_NoSystemBackground);
        d->gdi[id] = g;
        if (c) new GdiFollow(c->el, g, d->key, id);
        if (!c || c->el->isVisibleTo(d->client)) g->show();
    }
    const QRect r = c ? QRect(c->el->mapTo(d->client, QPoint(0, 0)), c->el->size()) : d->client->rect();
    g->setGeometry(r);
    g->fit(r.size());
    g->raise();
    return g;
}

QFont gdiFont(const QString &css, const QFont &dflt) {     // [italic] [bold] Npt "Name", sans-serif
    if (css.isEmpty()) return dflt;
    static const QRegularExpression re(R"re(^((?:italic|bold|\s)*)\s*([\d.]+)pt\s+"([^"]*)")re");
    const auto m = re.match(css);
    if (!m.hasMatch()) return dflt;
    QFont f(m.captured(3));
    f.setPixelSize(std::max(1, qRound(m.captured(2).toDouble() * 96 / 72)));
    f.setStyleStrategy(QFont::PreferNoShaping);           // (v0.23.0) no ligatures, as GDI
    f.setItalic(m.captured(1).contains("italic"));
    f.setBold(m.captured(1).contains("bold"));
    return f;
}

/* An owner-drawn control sized again (v0.23.0): on Windows the control is invalidated and WM_DRAWITEM follows,
 * from the message loop.  Here the renderer sends DRAW key id SIZE after the turn of the loop in which the size
 * changed (a splitter dragged gives one per turn, not one per pixel), and oodWeb asks the control's draw method. */
/* v0.25.0: arrow keys on an owner-drawn push button stay with it.  A QPushButton in a dialog takes an arrow key as a
   move of the focus to the next button; the page's button keeps the focus, and a program that draws the control
   itself takes its keys by connectKeyPress (OodFlowChart's fc05: Down selects the node below; here the focus went
   to Close, and the program, asking getFocus, found the chart had none).  The dialog's KEY event has already gone
   out (the application's filter runs first). */
class OwnerKeys : public QObject {
public:
    using QObject::QObject;
    bool eventFilter(QObject *, QEvent *e) override {
        if (e->type() != QEvent::KeyPress) return false;
        const int k = static_cast<QKeyEvent *>(e)->key();
        return k == Qt::Key_Up || k == Qt::Key_Down || k == Qt::Key_Left || k == Qt::Key_Right;
    }
};

class DrawOnSize : public QObject {
public:
    int key, id; bool pending = false;
    DrawOnSize(QWidget *w, int k, int i) : QObject(w), key(k), id(i) { w->installEventFilter(this); }
    bool eventFilter(QObject *o, QEvent *e) override {
        if (e->type() != QEvent::Resize || pending) return false;
        auto *re = static_cast<QResizeEvent *>(e);
        if (!re->oldSize().isValid() || re->oldSize() == re->size() || !static_cast<QWidget *>(o)->isVisible()) return false;
        pending = true;
        QTimer::singleShot(0, this, [this] { pending = false; if (dialogs.count(key)) fire(key, "DRAW", QString::number(id), "SIZE"); });
        return false;
    }
};

QString gdi(Dlg *d, Ctl *c, const QString &verb, const QStringList &v, const QStringList &st) {
    if (verb == "ownerDraw") {                            // the program draws it: no text of its own
        if (c) { QPalette p = c->main->palette(); for (auto r : {QPalette::ButtonText, QPalette::WindowText, QPalette::Text}) p.setColor(r, Qt::transparent); c->main->setPalette(p); }
        if (c && !c->main->property("oodDrawWatch").toBool()) {   // v0.23.0: a change of size asks the program to draw it again, as Windows'
            c->main->setProperty("oodDrawWatch", true);           // CS_HREDRAW | CS_VREDRAW: DRAW key id SIZE, once for the sizes of one turn of the loop
            new DrawOnSize(c->main, d->key, c->id);
            if (qobject_cast<QPushButton *>(c->main)) c->main->installEventFilter(new OwnerKeys(c->main));
        }
        return "1";
    }
    GdiLayer *layer = gdiLayer(d, c);
    QImage &img = layer->img;
    auto n = [&](int i) { return v.value(i).toDouble(); };
    const QString stroke = st.value(0), dash = st.value(2), fill = st.value(3), font = st.value(4),
                  textColor = st.value(5), bkMode = st.value(6), bkColor = st.value(7), align = st.value(8);
    const int lw = std::max(1, st.value(1).toInt());
    auto pen = [&]() {
        QPen p(cssColor(stroke.isEmpty() ? "#000000" : stroke), lw, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin);
        if (dash == "DASH") p.setStyle(Qt::DashLine); else if (dash == "DOT") p.setStyle(Qt::DotLine);
        else if (dash == "DASHDOT") p.setStyle(Qt::DashDotLine); else if (dash == "DASHDOTDOT") p.setStyle(Qt::DashDotDotLine);
        else if (dash == "NULL") p.setStyle(Qt::NoPen);
        return p;
    };
    auto brush = [&]() -> QBrush {
        if (fill.isEmpty()) return Qt::NoBrush;
        if (fill.startsWith("hatch:")) {
            const QString kind = fill.section(':', 1, 1);
            const Qt::BrushStyle s = kind == "HORIZONTAL" ? Qt::HorPattern : kind == "VERTICAL" ? Qt::VerPattern : kind == "CROSS" ? Qt::CrossPattern
                                   : kind == "UPDIAGONAL" ? Qt::BDiagPattern : kind == "DOWNDIAGONAL" ? Qt::FDiagPattern : Qt::DiagCrossPattern;
            return QBrush(cssColor(fill.section(':', 2)), s);
        }
        return QBrush(cssColor(fill));
    };
    auto done = [&](const QString &r) { layer->drawn(); return r; };
    const QRectF box(std::min(n(0), n(2)), std::min(n(1), n(3)), std::abs(n(2) - n(0)), std::abs(n(3) - n(1)));
    if (verb == "size") return QString::number(img.width()) + " " + QString::number(img.height());
    if (verb == "getPixel") {
        const int x = n(0), y = n(1);
        if (x < 0 || y < 0 || x >= img.width() || y >= img.height()) return "-1";
        const QColor px = img.pixelColor(x, y);
        return px.alpha() == 0 ? "-1" : QString::number(px.red() + px.green() * 256 + px.blue() * 65536);
    }
    if (verb == "flood") {                                // FloodFill(): from x, y out to the border colour
        const int x0 = qRound(n(0)), y0 = qRound(n(1)), W = img.width(), H = img.height();
        if (x0 < 0 || y0 < 0 || x0 >= W || y0 >= H || fill.isEmpty()) return "0";
        const QColor bc(v.value(2)), fc(fill.startsWith("hatch:") ? fill.section(':', 2) : fill);
        auto near = [&](QRgb p, const QColor &k) { return qAlpha(p) > 40 && std::abs(qRed(p) - k.red()) + std::abs(qGreen(p) - k.green()) + std::abs(qBlue(p) - k.blue()) < 150; };
        std::vector<uint8_t> seen(W * H, 0);
        std::vector<int> stack{x0 + y0 * W};
        img = img.convertToFormat(QImage::Format_ARGB32);
        while (!stack.empty()) {
            const int p = stack.back(); stack.pop_back();
            if (seen[p]) continue;
            seen[p] = 1;
            const int x = p % W, y = p / W;
            if (near(img.pixel(x, y), bc)) continue;     // the border stops the fill
            img.setPixel(x, y, fc.rgb());
            if (x > 0) stack.push_back(p - 1);
            if (x < W - 1) stack.push_back(p + 1);
            if (y > 0) stack.push_back(p - W);
            if (y < H - 1) stack.push_back(p + W);
        }
        img = img.convertToFormat(QImage::Format_ARGB32_Premultiplied);
        return done("1");
    }
    QPainter p(&img);
    p.setRenderHint(QPainter::Antialiasing, false);
    const double o = (lw % 2) ? 0.5 : 0;                  // odd widths on the pixel grid
    if (verb == "line") {
        if (dash == "NULL") return "1";
        p.setRenderHint(QPainter::Antialiasing, true);
        p.setPen(pen()); p.drawLine(QPointF(n(0) + o, n(1) + o), QPointF(n(2) + o, n(3) + o));
        return done("1");
    }
    if (verb == "rect") {
        if (v.value(4) == "1" && !fill.isEmpty()) p.fillRect(box, brush());
        if (dash != "NULL") { p.setPen(pen()); p.setBrush(Qt::NoBrush); p.drawRect(box.translated(o, o)); }
        return done("1");
    }
    if (verb == "arc") {                                  // Arc() and Pie(): counter-clockwise from the start radial to the end radial
        const double cx = box.center().x(), cy = box.center().y(), rx = box.width() / 2, ry = box.height() / 2;
        if (rx <= 0 || ry <= 0) return "0";
        const bool whole = n(4) == n(6) && n(5) == n(7), pie = v.value(8) == "1";
        auto ang = [&](double x, double y) { return std::atan2((y - cy) / ry, (x - cx) / rx) * 180 / M_PI; };   // clockwise on screen
        double start = whole ? 0 : -ang(n(4), n(5)), end = whole ? 360 : -ang(n(6), n(7));                      // Qt: counter-clockwise
        double span = end - start;
        const bool ccw = whole || v.value(9) != "CLOCKWISE";
        if (!whole) { if (ccw) { while (span <= 0) span += 360; } else { while (span >= 0) span -= 360; } }
        p.setRenderHint(QPainter::Antialiasing, true);
        QPainterPath path;
        if (whole) path.addEllipse(box);
        else if (pie) { path.moveTo(cx, cy); path.arcTo(box, start, span); path.closeSubpath(); }
        else { path.arcMoveTo(box, start); path.arcTo(box, start, span); }
        if (pie && !fill.isEmpty()) p.fillPath(path, brush());
        if (dash != "NULL") p.strokePath(path, pen());
        return done("1");
    }
    if (verb == "angleArc") {                             // x, y, radius, start and sweep in degrees, counter-clockwise; fromX fromY
        const double r = std::max(0.0, n(2));
        const QRectF b(n(0) - r, n(1) - r, 2 * r, 2 * r);
        QPainterPath path;
        if (!v.value(5).isEmpty()) { path.moveTo(n(5), n(6)); QPainterPath t; t.arcMoveTo(b, n(3)); path.lineTo(t.currentPosition()); }
        else path.arcMoveTo(b, n(3));
        path.arcTo(b, n(3), n(4));
        p.setRenderHint(QPainter::Antialiasing, true);
        p.strokePath(path, pen());
        const double a2 = -(n(3) + n(4)) * M_PI / 180;
        layer->drawn();
        return QString::number(qRound(n(0) + r * std::cos(a2))) + " " + QString::number(qRound(n(1) + r * std::sin(a2)));
    }
    if (verb == "image") {                                // BitBlt(): key, x, y, xSource, ySource, width, height (0: all of it)
        auto it = images.find(v.value(0));
        if (it == images.end()) return "0";
        const QPixmap &src = it->second.second;
        const int w = n(5) ? (int)n(5) : src.width(), h = n(6) ? (int)n(6) : src.height();
        const int sw = std::min(w, src.width() - (int)n(3)), sh = std::min(h, src.height() - (int)n(4));
        if (sw > 0 && sh > 0) p.drawPixmap(QPointF(n(1), n(2)), src, QRectF(n(3), n(4), sw, sh));
        return done("1");
    }
    if (verb == "scroll") {                               // ScrollWindow(): what is drawn moves by dx, dy; then the part that moves
        const int dx = qRound(n(0)), dy = qRound(n(1));
        const bool all = v.value(2).isEmpty();
        const int l = all ? 0 : std::max(0, (int)n(2)), t = all ? 0 : std::max(0, (int)n(3));
        const int r = all ? img.width() : std::min(img.width(), (int)n(4)), b = all ? img.height() : std::min(img.height(), (int)n(5));
        const QRect part(l, t, r - l, b - t);
        if (part.width() <= 0 || part.height() <= 0) return "1";
        const QImage moving = img.copy(part);
        p.setCompositionMode(QPainter::CompositionMode_Source);
        p.fillRect(part, Qt::transparent);
        p.setClipRect(part);                              // what leaves the part is cut off
        p.drawImage(l + dx, t + dy, moving);
        return done("1");
    }
    if (verb == "pixel") { img.setPixelColor(qRound(n(0)), qRound(n(1)), cssColor(v.value(2))); return done("1"); }
    if (verb == "fillRect") { if (!fill.isEmpty()) p.fillRect(box, brush()); return done("1"); }
    if (verb == "clear") {
        p.setCompositionMode(QPainter::CompositionMode_Clear);
        if (v.value(0).isEmpty()) p.fillRect(img.rect(), Qt::transparent); else p.fillRect(box, Qt::transparent);
        return done("1");
    }
    const QFont f = gdiFont(font, d->win->font());
    const QFontMetrics fm(f);
    if (verb == "extent") return QString::number(fm.horizontalAdvance(v.value(0))) + " " + QString::number(fm.ascent() + fm.descent());
    if (verb == "text") {
        p.setFont(f);
        p.setRenderHint(QPainter::TextAntialiasing, true);
        const QString words = " " + align + " ";
        const int lh = fm.ascent() + fm.descent();
        const QStringList lines = v.value(2).split('\n');
        for (int i = 0; i < lines.size(); ++i) {
            const QString t = lines[i];
            const int w = fm.horizontalAdvance(t);
            const double x0 = words.contains(" CENTER ") ? n(0) - w / 2.0 : words.contains(" RIGHT ") ? n(0) - w : n(0);
            const double y = n(1) + i * lh;
            const double top = words.contains(" BASELINE ") ? y - fm.ascent() : words.contains(" BOTTOM ") ? y - lh : y;
            if (bkMode == "O") p.fillRect(QRectF(x0, top, w, lh), cssColor(bkColor.isEmpty() ? "#ffffff" : bkColor));
            p.setPen(cssColor(textColor.isEmpty() ? "#000000" : textColor));
            p.drawText(QPointF(x0, top + fm.ascent()), t);
        }
        return done("1");
    }
    return "";
}

/*---- the renderer messages ----*/
/*---- handing a file to the user: the standby printer (oodialog-wasm v0.20.0) ----
 * deliver(name, mime, hex, title): the bytes of a file, as hex.  On Linux the file is written to a folder of
 * its own (OODQT_DELIVER, or the temporary folder's oodqt-deliver-PID) and shown in a window with Print, Open,
 * Save and Close.  Print asks for a printer and hands the file to CUPS (lp), Open gives it to the desktop's
 * viewer (xdg-open), Save copies it where the user says.  A PDF is shown as pages made by pdftoppm when that
 * program is there; a text or an image as itself.  delivered lists what was handed over. */
struct Delivered { QString name, mime, title, magic, path; qint64 size = 0; };
std::vector<Delivered> delivered;
QWidget *deliverPanel = nullptr;
QString deliverDir() {
    QString dir = qEnvironmentVariable("OODQT_DELIVER");
    if (dir.isEmpty()) dir = QDir::tempPath() + "/oodqt-deliver-" + QString::number(QCoreApplication::applicationPid());
    QDir().mkpath(dir);
    return dir;
}
QWidget *deliverView(const Delivered &f) {               // what the panel shows of the file
    auto *area = new QScrollArea;
    area->setObjectName("ood-deliverview");
    area->setWidgetResizable(true);
    area->setBackgroundRole(QPalette::Dark);
    auto *inner = new QWidget; auto *lay = new QVBoxLayout(inner); lay->setAlignment(Qt::AlignHCenter | Qt::AlignTop);
    if (f.mime.startsWith("image/")) { auto *l = new QLabel; l->setPixmap(QPixmap(f.path)); lay->addWidget(l); }
    else if (f.mime.startsWith("text/")) { QFile in(f.path); in.open(QIODevice::ReadOnly); auto *t = new QPlainTextEdit(QString::fromUtf8(in.readAll())); t->setReadOnly(true); lay->addWidget(t); }
    else if (f.mime == "application/pdf" && !QStandardPaths::findExecutable("pdftoppm").isEmpty()) {
        const QString stem = f.path + ".page";
        QProcess p; p.start("pdftoppm", {"-png", "-r", "72", "-l", "20", f.path, stem}); p.waitForFinished(15000);
        QDir dir(QFileInfo(f.path).absolutePath());
        QStringList pages = dir.entryList({QFileInfo(stem).fileName() + "-*.png"}, QDir::Files, QDir::Name);
        for (const QString &pg : pages) { auto *l = new QLabel; l->setPixmap(QPixmap(dir.filePath(pg))); l->setFrameStyle(QFrame::Box); lay->addWidget(l); }
        if (pages.isEmpty()) lay->addWidget(new QLabel("(no preview)"));
    } else lay->addWidget(new QLabel(QString("%1, %2 bytes: Open shows it").arg(f.mime).arg(f.size)));
    area->setWidget(inner);
    return area;
}
QString deliver(const QString &name, const QString &mime, const QString &hex, const QString &title) {
    const QByteArray bytes = QByteArray::fromHex(hex.toLatin1());
    Delivered f;
    f.name = QFileInfo(name).fileName().isEmpty() ? "file" : QFileInfo(name).fileName();
    f.mime = mime; f.title = title.isEmpty() ? f.name : title; f.size = bytes.size(); f.magic = QString::fromLatin1(bytes.left(5));
    f.path = deliverDir() + "/" + QString::number(delivered.size() + 1) + "-" + f.name;
    QFile out(f.path);
    if (!out.open(QIODevice::WriteOnly) || out.write(bytes) != bytes.size()) return "-1";
    out.close();
    delivered.push_back(f);
    if (deliverPanel) { deliverPanel->close(); deliverPanel->deleteLater(); }
    auto *panel = new QWidget(nullptr, Qt::Window);
    panel->setObjectName("ood-deliver");
    panel->setAttribute(Qt::WA_DeleteOnClose);
    panel->setWindowTitle(f.title);
    auto *lay = new QVBoxLayout(panel); lay->setContentsMargins(0, 0, 0, 0); lay->setSpacing(0);
    auto *bar = new QWidget; bar->setObjectName("ood-deliverbar");
    bar->setStyleSheet("#ood-deliverbar{background:#1f3f66} #ood-deliverbar QLabel{color:#fff}");
    bar->setAttribute(Qt::WA_StyledBackground, true);
    auto *bl = new QHBoxLayout(bar); bl->setContentsMargins(8, 6, 8, 6);
    bl->addWidget(new QLabel(f.title + "  (" + f.name + ", " + QString::number(f.size) + " bytes)"), 1);
    const QString path = f.path, fileName = f.name;
    auto act = [&](const QString &label, std::function<void()> run) {
        auto *b = new QPushButton(label); b->setObjectName("ood-deliveract"); b->setAutoDefault(false);
        QObject::connect(b, &QPushButton::clicked, run); bl->addWidget(b);
    };
    act("Print", [path, panel] {                         // a printer chosen by the user, then CUPS
        const QString lp = QStandardPaths::findExecutable("lp");
        if (lp.isEmpty()) { QMessageBox::warning(panel, "Print", "There is no lp (CUPS) here to print with. Open the file and print it from its viewer."); return; }
        QPrinter printer;
        QPrintDialog ask(&printer, panel);
        if (ask.exec() != QDialog::Accepted) return;
        QStringList args;
        if (!printer.printerName().isEmpty()) args << "-d" << printer.printerName();
        args << "-n" << QString::number(std::max(1, printer.copyCount())) << path;
        QProcess::startDetached(lp, args);
    });
    act("Open", [path] { QDesktopServices::openUrl(QUrl::fromLocalFile(path)); });
    act("Save", [path, fileName, panel] {
        const QString to = QFileDialog::getSaveFileName(panel, "Save", QDir::homePath() + "/" + fileName);
        if (to.isEmpty()) return;
        QFile::remove(to);
        if (!QFile::copy(path, to)) QMessageBox::warning(panel, "Save", "Could not save " + to);
    });
    act("Close", [panel] { panel->close(); });
    lay->addWidget(bar);
    lay->addWidget(deliverView(f), 1);
    QObject::connect(panel, &QObject::destroyed, [panel] { if (deliverPanel == panel) deliverPanel = nullptr; });
    deliverPanel = panel;
    const QRect s = QGuiApplication::primaryScreen()->availableGeometry();
    panel->resize(s.width() * 92 / 100, s.height() * 92 / 100);
    panel->move(s.left() + s.width() * 4 / 100, s.top() + s.height() * 4 / 100);
    panel->show(); panel->raise();
    return QString::number(f.size);
}

/* A dialog is kept within reach (v0.23.0): one whose place puts part of it off the screen is moved in, by
 * as little as is needed, when it is first shown and when the screen's free area changes.  A resource
 * script's x and y may be for a larger screen.  One larger than the area is put at its top left, so its
 * title bar can be reached: a desktop window is not scaled, as the page scales one to its window.
 * reachArea, when set (the player's 'screenarea'), stands for the screen's free area. */
QRect reachArea;
int dialogZ = 0;                                          // the order dialogs came to the front in (show, top), for topDialog
void fitAll();
QRect reachOf(QWidget *w) {
    if (reachArea.isValid()) return reachArea;
    QScreen *sc = w->screen() ? w->screen() : QGuiApplication::primaryScreen();
    return sc ? sc->availableGeometry() : QRect(0, 0, 4096, 4096);
}
void fitDialog(Dlg *d) {
    QWidget *w = d->win;
    if (!w->isWindow()) return;                            // embedded in another dialog
    const QRect area = reachOf(w);
    const QRect f = w->frameGeometry().isValid() ? w->frameGeometry() : w->geometry();
    static bool hooked = false;                             // and again when the screen's free area changes
    if (!hooked) { hooked = true; for (QScreen *sc : QGuiApplication::screens()) QObject::connect(sc, &QScreen::availableGeometryChanged, [] { fitAll(); }); }
    const int left = f.width() > area.width() ? area.left() : std::clamp(f.left(), area.left(), area.right() + 1 - f.width());
    const int top = f.height() > area.height() ? area.top() : std::clamp(f.top(), area.top(), area.bottom() + 1 - f.height());
    if (left != f.left() || top != f.top()) w->move(left, top);   // a window's pos is its frame's
}
void fitAll() { for (auto &e : dialogs) if (e.second->shown && e.second->win->isVisible()) fitDialog(e.second); }

QString call(const QString &name, const QString &payload) {
    if (name == "gdiBatch") {                             // v0.21.0 (oodialog-wasm v0.37.0): drawing calls queued by oodWeb, in order, done in this one call,
        int n = 0;                                        // so no repaint comes between them and a frame drawn between getDC and freeDC appears whole.
        for (const QString &one : payload.split(QChar(0x1E))) {   // calls apart by 1E; a call's fields key, id, verb, values, style apart by 1D
            QStringList f = one.split(QChar(0x1D));            // (the payload comes raw from js.cls: values and style keep their own 1F)
            if (f.size() < 5 || !dialogs.count(f[0].toInt())) continue;   // (a call to a dialog that has gone is skipped)
            for (QString &x : f) x.replace(FS, QChar(0x1D));   // as js.cls sends an op's arguments
            call("op", QStringList{f[0], f[1], "gdi", f[2], f[3], f[4]}.join(FS));
            ++n;
        }
        return QString::number(n);
    }
    QStringList a = payload.split(FS);
    for (QString &x : a) x.replace(QChar(0x1D), FS);     // js.cls sends an argument's own separators as 1D
    auto arg = [&](int i) { return i < a.size() ? a[i] : QString(); };

    if (name == "create") {                              // payload: spec record 1E control records ...
        const QStringList recs = payload.split(RS);
        auto spec = fields(recs.value(0));
        auto *d = new Dlg;
        d->key = spec["key"].toInt();
        d->opts = spec["opts"].toUpper();
        QWidget *host = nullptr;
        if (!spec["parent"].isEmpty()) if (Dlg *h = dialog(spec["parent"])) host = h->client;
        d->win = new OodDialog(d, nullptr);
        d->win->setObjectName("ood-dlg");
        static DlgWatch *dlgWatch = nullptr;
        if (!dlgWatch) { dlgWatch = new DlgWatch(qApp); qApp->installEventFilter(dlgWatch); }
        d->win->setWindowTitle(spec["title"]);
        if (has(d->opts, "NOMENU")) d->win->setWindowFlag(Qt::WindowCloseButtonHint, false);
        auto *layout = new QVBoxLayout(d->win);
        layout->setContentsMargins(0, 0, 0, 0);
        layout->setSpacing(0);
        d->client = new QWidget(d->win);
        layout->addWidget(d->client);
        const QFont f = dialogFont(spec["fontName"], spec["fontSize"].isEmpty() ? 8 : spec["fontSize"].toDouble());
        d->win->setFont(f);
        baseUnits(f, d->fx, d->fy);
        const int w = (int)std::lround(spec["cx"].toDouble() * d->fx), h = (int)std::lround(spec["cy"].toDouble() * d->fy);
        if (!spec["parent"].isEmpty() || !has(d->opts, "THICKFRAME")) { d->client->setFixedSize(w, h); d->win->resize(w, h); }   // (v0.45.0: the window too, for a getRealSize in initDialog)
        else {                                            // a sizing border: the window opens at the design size and can be dragged
            d->client->setMinimumSize(w, h);
            d->win->adjustSize();
            d->client->setMinimumSize(60, 30);
            d->client->resize(w, h);                      // v0.44.0: its size at once, for a clientRect in initDialog; the layout sets it only when the window is shown
            d->client->installEventFilter(new SizeWatch(d, QSize(w, h), d->client));
        }
        d->modal = !host && spec["modeless"].isEmpty();
        if (host) d->win->setObjectName("ood-child");          // a ControlDialog or a property sheet page, drawn inside its owner
        if (host) {
            d->win->setParent(host); d->win->setWindowFlags(Qt::Widget); d->win->move(spec["px"].toInt(), spec["py"].toInt());
            d->win->hide();   /* v0.26.0: hidden until shown, as the page makes it (visibility hidden until ood.show or op show).  A child widget not
                                 hidden by name is shown with its parent: a CategoryDialog's pages, made before the dialog is shown and shown
                                 one at a time by showWindow, all came up at once over each other (oodialog-wasm v0.40.0, t48_catdlg). */
        }
        else if (has(d->opts, "CENTER")) {
            const QRect s = QGuiApplication::primaryScreen()->availableGeometry();
            d->win->move(s.center() - QPoint(w / 2, h / 2));
        } else d->win->move((int)std::lround(spec["x"].toDouble() * d->fx), (int)std::lround(spec["y"].toDouble() * d->fy));
        dialogs[d->key] = d;
        for (int i = 1; i < recs.size(); ++i) addControl(d, fields(recs[i]));
        return QString::number(d->fx) + " " + QString::number(d->fy) + " " + QString::number(w) + " " + QString::number(h);
    }
    if (name == "addControl") {
        Dlg *d = dialog(arg(0)); if (!d) return "0";
        addControl(d, fields(payload.section(RS, 1)));
        return "1";
    }
    if (name == "show") {
        Dlg *d = dialog(arg(0)); if (!d) return "0";
        if (has(arg(1), "HIDE")) { d->win->hide(); return "1"; }
        if (!d->shown) fitDialog(d);
        if (!d->shown && d->modal) {
            // v0.23.1: a modal dialog blocks the dialog in front of which it opens, as Windows disables a modal dialog's
            // owner and as the page lays a backdrop over the dialogs below.  Before, every dialog took input while a modal
            // one was up (Shmuel Metz's manualsgui, 15 Dec 2026: Settings... could be clicked again behind Settings).
            // The dialog in front is the owner when the program named one (UserDialog~init's owner), and the dialog whose
            // event method executes this one when it did not.  QWindow's transient parent owns nothing: a dialog closed
            // first leaves the other alone.
            QWidget *front = nullptr; int z = -1;
            for (auto &kv : dialogs) {
                QWidget *w = kv.second->win;
                if (kv.second == d || !w->isVisible() || !w->isWindow()) continue;
                if (w->property("oodZ").toInt() > z) { z = w->property("oodZ").toInt(); front = w; }
            }
            if (front) {
                d->win->winId(); front->winId();
                if (d->win->windowHandle() && front->windowHandle()) d->win->windowHandle()->setTransientParent(front->windowHandle());
                d->win->setWindowModality(Qt::WindowModal);
            }
        }
        d->win->setProperty("oodZ", ++dialogZ);
        d->win->show();
        d->win->raise();
        d->win->activateWindow();
        if (!d->shown) {
            d->shown = true;
            d->shownAt = QDateTime::currentMSecsSinceEpoch();
            // v0.45.0: within reach again, now with the frame: its size is known only once the window is on the screen (at once, or when the
            // window manager has put it there).  A window the program opened inside the free area stays where it is.
            fitDialog(d);
            QTimer::singleShot(250, d->win, [key = d->key, d] { if (dlgAlive(key, d) && d->win->isVisible()) fitDialog(d); });
            for (int id : d->order) {
                QWidget *m = d->ctrls[id].main;
                if (m->focusPolicy() & Qt::TabFocus && m->isEnabled() && m->isVisible()) { m->setFocus(); break; }
            }
        }
        return "1";
    }
    if (name == "destroy") {
        Dlg *d = dialog(arg(0)); if (!d) return "0";
        if (tipBox.d == d) { tipHide(true); tipBox.d = nullptr; }          // the tip box and the watchers hold no dialog that is gone
        if (treeTip.d == d) { if (treeTip.timer) treeTip.timer->stop(); treeTip.d = nullptr; treeTip.id = treeTip.h = 0; }
        if (tipWatch && tipWatch->last == d) tipWatch->last = nullptr;
        const bool wasActive = activeKey == d->key;
        if (wasActive) activeKey = 0;
        dialogs.erase(d->key);
        d->win->hide();
        d->win->deleteLater();
        delete d;
        if (wasActive && !activeKey) if (Dlg *n = dlgOf(topDialog())) {     // the dialog in front
            if (!QApplication::activeWindow()) n->win->activateWindow();    // v0.49.0: where no window manager gives it the keyboard back (REQ-00019247)
            activateDlg(n, "ACTIVE", QApplication::focusWidget());
        }
        return "1";
    }
    if (name == "sub") {
        Dlg *d = dialog(arg(0)); if (d) d->subs.insert(arg(1) + "." + arg(2));
        if (d && arg(1) == "0" && arg(2) == "DROPFILES") dropAccept(d);   // v0.22.0: the dialog takes files dropped from the desktop
        return "1";
    }
    // v0.24.0: the files of drop n (oodialog-wasm v0.38.0's contract): its file i's own name on disk, its name, its size,
    // its bytes from at (base64, len of them), and the drop forgotten
    if (name == "dropPath" || name == "dropName" || name == "dropSize" || name == "dropFile") {
        auto it = drops.find(arg(0).toInt());
        const int i = arg(1).toInt();
        if (it == drops.end() || i < 0 || i >= it->second.size()) return name == "dropSize" ? "0" : "";
        const QString path = it->second[i];
        if (name == "dropPath") return path;
        if (name == "dropName") return QFileInfo(path).fileName();
        if (name == "dropSize") return QString::number(QFileInfo(path).size());
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly) || !file.seek(arg(2).toLongLong())) return "";
        return QString::fromLatin1(file.read(arg(3).toLongLong()).toBase64());
    }
    if (name == "dropFree") { drops.erase(arg(0).toInt()); return "1"; }
    if (name == "gdiShow") { gdiBuffered = true; return QString::number(gdiShowAll()); }   // v0.24.0: what was drawn appears, every layer in one step
    if (name == "imagePPM") {                             // v0.38.0: a picture file Qt can read, as a binary PPM (the ooPaint chat, REQ-00016923).
        /* (in, out, maxWidth, maxHeight): reads the file IN and writes OUT as "P6 w h 255", a newline, then w*h*3 bytes
         * of R G B, rows from the top: on white (a transparent PNG is not black), turned as its EXIF orientation says,
         * in sRGB when the picture names a colour space, and made smaller (never larger) to fit maxWidth x maxHeight;
         * 0 for either: no limit.  '' when done, else a line "error: ..." with Qt's reason.  js.cls's imagePPM takes and
         * gives the bytes; files carry them here, because a call's strings are text. */
        QImageReader rd(arg(0));
        rd.setAutoTransform(true);
        rd.setDecideFormatFromContent(true);
        QImage img = rd.read();
        if (img.isNull()) return "error: not a picture Qt can read (" + rd.errorString() + ")";
        if (img.colorSpace().isValid() && img.colorSpace() != QColorSpace(QColorSpace::SRgb)) img.convertToColorSpace(QColorSpace(QColorSpace::SRgb));
        const int mw = arg(2).toInt(), mh = arg(3).toInt();
        QSize to = img.size();
        if ((mw > 0 && to.width() > mw) || (mh > 0 && to.height() > mh)) to.scale(mw > 0 ? mw : to.width(), mh > 0 ? mh : to.height(), Qt::KeepAspectRatio);
        if (to.width() < 1) to.setWidth(1);
        if (to.height() < 1) to.setHeight(1);
        if (to != img.size()) img = img.scaled(to, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        QImage flat(img.size(), QImage::Format_RGB888);
        flat.fill(Qt::white);
        { QPainter p(&flat); p.drawImage(0, 0, img); }
        QFile out(arg(1));
        if (!out.open(QIODevice::WriteOnly)) return "error: cannot write " + arg(1);
        out.write(QByteArray("P6 ") + QByteArray::number(flat.width()) + " " + QByteArray::number(flat.height()) + " 255\n");
        for (int y = 0; y < flat.height(); ++y) out.write((const char *)flat.constScanLine(y), flat.width() * 3);
        out.close();
        return "";
    }
    if (name == "clipboard") {                            // v0.30.0: the system clipboard's text, for winsystm.cls's WindowsClipboard
        QClipboard *cb = QGuiApplication::clipboard();      // get: the text, '' for none; set TEXT and empty: 0 done, as rxwinsys; has: 1 or 0
        const QString op = arg(0);
        if (op == "get") return cb->text();
        if (op == "set") { cb->setText(arg(1)); return "0"; }
        if (op == "empty") { cb->clear(); return "0"; }
        if (op == "has") { const QMimeData *m = cb->mimeData(); return m && m->hasText() && !m->text().isEmpty() ? "1" : "0"; }
        return "";
    }
    if (name == "keyDown") return keysDown.count(arg(0).toInt()) ? "1" : "0";   // v0.24.0: is this virtual key held down now
    if (name == "topDialog") {                            // v0.24.0: the key of the top-level dialog in front, '' for none
        if (QWidget *a = QApplication::activeWindow()) for (auto &e : dialogs) if (e.second->win == a && a->isWindow()) return QString::number(e.first);
        int best = -1, z = -1;
        for (auto &e : dialogs) { QWidget *w = e.second->win; if (w->isWindow() && w->isVisible() && w->property("oodZ").toInt() >= z) { z = w->property("oodZ").toInt(); best = e.first; } }
        return best < 0 ? QString() : QString::number(best);
    }
    if (name == "windowAt") {                             // v0.21.0: the window at a point of the screen, "key id" ("key 0": no control)
        QWidget *w = QApplication::widgetAt(QPoint(arg(0).toInt(), arg(1).toInt()));
        if (!w) return "";
        Dlg *best = nullptr;
        for (auto &kv : dialogs) if (kv.second->win && (kv.second->win == w || kv.second->win->isAncestorOf(w)))
            if (!best || best->win->isAncestorOf(kv.second->win)) best = kv.second;   // the innermost: an embedded dialog before its owner
        if (!best) return "";
        QWidget *hw = nullptr;
        const int host = tipHostOf(best, w, &hw);
        return QString::number(best->key) + " " + QString::number(std::max(0, host));
    }
    if (name == "deliver") return deliver(arg(0), arg(1), arg(2), arg(3));
    if (name == "screen") {
        const QRect s = reachArea.isValid() ? reachArea : QGuiApplication::primaryScreen()->geometry();   // (v0.44.0: the player's screen, when it has set one)
        return QString::number(s.width()) + " " + QString::number(s.height());
    }
    if (name == "measure") {
        const QFont f = dialogFont(arg(1), arg(2).isEmpty() ? 8 : arg(2).toDouble());
        double fx, fy;
        baseUnits(f, fx, fy);
        const QRect r = QFontMetrics(f).boundingRect(QRect(0, 0, 100000, 100000), Qt::AlignLeft | Qt::AlignTop, arg(0));
        return QString::number((int)std::ceil(r.width() / fx)) + " " + QString::number((int)std::ceil(r.height() / fy)) + " "
               + QString::number(r.width()) + " " + QString::number(r.height()) + " " + QString::number(fx) + " " + QString::number(fy);
    }
    if (name == "setMenu") {
        Dlg *d = dialog(arg(0)); if (!d) return "0";
        // v0.23.0: as on Windows, a menu bar is outside the client area: the window grows by its height and the
        // client keeps its size (before, the layout took the bar's height from the client, and a program that sizes
        // its controls from the client, as ooPaint v0.3.0's ResizingAdmin does, found 21 pixels fewer than it made)
        const int before = d->menuBar ? d->menuBar->sizeHint().height() : 0;
        const QSize client = d->client->size();
        if (d->menuBar) { delete d->menuBar; d->menuBar = nullptr; }
        const QString data = arg(1);
        auto keep = [d, client](int delta) {
            if (!delta || !d->win->isWindow() || (d->win->windowState() & (Qt::WindowMaximized | Qt::WindowFullScreen))) return;
            if (d->win->minimumHeight() > 0 && d->win->minimumHeight() == d->win->maximumHeight()) d->win->setFixedHeight(d->win->height() + delta);
            else d->win->resize(d->win->width(), d->win->height() + delta);
            d->client->resize(client);
        };
        if (data.isEmpty()) { keep(-before); return "1"; }
        d->menuBar = new QMenuBar(d->win);
        d->menuBar->setObjectName("ood-menubar");
        buildMenu(d, d->menuBar, data);
        static_cast<QVBoxLayout *>(d->win->layout())->setMenuBar(d->menuBar);
        keep(d->menuBar->sizeHint().height() - before);
        return "1";
    }
    if (name == "msgBox") {                              // token, text, title, buttons, icon
        const QString token = arg(0), buttons = arg(3).toUpper(), icon = arg(4).toUpper();
        auto *m = new QMessageBox;
        m->setObjectName("ood-msgbox");
        m->setText(arg(1));
        m->setWindowTitle(arg(2));
        struct B { const char *word; QMessageBox::StandardButton b; int id; };
        static const B all[] = {{"ABORT", QMessageBox::Abort, 3}, {"RETRY", QMessageBox::Retry, 4}, {"IGNORE", QMessageBox::Ignore, 5},
                         {"YES", QMessageBox::Yes, 6}, {"NO", QMessageBox::No, 7}, {"OK", QMessageBox::Ok, 1}, {"CANCEL", QMessageBox::Cancel, 2}};
        QMessageBox::StandardButtons set;
        for (const B &b : all) if (buttons.contains(b.word)) set |= b.b;
        if (!set) set = QMessageBox::Ok;
        m->setStandardButtons(set);
        if (icon.contains("ERROR") || icon.contains("STOP") || icon.contains("HAND")) m->setIcon(QMessageBox::Critical);
        else if (icon.contains("QUESTION")) m->setIcon(QMessageBox::Question);
        else if (icon.contains("WARN") || icon.contains("EXCLAMATION")) m->setIcon(QMessageBox::Warning);
        else if (icon.contains("INFO") || icon.contains("ASTERISK")) m->setIcon(QMessageBox::Information);
        {   // v0.26.0: the KDE Breeze icon oodWeb gives the page, when it has been given and Qt can draw SVG; else Qt's own
            const QString kde = m->icon() == QMessageBox::Critical ? "error" : m->icon() == QMessageBox::Question ? "question" : m->icon() == QMessageBox::Warning ? "warning" : m->icon() == QMessageBox::Information ? "information" : "";
            const QPixmap px = kde.isEmpty() ? QPixmap() : svgAt("kde:dialog-" + kde + ".svg", 40);
            if (!px.isNull()) { m->setIconPixmap(px); m->setProperty("oodIcon", kde + " svg"); }
            else if (!kde.isEmpty()) m->setProperty("oodIcon", kde + " qt");
        }
        QObject::connect(m, &QMessageBox::finished, [m, token](int) {
            int id = 2;
            const auto clicked = m->standardButton(m->clickedButton());
            for (const B &b : all) if (b.b == clicked) id = b.id;
            fire(0, "MSGBOX", token, QString::number(id));
            m->deleteLater();
        });
        m->show();
        return "1";
    }
    if (name == "image") {                               // name, data URL: Rexx sends each file once
        const QString url = arg(1);
        QPixmap px;
        px.loadFromData(QByteArray::fromBase64(url.section(',', 1).toLatin1()));
        images[arg(0)] = {url.section(',', 0, 0), px};
        if (url.section(',', 0, 0).contains("svg")) svgImages[arg(0)] = QByteArray::fromBase64(url.section(',', 1).toLatin1());
        return "1";
    }
    if (name == "hasImage") return images.count(arg(0)) ? "1" : "0";
    if (name == "popupMenu") {                           // token, x, y, data
        const QString token = arg(0);
        auto *menu = new QMenu;                          // the choice comes back as MSGBOX(token, id); 0 = none
        menu->setObjectName("ood-menu");
        auto chosen = std::make_shared<int>(0);
        for (const QString &r0 : arg(3).split(RS, Qt::SkipEmptyParts)) {
            const QStringList r = r0.split(FS);
            if (r.size() < 3 || r[0].toInt() != 0) continue;
            if ((" " + r.value(3) + " ").contains(" SEPARATOR ")) { menu->addSeparator(); continue; }
            QAction *act = menu->addAction(r[2]);
            const int id = r[1].toInt();
            QObject::connect(act, &QAction::triggered, [chosen, id] { *chosen = id; });
        }
        QObject::connect(menu, &QMenu::aboutToHide, [menu, token, chosen] {
            QTimer::singleShot(0, [menu, token, chosen] { fire(0, "MSGBOX", token, QString::number(*chosen)); menu->deleteLater(); });
        });
        menu->popup(QPoint(arg(1).toInt(), arg(2).toInt()));
        return "1";
    }
    if (name == "msg") {                                  // key, id, msg, wParam, lParam
        Dlg *d = dialog(arg(0)); if (!d) return "0";
        auto it = d->ctrls.find(arg(1).toInt()); if (it == d->ctrls.end()) return "0";
        Ctl &c = it->second;
        const int msg = arg(2).toInt(), w = arg(3).toInt(), l = arg(4).toInt();
        /* v0.29.0: the messages oodialog-wasm v0.40.1 answers (its tools/oodmsgcover.rex, test t50_messages). */
        if (QObject *o = c.main ? (QObject *)c.main : (QObject *)c.el) switch (msg) {   // the common controls' own messages, any control
        case 0x2005: { const bool ansi = o->property("oodAnsi").toBool(); o->setProperty("oodAnsi", w == 0); return ansi ? "0" : "1"; }   // CCM_SETUNICODEFORMAT: the format before
        case 0x2006: return o->property("oodAnsi").toBool() ? "0" : "1";                         // CCM_GETUNICODEFORMAT
        case 0x2007: { const QVariant v = o->property("oodCcVersion"); o->setProperty("oodCcVersion", w); return QString::number(v.isValid() ? v.toInt() : 6); }   // CCM_SETVERSION: the one before
        case 0x2008: { const QVariant v = o->property("oodCcVersion"); return QString::number(v.isValid() ? v.toInt() : 6); }               // CCM_GETVERSION: 6, comctl32 6
        }
        if (c.kind == "DATETIMEPICKER") switch (msg) {
        case 0x1009: c.main->setProperty("oodMcFont", arg(3)); return "0";                     // DTM_SETMCFONT: kept for DTM_GETMCFONT (the handle as it came)
        case 0x100A: { const QString f = c.main->property("oodMcFont").toString(); return f.isEmpty() ? "0" : f; }   // DTM_GETMCFONT
        }
        if (c.mc) {
            switch (msg) {
            case 0x1004: return w == 1 ? "1" : "0";                                                // MCM_SETMAXSELCOUNT: one day is the only count shown (v0.29.0)
            case 0x1015: return mcOp(d, c.id, *c.mc, "todayWidth", "", "");                       // MCM_GETMAXTODAYWIDTH
            case 0x1003: return "1";                                                               // MCM_GETMAXSELCOUNT
            case 0x1013: return QString::number(c.mc->delta > 0 ? c.mc->delta : 1);              // MCM_GETMONTHDELTA (v0.28.0: the delta set, or the months shown)
            case 0x1014: {                                                                         // MCM_SETMONTHDELTA (v0.28.0): the old delta back; 0 is the default
                const int old = c.mc->delta > 0 ? c.mc->delta : 1;                                 // (upstream sent MCM_SETMAXTODAYWIDTH, undefined, until trunk r14160, bug #2258)
                c.mc->delta = std::max(0, w);
                return QString::number(old);
            }
            }
            return "0";
        }
        if (auto *b = qobject_cast<QAbstractButton *>(c.main)) {
            auto *cb = qobject_cast<QCheckBox *>(b);
            switch (msg) {
            case 0xF5: b->click(); return "0";
            case 0xF0: if (cb && cb->isTristate()) return QString::number(cb->checkState() == Qt::PartiallyChecked ? 2 : cb->isChecked() ? 1 : 0);
                       return b->isChecked() ? "1" : "0";
            case 0xF1: if (cb && cb->isTristate()) cb->setCheckState(w == 2 ? Qt::PartiallyChecked : w == 1 ? Qt::Checked : Qt::Unchecked);
                       else b->setChecked(w == 1);
                       return "0";
            case 0xF2: return QString::number((b->isChecked() ? 1 : 0) | (b->isDown() ? 4 : 0) | (b->hasFocus() ? 8 : 0));   // BM_GETSTATE
            case 0xF3: b->setDown(w != 0); return "0";                                                        // BM_SETSTATE: drawn pushed or not
            }
        }
        if (c.lv) {
            Lv &L = *c.lv;
            switch (msg) {
            case 0x1004: return QString::number(L.rows.size());                                          // LVM_GETITEMCOUNT
            case 0x1032: { int n = 0; for (auto &r : L.rows) n += r.sel ? 1 : 0; return QString::number(n); } // LVM_GETSELECTEDCOUNT
            case 0x101D: return QString::number(w >= 0 && w < (int)L.cols.size() ? std::max(0, qRound(L.cols[w].w)) : 0); // LVM_GETCOLUMNWIDTH
            case 0x1013: if (w >= 0 && w < L.w->topLevelItemCount()) L.w->scrollToItem(L.w->topLevelItem(w)); return "1";
            case 0x1017: case 0x1076:                                                                     // LVM_EDITLABEL: row w; -1 ends the edit (v0.33.0)
                if (ItemEvents *ie = itemEventsOf(L.w)) { if (w == -1 || (quint32)w == 0xFFFFFFFFu) { ie->end(true); return "0"; } return ie->edit(w) ? "1" : "0"; }
                return "0";
            case 0x102F: case 0x1027: case 0x102A: case 0x1015: return "0";
            case 0x1047: { const QVariant v = L.w->property("oodHover"); L.w->setProperty("oodHover", l); return QString::number(v.isValid() ? v.toInt() : -1); }   // LVM_SETHOVERTIME (v0.29.0): kept; -1 is the system's
            case 0x1048: { const QVariant v = L.w->property("oodHover"); return QString::number(v.isValid() ? v.toInt() : -1); }            // LVM_GETHOVERTIME
            case 0x1014: {                                                                                // LVM_SCROLL: w across, l down, in pixels
                QAbstractItemView *v = L.iv && L.iv->isVisible() ? (QAbstractItemView *)L.iv : (QAbstractItemView *)L.w;
                v->horizontalScrollBar()->setValue(v->horizontalScrollBar()->value() + w);
                v->verticalScrollBar()->setValue(v->verticalScrollBar()->value() + l);
                return "1";
            }
            case 0x1028: {                                                                                // LVM_GETCOUNTPERPAGE: rows that fit
                if (L.w->topLevelItemCount() == 0) return QString::number(L.rows.size());
                const int rh = L.w->visualItemRect(L.w->topLevelItem(0)).height();
                if (rh <= 0) return QString::number(L.rows.size());
                return QString::number(std::max(1, L.w->viewport()->height() / rh));
            }
            case 0x1033: { const bool big = w == 0; const int cx = big ? 75 : 80, cy = big ? 70 : 20; return QString::number(cy * 65536 + cx); }   // LVM_GETITEMSPACING, as the page
            }
        }
        if (c.tv) {
            switch (msg) {
            case 0x1106: return QString::number(c.tv->w->property("oodIndent").isValid() ? c.tv->w->property("oodIndent").toInt() : 19);   // TVM_GETINDENT (v0.29.0): 19 a level, as Windows
            case 0x1107: c.tv->w->setProperty("oodIndent", std::max(0, w)); c.tv->w->setIndentation(std::max(0, w)); return "0";          // TVM_SETINDENT
            case 0x1110: {                                                                                // TVM_GETVISIBLECOUNT: the rows that fit
                QTreeWidget *t = c.tv->w;
                const int rh = t->topLevelItemCount() ? t->visualItemRect(t->topLevelItem(0)).height() : 0;
                return QString::number(rh > 0 ? t->viewport()->height() / rh : 0);
            }
            case 0x1113: {                                                                                // TVM_SORTCHILDREN: l the item (TVI_ROOT or none: the top level), w the levels below too
                Tv &T = *c.tv;
                auto by = [&T](int x, int y) { return sortCompare(T.nodes[x].text, T.nodes[y].text) < 0; };
                std::function<void(std::vector<int> &)> sortList = [&](std::vector<int> &list) {
                    std::stable_sort(list.begin(), list.end(), by);
                    if (w) for (int k : list) sortList(T.nodes[k].kids);
                };
                auto nd = T.nodes.find((int)arg(4).toLongLong());
                sortList(nd != T.nodes.end() ? nd->second.kids : T.roots);
                tvRender(T);
                return "1";
            }
            case 0x1105: return QString::number(c.tv->nodes.size());                                     // TVM_GETCOUNT
            case 0x1114: return "1";                                                                     // TVM_ENSUREVISIBLE
            case 0x110E: case 0x1141: { ItemEvents *ie = itemEventsOf(c.tv->w); return ie && ie->edit(l) ? "1" : "0"; }   // TVM_EDITLABEL: item l (v0.33.0)
            case 0x1116: { ItemEvents *ie = itemEventsOf(c.tv->w); const bool was = ie && ie->editing; if (ie) ie->end(!w); return was ? "1" : "0"; }   // TVM_ENDEDITLABELNOW: w true cancels
            }
        }
        if (c.tab) {
            TabC &t = *c.tab;
            const int n = t.tabs.size();
            switch (msg) {
            case 0x1304: return QString::number(n);                                                      // TCM_GETITEMCOUNT
            case 0x130B: case 0x132F: return QString::number(t.cur);                                     // TCM_GETCURSEL, TCM_GETCURFOCUS
            case 0x130C: { const int old = t.cur; if (w >= 0 && w < n) { t.cur = w; tabRender(t); } return QString::number(old); } // TCM_SETCURSEL
            case 0x1330: if (w >= 0 && w < n && w != t.cur) { note(d, it->first, "SELCHANGING", ""); t.cur = w; tabRender(t); note(d, it->first, "SELCHANGE", ""); } return "0";   // TCM_SETCURFOCUS: with the two notices, as Windows (v0.27.0)
            case 0x1308: if (w < 0 || w >= n) return "0"; t.tabs.removeAt(w); if (w < (int)t.imgs.size()) t.imgs.erase(t.imgs.begin() + w); if (t.cur >= t.tabs.size()) t.cur = t.tabs.size() - 1; tabRender(t); return "1";
            case 0x1309: t.tabs.clear(); t.imgs.clear(); t.cur = -1; tabRender(t); return "1";                          // TCM_DELETEALLITEMS
            case 0x132C: return "1";                                                                     // TCM_GETROWCOUNT
            case 0x1331: { const int was = t.minTab; t.minTab = l < 0 ? -1 : l; tabRender(t); return QString::number(was); }   // TCM_SETMINTABWIDTH: the width before
            }
        }
        if (auto *s = qobject_cast<QSlider *>(c.main)) {
            QSignalBlocker hush(s);
            auto *t = dynamic_cast<SelSlider *>(s);
            switch (msg) {
            case 0x400: return QString::number(s->value());                              // TBM_GETPOS
            case 0x401: return QString::number(s->minimum());                            // TBM_GETRANGEMIN
            case 0x402: return QString::number(s->maximum());                            // TBM_GETRANGEMAX
            case 0x405: s->setValue(l); return "0";                                      // TBM_SETPOS
            case 0x406: s->setRange(l & 0xFFFF, (unsigned)l >> 16); if (t) t->setTics(); return "0";          // TBM_SETRANGE
            case 0x407: s->setMinimum(l); if (t) t->setTics(); return "0";                                    // TBM_SETRANGEMIN
            case 0x408: s->setMaximum(l); if (t) t->setTics(); return "0";                                    // TBM_SETRANGEMAX
            case 0x415: { const int old = tbPage(s); s->setPageStep(l); s->setProperty("oodPageSet", true); return QString::number(old); }   // TBM_SETPAGESIZE (v0.29.0: a fifth of the range until set, as Windows)
            case 0x416: return QString::number(tbPage(s));
            case 0x417: { const int old = s->singleStep(); s->setSingleStep(l); return QString::number(old); } // TBM_SETLINESIZE
            case 0x418: return QString::number(s->singleStep());
            case 0x414: if (t) { t->freq = (int)w; t->setTics(); } return "0";               // TBM_SETTICFREQ: of use only with AUTOTICKS
            case 0x40A: s->setProperty("oodSelStart", (int)(l & 0xFFFF)); s->setProperty("oodSelEnd", (int)((unsigned)l >> 16)); s->update(); return "0";   // TBM_SETSEL (v0.37.0: drawn with ENABLESELRANGE)
            case 0x40B: s->setProperty("oodSelStart", (int)l); s->update(); return "0";                 // TBM_SETSELSTART
            case 0x40C: s->setProperty("oodSelEnd", (int)l); s->update(); return "0";                   // TBM_SETSELEND
            case 0x411: return QString::number(s->property("oodSelStart").toInt());         // TBM_GETSELSTART
            case 0x412: return QString::number(s->property("oodSelEnd").toInt());           // TBM_GETSELEND
            case 0x413: s->setProperty("oodSelStart", 0); s->setProperty("oodSelEnd", 0); s->update(); return "0";   // TBM_CLEARSEL
            case 0x403: {                                                                // TBM_GETTIC (v0.29.0): the tic w between the ends, in order
                if (!t) return "-1";
                QList<int> all = t->tics; std::sort(all.begin(), all.end());
                return QString::number(w >= 0 && w < all.size() ? all[w] : -1);
            }
            case 0x404:                                                                  // TBM_SETTIC: inside the range only
                if (!t || l < s->minimum() || l > s->maximum()) return "0";
                t->tics << (int)l; t->update(); return "1";
            case 0x409: if (t) { t->tics.clear(); t->update(); } return "0";             // TBM_CLEARTICS
            case 0x410: return QString::number(!t || t->noTics ? 0 : 2 + t->tics.size());   // TBM_GETNUMTICS
            }
        }
        if (c.kind == "UPDOWN") {
            switch (msg) {
            case 0x471: { const int old = c.pos; udSet(d, c, l); return QString::number(old); }                 // UDM_SETPOS32
            case 0x472: return QString::number(c.pos);                                                      // UDM_GETPOS32
            case 0x46F: c.lo = std::min(w, l); c.hi = std::max(w, l); udSet(d, c, c.pos); return "0";        // UDM_SETRANGE32
            case 0x46E: case 0x46D: return "10";                                                            // UDM_GETBASE, UDM_SETBASE
            }
        }
        if (auto *e = qobject_cast<QLineEdit *>(c.main)) {
            switch (msg) {
            case 0xB1: e->setSelection(w, (l < 0 ? e->text().size() : l) - w); return "1";
            case 0xB8: return c.modified ? "1" : "0";
            case 0xB9: c.modified = w != 0; return "0";
            case 0xBA: return "1";
            case 0xC5: e->setMaxLength(w > 0 ? w : 32767); return "0";
            case 0xCC: e->setEchoMode(w == 0 ? QLineEdit::Normal : QLineEdit::Password); return "0";
            case 0xD2: return e->echoMode() == QLineEdit::Password ? "42" : "0";
            case 0xCF: editReadOnly(e, w != 0); return "1";
            case 0x303: e->del(); return "0";
            case 0x301: e->copy(); return "0";                                                    // WM_COPY (v0.29.0)
            case 0x300: e->cut(); c.modified = true; return "0";                                  // WM_CUT
            case 0x302: e->paste(); c.modified = true; return "0";                                // WM_PASTE
            case 0xCE: return "0";                                                                // EM_GETFIRSTVISIBLELINE: a single line's first character
            case 0xD3: {                                                                          // EM_SETMARGINS: w EC_LEFTMARGIN 1, EC_RIGHTMARGIN 2, EC_USEFONTINFO 0xFFFF; l left (low), right (high)
                QMargins m = e->textMargins();
                if (w == 0xFFFF) m = QMargins();
                if (w & 1 && w != 0xFFFF) m.setLeft(l & 0xFFFF);
                if (w & 2 && w != 0xFFFF) m.setRight((unsigned)l >> 16);
                e->setTextMargins(m); return "0";
            }
            case 0xD4: { const QMargins m = e->textMargins(); return QString::number(m.right() * 65536 + m.left()); }   // EM_GETMARGINS
            /* v0.28.0: undo, as a Windows edit keeps it.  upstream's Edit~canUndo and ~undo tested "!= 0", always false, until
               trunk r14160 (bug #2258, found by the ooDialog/WASM port's message tool); with the fix they ask the control.
               WM_SETTEXT empties the undo, here as on Windows (QLineEdit::setText). */
            /* A Windows edit's undo is one level, and is undone by itself: EM_UNDO after EM_UNDO puts the text back, and
               EM_CANUNDO stays TRUE.  Qt's is a stack with a redo; the last undo done is taken back by a redo. */
            case 0xC6: return e->isUndoAvailable() || e->isRedoAvailable() ? "1" : "0";            // EM_CANUNDO
            case 0xC7: case 0x304:                                                                 // EM_UNDO, WM_UNDO: TRUE for a single-line edit
                if (e->isUndoAvailable()) e->undo(); else if (e->isRedoAvailable()) e->redo();
                return "1";
            case 0xCD: {                                                                           // EM_EMPTYUNDOBUFFER: QLineEdit empties it only with setText
                QSignalBlocker hush(e);
                const int at = e->cursorPosition(), from = e->selectionStart(), n = e->selectedText().size();
                const bool mod = e->isModified();
                e->setText(e->text());
                if (from >= 0) e->setSelection(from, n); else e->setCursorPosition(at);
                e->setModified(mod);
                return "0";
            }
            }
        }
        if (auto *t = qobject_cast<QPlainTextEdit *>(c.main)) {
            switch (msg) {
            case 0xB8: return c.modified ? "1" : "0";
            case 0xB9: c.modified = w != 0; t->document()->setModified(w != 0); return "0";
            case 0xBA: return QString::number(t->blockCount());
            case 0xB5: {                                   // EM_SCROLL: line up, line down, page up, page down; lines moved in the low word
                QScrollBar *sb = t->verticalScrollBar();
                const int before = sb->value();
                static const QAbstractSlider::SliderAction act[] = {QAbstractSlider::SliderSingleStepSub, QAbstractSlider::SliderSingleStepAdd, QAbstractSlider::SliderPageStepSub, QAbstractSlider::SliderPageStepAdd};
                if (w >= 0 && w < 4) sb->triggerAction(act[w]);
                return QString::number(65536 + sb->value() - before);
            }
            case 0xCF: editReadOnly(t, w != 0); return "1";
            case 0xC6: return t->document()->isUndoAvailable() || t->document()->isRedoAvailable() ? "1" : "0";   // EM_CANUNDO (v0.28.0; one level, undone by itself, as above)
            case 0xC7: case 0x304: {                                                               // EM_UNDO, WM_UNDO: TRUE if something was undone
                QTextDocument *doc = t->document();
                if (doc->isUndoAvailable()) { t->undo(); return "1"; }
                if (doc->isRedoAvailable()) { t->redo(); return "1"; }
                return "0";
            }
            case 0xCD: t->document()->clearUndoRedoStacks(); return "0";                          // EM_EMPTYUNDOBUFFER
            case 0x301: t->copy(); return "0";                                                    // WM_COPY (v0.29.0)
            case 0x300: t->cut(); c.modified = true; return "0";                                  // WM_CUT
            case 0x302: t->paste(); c.modified = true; return "0";                                // WM_PASTE
            case 0xCE: return QString::number(t->verticalScrollBar()->value());                   // EM_GETFIRSTVISIBLELINE: QPlainTextEdit scrolls by lines
            case 0xB6: {                                                                          // EM_LINESCROLL: w characters across, l lines down
                t->horizontalScrollBar()->setValue(t->horizontalScrollBar()->value() + w * t->fontMetrics().averageCharWidth());
                t->verticalScrollBar()->setValue(t->verticalScrollBar()->value() + l);
                return "1";
            }
            case 0xD3: {                                                                          // EM_SETMARGINS, as for one line; the viewport's margins here
                struct Vm : QPlainTextEdit { using QPlainTextEdit::setViewportMargins; using QPlainTextEdit::viewportMargins; };
                QMargins m = static_cast<Vm *>(t)->viewportMargins();
                if (w == 0xFFFF) m = QMargins();
                if (w & 1 && w != 0xFFFF) m.setLeft(l & 0xFFFF);
                if (w & 2 && w != 0xFFFF) m.setRight((unsigned)l >> 16);
                static_cast<Vm *>(t)->setViewportMargins(m); return "0";
            }
            case 0xD4: { struct Vm : QPlainTextEdit { using QPlainTextEdit::viewportMargins; }; const QMargins m = static_cast<Vm *>(t)->viewportMargins(); return QString::number(m.right() * 65536 + m.left()); }   // EM_GETMARGINS
            case 0xB1: {                                   // EM_SETSEL (v0.23.0): Windows' positions count each line break as two (CR LF),
                const QString text = t->toPlainText();     // Qt's as one; -1 for the end ends at the last character, a start of -1 takes the selection away
                auto toQt = [&text](int win) {
                    if (win < 0) return (int)text.size();
                    int q = 0;
                    for (int n = 0; q < text.size() && n < win; ++q) n += text[q] == '\n' ? 2 : 1;
                    return q;
                };
                QTextCursor cur = t->textCursor();
                if (w < 0) cur.clearSelection();
                else { cur.setPosition(toQt(w)); cur.setPosition(toQt(l), QTextCursor::KeepAnchor); }
                t->setTextCursor(cur);
                return "1";
            }
            }
        }
        if (auto *lw = qobject_cast<QListWidget *>(c.main)) {
            struct ByProgram {                            // v0.21.0: a change the program makes sends no LBN_SELCHANGE, as Windows' LB_SETCURSEL and the page
                QObject *o; explicit ByProgram(QObject *x) : o(x) { o->setProperty("oodByProgram", true); }
                ~ByProgram() { o->setProperty("oodByProgram", QVariant()); }
            } byProgram(lw);
            switch (msg) {
            case 0x182: if (w < 0 || w >= lw->count()) return "-1"; delete lw->takeItem(w); return QString::number(lw->count());
            case 0x184: lw->clear(); return "0";
            case 0x185: if (l < 0) { for (int i = 0; i < lw->count(); ++i) lw->item(i)->setSelected(w != 0); }
                        else if (lw->item(l)) lw->item(l)->setSelected(w != 0);
                        return "0";
            case 0x186: lw->setCurrentRow(w); return QString::number(lw->currentRow());
            case 0x187: return lw->item(w) && lw->item(w)->isSelected() ? "1" : "0";
            case 0x188: return QString::number(lw->currentRow());
            case 0x18B: return QString::number(lw->count());
            case 0x190: return QString::number(lw->selectedItems().size());
            case 0x18E: return "0";
            case 0x19B: case 0x183: {                     // LB_SELITEMRANGE (w select or not, l first low word to last high) and LB_SELITEMRANGEEX (w first, l last; first > last deselects) (v0.29.0)
                if (lw->selectionMode() != QAbstractItemView::MultiSelection && lw->selectionMode() != QAbstractItemView::ExtendedSelection) return "-1";
                int a = msg == 0x19B ? (l & 0xFFFF) : w, b = msg == 0x19B ? (int)((unsigned)l >> 16) : l;
                const bool on = msg == 0x19B ? w != 0 : a <= b;
                if (a > b) std::swap(a, b);
                for (int i = std::max(0, a); i <= b && i < lw->count(); ++i) lw->item(i)->setSelected(on);
                return "0";
            }
            case 0x195: lw->setProperty("oodColW", w); return "0";       // LB_SETCOLUMNWIDTH: kept; the list shows one column
            case 0x1A0: {                                 // LB_SETITEMHEIGHT (v0.20.0, as oodialog-wasm v0.35.1)
                const int h = std::max(1, (int)l);
                lw->setProperty("oodItemH", h); lw->setStyleSheet(QString("QListWidget::item { height: %1px; }").arg(h)); return "0";
            }
            case 0x1A1: {                                 // LB_GETITEMHEIGHT: a row's height in pixels (upstream's customizeToolBar divides by it)
                if (lw->property("oodItemH").isValid()) return QString::number(lw->property("oodItemH").toInt());
                const int h = lw->count() ? lw->sizeHintForRow(0) : 0;
                return QString::number(h > 0 ? h : lw->fontMetrics().height() + 2);
            }
            }
        }
        if (auto *cb = qobject_cast<QComboBox *>(c.main)) {
            switch (msg) {
            case 0x144: if (w < 0 || w >= cb->count()) return "-1"; cb->removeItem(w); return QString::number(cb->count());
            case 0x146: return QString::number(cb->count());
            case 0x147: return QString::number(cb->currentIndex());
            case 0x14B: cb->clear(); if (cb->isEditable()) cb->setEditText(""); return "0";
            case 0x14E: cb->setCurrentIndex(w); return QString::number(cb->currentIndex());
            case 0x14F: if (w) cb->showPopup(); return "1";
            case 0x157: return "0";
            case 0x15B: { const int r = cb->view()->isVisible() ? cb->view()->indexAt(QPoint(1, 1)).row() : 0; return QString::number(std::max(0, r)); }   // CB_GETTOPINDEX (v0.29.0)
            case 0x15D: return QString::number(cb->property("oodHext").toInt());                                     // CB_GETHORIZONTALEXTENT
            case 0x15E: cb->setProperty("oodHext", w); cb->view()->setMinimumWidth(w); return "0";                   // CB_SETHORIZONTALEXTENT: the list as wide
            }
        }
        if (auto *p = qobject_cast<QProgressBar *>(c.main)) {
            switch (msg) {
            case 0x402: { const int old = p->value(); p->setValue(w); return QString::number(old); }   // PBM_SETPOS
            case 0x408: return QString::number(p->value());                                         // PBM_GETPOS
            }
        }
        return "0";
    }
    if (name == "op") {                                   // key, id, name, a, b, c
        Dlg *d = dialog(arg(0)); if (!d) return "";
        const int id = arg(1).toInt();
        const QString op = arg(2), oa = arg(3), ob = arg(4);
        if (op.startsWith("tip.")) return tipOp(d, id, op.mid(4), oa, ob);   // (a tool tip's ID is not a control's)
        Ctl *c = nullptr;
        if (id != 0) {
            auto it = d->ctrls.find(id);
            if (it == d->ctrls.end()) return op == "exists" ? "0" : "";
            c = &it->second;
        }
        QWidget *el = c ? c->el : (QWidget *)d->win, *m = c ? c->main : (QWidget *)d->win;
        const QString oc = arg(5);
        if (op == "editCancel") {                         // v0.33.0: the BEGINEDIT handler said no: the edit goes, and no ENDEDIT
            QTreeWidget *tw = c ? (c->lv ? c->lv->w : c->tv ? c->tv->w : nullptr) : nullptr;
            if (ItemEvents *ie = tw ? itemEventsOf(tw) : nullptr) ie->end(false, true);
            return "1";
        }
        if (op == "icons") {                              // v0.30.0: one of the control's image lists; a = JSON rows of [image, x, y, w, h] or "", b = NORMAL SMALL STATE
            if (!c) return "0";
            std::shared_ptr<IconLists> il = c->lv ? c->lv->il : c->tv ? c->tv->il : c->tab ? c->tab->il : c->tb ? c->tb->il : nullptr;
            if (!il) {                                    // a push button's list (BCM_SETIMAGELIST; v0.19.0, by state from v0.21.0 as the page's v0.36.0)
                auto *pb = qobject_cast<QPushButton *>(c->main);
                if (!pb || (!ob.isEmpty() && ob != "NORMAL")) return "1";
                std::vector<IconCell> cells;
                for (const QJsonValue &v : QJsonDocument::fromJson(oa.toUtf8()).array()) {
                    const QJsonArray r = v.toArray();
                    const IconCell cell{r.at(0).toString(), r.at(1).toInt(), r.at(2).toInt(), r.at(3).toInt(), r.at(4).toInt(), r.at(5).toString()};
                    if (images.count(cell.image)) cells.push_back(cell);
                }
                BtnPics::on(pb, cells);
                return "1";
            }
            const QString which = ob.isEmpty() ? "NORMAL" : ob;
            if (oa.isEmpty()) il->lists.erase(which);
            else {
                std::vector<IconCell> cells;
                for (const QJsonValue &v : QJsonDocument::fromJson(oa.toUtf8()).array()) {
                    const QJsonArray r = v.toArray();
                    cells.push_back(IconCell{r.at(0).toString(), r.at(1).toInt(), r.at(2).toInt(), r.at(3).toInt(), r.at(4).toInt(), r.at(5).toString()});
                }
                il->lists[which] = cells;
            }
            if (c->lv) lvLater(c->lv, d->fx); else if (c->tv) tvLater(c->tv); else if (c->tab) tabRender(*c->tab); else tbRender(d, c->tb);
            return "1";
        }
        if (c && c->lv && op.startsWith("lv.")) return lvOp(d, id, c->lv, op.mid(3), oa, ob, oc);
        if (c && c->tv && op.startsWith("tv.")) return tvOp(d, id, c->tv, op.mid(3), oa, ob, oc);
        if (c && c->tab && op.startsWith("tab.")) return tabOp(d, c->tab, op.mid(4), oa, ob);
        if (c && c->mc && op.startsWith("mc.")) return mcOp(d, id, *c->mc, op.mid(3), oa, ob);
        if (c && c->stb && op == "sb.simple") {             // v0.29.0: SBN_SIMPLEMODECHANGE when the mode changes
            const bool was = c->stb->simple;
            const QString r = stbOp(*c->stb, "simple", oa, ob);
            if (was != c->stb->simple) note(d, id, "SIMPLEMODECHANGE", "");
            return r;
        }
        if (c && c->stb && op.startsWith("sb.")) return stbOp(*c->stb, op.mid(3), oa, ob);
        if (c && c->tb && op.startsWith("tb.")) return tbOp(d, id, c->tb, op.mid(3), oa, ob, oc);
        if (c && c->rb && op.startsWith("rb.")) return rbOp(d, *c->rb, op.mid(3), oa, ob);
        if (c && (c->lv || c->tv) && op.startsWith("cd.")) return cdOp(d, id, *c, op.mid(3), oa);
        if (c && op == "isDropList") { auto *cb = qobject_cast<QComboBox *>(m); return cb && !cb->isEditable() ? "1" : "0"; }
        if (op == "ra.init") return raInit(d, oa);
        if (op == "ra.page") { if (!c || !c->tab) return "0"; c->tab->raPages.push_back(oa.toInt()); return "1"; }   // pagedTab
        if (op == "ra.limits") { if (!d->ra) return "0"; raLimits(d, QJsonDocument::fromJson(("[" + oa + "]").toUtf8()).array()[0], QJsonDocument::fromJson(("[" + ob + "]").toUtf8()).array()[0]); return "1"; }
        if (OodDtp *p = dtpOf(c); p && op.startsWith("dtp.")) {   // v0.19.0, as the page's ops (oodialog-wasm v0.34.0)
            auto when = [](const QString &v) { QDateTime t = QDateTime::fromString(v.left(19), "yyyy-MM-ddTHH:mm:ss"); if (!t.isValid()) t = QDateTime(QDate::fromString(v.left(10), Qt::ISODate), QTime(0, 0)); return t; };
            if (op == "dtp.get") return OodDtp::iso(p->date);
            if (op == "dtp.set") { p->program(when(oa)); return "1"; }
            if (op == "dtp.range") { p->dmin = oa; p->dmax = ob; p->date = p->clamp(p->date); p->update(); p->ask(); return "1"; }
            if (op == "dtp.getRange") return p->dmin + FS + p->dmax;
            if (op == "dtp.format") { p->format(oa); return "1"; }
            if (op == "dtp.cb") { p->cb[oa] = ob; p->update(); return "1"; }             // the text of a callback field (FORMAT)
            if (op == "dtp.cbSize") { p->cbSize[oa] = (int)ob.toDouble(); p->update(); return "1"; }   // its width (FORMATQUERY)
            if (op == "dtp.setUser") { if (oa == "NONE") p->none(true); else { const QDateTime t = when(oa); if (t.isValid()) p->user(t); } return "1"; }   // the answer to WMKEYDOWN or USERSTRING
            if (op == "dtp.valid") return p->showNone && !p->valid ? "0" : "1";
            if (op == "dtp.none") { p->none(false); return "1"; }
            if (op == "dtp.close") { p->drop(false); return "1"; }
        }
        if (c && op == "ud.range") return QString::number(c->lo) + " " + QString::number(c->hi);
        if (c && op == "ud.accel") {                      // v0.21.0: "seconds increment;..." rows
            std::vector<std::pair<int, int>> rows;
            for (const QString &r : oa.split(';', Qt::SkipEmptyParts)) { const QStringList q = r.split(' ', Qt::SkipEmptyParts); if (q.size() >= 2) rows.push_back({q[0].toInt(), q[1].toInt()}); }
            if (!rows.empty()) c->accel = rows;
            return "1";
        }
        if (c && op == "ilAlign") {                       // v0.21.0: where a push button's picture goes (LEFT RIGHT TOP BOTTOM CENTER) and its margins "l t r b"
            if (auto *pb = qobject_cast<QPushButton *>(c->main)) { pb->setProperty("oodIlAlign", oa); pb->setProperty("oodIlMargin", ob); pb->update(); }
            return "1";
        }
        if (c && op == "ud.buddy") { const int old = c->buddy; if (!oa.isEmpty()) c->buddy = oa.toInt(); return QString::number(old); }
        if (op == "pointFont") {                          // name, points, style letters B I U
            QFont f(oa);
            f.setPixelSize(std::max(1, qRound(ob.toDouble() * 96 / 72)));
            f.setStyleStrategy(QFont::PreferNoShaping);   // (v0.23.0) no ligatures, as GDI
            f.setBold(oc.contains('B')); f.setItalic(oc.contains('I')); f.setUnderline(oc.contains('U'));
            m->setFont(f);
            return "1";
        }
        if (op == "color") {                              // background, foreground as #rrggbb; empty leaves one as it is
            if (!c) m = d->client;                        // (a dialog's colour is its client area's, v0.21.0)
            QPalette p = m->palette();
            if (!oa.isEmpty()) { p.setColor(QPalette::Window, cssColor(oa)); p.setColor(QPalette::Base, cssColor(oa)); p.setColor(QPalette::Button, cssColor(oa)); m->setAutoFillBackground(true); }
            if (!ob.isEmpty()) { p.setColor(QPalette::WindowText, cssColor(ob)); p.setColor(QPalette::Text, cssColor(ob)); p.setColor(QPalette::ButtonText, cssColor(ob)); }
            m->setPalette(p);
            return "1";
        }
        if (c && op == "image") {                         // a static's image; STRETCH fills the control
            auto *l = qobject_cast<QLabel *>(m);
            auto it = images.find(oa);
            QPixmap px = it == images.end() ? QPixmap() : it->second.second;
            if (l && svgImages.count(oa)) { const QPixmap sharp = svgAt(oa, std::max(16, std::min(l->width(), l->height()))); if (!sharp.isNull()) px = sharp; }   // an SVG drawn at the control's size (v0.26.0)
            if (l) { l->setScaledContents(ob == "STRETCH"); l->setPixmap(px); }
            c->bmp = it == images.end() ? QString() : oa;
            return it == images.end() ? "0" : "1";
        }
        if (c && op == "bitmap") {                        // installBitmapButton: normal, focused|selected|disabled, style
            auto *b = qobject_cast<QPushButton *>(m);
            auto it = images.find(oa);
            if (!b || it == images.end()) return "1";
            c->bmp = oa; c->bmpDis = ob.split(FS).value(2); c->bmpStretch = has(oc, "STRETCH");
            b->setText(QString());
            if (!has(oc, "FRAME")) b->setFlat(true);
            b->setProperty("oodBmp", true);
            bmpPaint(*c);
            return "1";
        }
        if (c && op == "bitmapPos") {                     // setBitmapPosition: the picture's top left within the button
            c->bmpX = oa.toInt(); c->bmpY = ob.toInt(); c->bmpAt = true;
            bmpPaint(*c);
            return "1";
        }
        if (op == "backdrop") {                           // a picture behind the dialog or a control: TILE, STRETCH
            auto it = images.find(oa);
            if (it == images.end()) return "0";
            QWidget *t = c ? c->el : d->client;
            delete t->findChild<QObject *>("oodBackdrop", Qt::FindDirectChildrenOnly);
            new Backdrop(t, it->second.second, has(ob, "TILE"));
            return "1";
        }
        if (op == "mouseSub") {                           // connect one mouse event of the dialog (id 0) or a control
            QWidget *host = mouseHostOf(d, id);
            if (!host) return "0";
            mouseHosts[host] = {d, id};
            d->mouseSubs.insert(QString::number(id) + "." + oa);
            if (oa == "MOUSEMOVE" || oa == "MOUSEHOVER") {   // moves with no button down reach a widget only when it tracks them
                host->setMouseTracking(true);
                for (auto *k : host->findChildren<QWidget *>()) k->setMouseTracking(true);
            }
            return "1";
        }
        if (op == "mouse") return mouseOp(d, id, oa, ob);
        if (op == "gdi") return gdi(d, c, oa, ob.split(FS), oc.split(FS));
        if (op == "tip") { el->setToolTip(oa); return "1"; }
        if (op == "exists") return "1";
        if (op == "kind") return c ? c->kind : "DIALOG";
        if (op == "getText") {
            if (!c) return d->win->windowTitle();
            if (c->stb) return c->stb->parts[0].text;      // (a status bar: its first part)
            if (auto *e = qobject_cast<QLineEdit *>(m)) return e->text();
            if (auto *t = qobject_cast<QPlainTextEdit *>(m)) return t->toPlainText().replace("\n", "\r\n");
            if (auto *cb = qobject_cast<QComboBox *>(m)) return cb->currentText();
            if (auto *lw = qobject_cast<QListWidget *>(m)) return lw->currentItem() ? lw->currentItem()->text() : "";
            return c->rawText;
        }
        if (op == "setText") {
            if (!c) { d->win->setWindowTitle(oa); return "1"; }
            if (c->stb) { c->stb->parts[0].text = oa; stbRender(*c->stb); return "1"; }   // (WM_SETTEXT of a status bar: its first part)
            if (auto *e = qobject_cast<QLineEdit *>(m)) { e->setText(oa); return "1"; }
            if (auto *t = qobject_cast<QPlainTextEdit *>(m)) { t->setProperty("oodByProgram", true); t->setPlainText(QString(oa).replace("\r\n", "\n")); t->setProperty("oodByProgram", QVariant()); return "1"; }
            if (auto *cb = qobject_cast<QComboBox *>(m)) { if (cb->isEditable()) cb->setEditText(oa); return "1"; }
            c->rawText = oa;
            if (auto *l = qobject_cast<QLabel *>(m)) l->setText(plain(oa));
            else if (auto *b = qobject_cast<QAbstractButton *>(m)) b->setText(oa);
            else if (auto *g = qobject_cast<QGroupBox *>(m)) g->setTitle(plain(oa));
            return "1";
        }
        if (op == "show") { el->show(); return "1"; }
        if (op == "hide") { el->hide(); return "1"; }
        if (op == "reposition") {                         // v0.29.0: DM_REPOSITION, a dialog partly off the screen comes back on it (the page: off the page)
            if (c || !d->win->isWindow()) return "0";
            QScreen *sc = d->win->screen() ? d->win->screen() : QGuiApplication::primaryScreen();
            if (!sc) return "0";
            const QRect av = sc->availableGeometry(), fr = d->win->frameGeometry();
            QPoint at = fr.topLeft();
            if (fr.right() > av.right()) at.rx() -= fr.right() - av.right();
            if (fr.bottom() > av.bottom()) at.ry() -= fr.bottom() - av.bottom();
            at.setX(std::max(at.x(), av.left())); at.setY(std::max(at.y(), av.top()));
            if (at != fr.topLeft()) d->win->move(at);
            return "0";
        }
        if (op == "isVisible") return el->isVisibleTo(el->parentWidget() ? el->parentWidget() : el) && !el->isHidden() ? "1" : "0";
        if (op == "enable") { m->setEnabled(oa != "0"); return "1"; }
        if (op == "isEnabled") return m->isEnabled() ? "1" : "0";
        if (op == "focus") { m->setFocus(); return "1"; }
        if (op == "focusId") {
            QWidget *f = d->win->focusWidget();
            for (int cid : d->order) if (d->ctrls[cid].main == f) return QString::number(cid);
            return "0";
        }
        if (op == "rect") { const QRect r(el->mapToGlobal(QPoint(0, 0)), el->size()); return QString("%1 %2 %3 %4").arg(r.left()).arg(r.top()).arg(r.right() + 1).arg(r.bottom() + 1); }
        if (op == "clientRect") { QWidget *w = c ? el : d->client; return QString("0 0 %1 %2").arg(w->width()).arg(w->height()); }
        if (op == "dropFiles") {                         // v0.24.0: connectDropFiles (1) and disconnectDropFiles (0) on a live dialog
            if (oa.toInt()) { d->subs.insert("0.DROPFILES"); dropAccept(d); }
            else d->subs.erase("0.DROPFILES");
            return "1";
        }
        if (op == "origin") { const QPoint p = d->client->mapToGlobal(QPoint(0, 0)); return QString("%1 %2").arg(p.x()).arg(p.y()); }
        if (op == "move") {                               // a child of another control (setParent): in that one's client area
            QPoint at(oa.toInt(), ob.toInt());
            if (c && c->parentCtl) if (auto p = d->ctrls.find(c->parentCtl); p != d->ctrls.end()) at += clientOrigin(p->second.el);
            el->move(at);
            return "1";
        }
        if (op == "sizing") {                             // v0.20.0 (the page's v0.35.0): the answer to RESIZING, the whole window's "l t r b"
            if (c) return "0";
            const QStringList q = oa.split(' ', Qt::SkipEmptyParts);
            if (q.size() < 4) return "0";
            const QSize fm = d->win->frameGeometry().size() - d->win->size();   // the window manager's frame
            d->win->move(q[0].toInt(), q[1].toInt());
            d->win->resize(std::max(1, q[2].toInt() - q[0].toInt() - fm.width()), std::max(1, q[3].toInt() - q[1].toInt() - fm.height()));
            return "1";
        }
        if (op == "size") {                               // a drop-down combo keeps its own height (cy is its list's)
            if (!c) {                                     // v0.45.0: the window with its inside.  Before, a dialog made smaller kept its window, and one with a
                const int w = oa.toInt(), whole = ob.toInt();   //   sizing border could not be sized by the user after the program had sized it
                const int above = !d->menuBar || d->menuBar->isHidden() ? 0 : d->shown ? d->win->height() - d->client->height() : d->menuBar->sizeHint().height();
                const int h = std::max(1, whole - above);      // (the size is the whole window's, its menu bar with it, as on Windows and as getRealSize answers)
                if (!has(d->opts, "THICKFRAME") || !d->win->isWindow()) d->client->setFixedSize(w, h);
                if (d->win->layout()) d->win->layout()->activate();   // (the window's least size follows at once)
                d->win->resize(w, whole);
                if (!d->shown) d->client->resize(w, h);   // (a layout works only on a shown window)
                return "1";
            }
            const bool dropDown = c->kind == "COMBO" && !has(c->opts, "SIMPLE");
            el->resize(oa.toInt(), dropDown ? el->height() : ob.toInt());
            return "1";
        }
        if (c && op == "setParent") {                    // SetParent(): shown on, and placed in, another control
            if (!d->ctrls.count(oa.toInt())) return "0";
            c->parentCtl = oa.toInt();
            el->raise();
            return "1";
        }
        if (c && op == "grandChild") {
            QWidget *keys = c->main;                      // an editable combo box keeps the focus and passes keys to its edit
            if (!keys->property("oodGrandChild").toBool()) {
                keys->setProperty("oodGrandChild", true);
                keys->installEventFilter(new GrandChild(d, id, oa == "1", keys));
            }
            return "1";
        }
        if (c && op == "tabStops") {                      // LB_SETTABSTOPS, in pixels
            auto *lw = qobject_cast<QListWidget *>(m);
            if (!lw) return "0";
            QList<int> s; for (const QString &t : oa.split(' ', Qt::SkipEmptyParts)) s << t.toInt();
            std::sort(s.begin(), s.end());
            c->tabStops = s;
            auto *dl = dynamic_cast<TabStopDelegate *>(lw->itemDelegate());
            if (!dl) { dl = new TabStopDelegate(lw); lw->setItemDelegate(dl); }
            dl->stops = s;
            lw->viewport()->update();
            return "1";
        }
        if (op == "closeBox") { d->noClose = oa == "0"; return "1"; }
        if (op == "top") { d->win->raise(); d->win->setProperty("oodZ", ++dialogZ); return "1"; }
        if (op == "default") {
            if (auto old = d->ctrls.find(d->defId); old != d->ctrls.end()) if (auto *b = qobject_cast<QPushButton *>(old->second.main)) b->setDefault(false);
            d->defId = oa.toInt();
            if (auto nw = d->ctrls.find(d->defId); nw != d->ctrls.end()) if (auto *b = qobject_cast<QPushButton *>(nw->second.main)) b->setDefault(true);
            return "1";
        }
        if (op == "textSize") { const QSize s = QFontMetrics(m->font()).size(0, oa); return QString("%1 %2").arg(s.width()).arg(s.height()); }
        if (op == "sel") { if (auto *e = qobject_cast<QLineEdit *>(m)) { const int s = e->selectionStart() < 0 ? e->cursorPosition() : e->selectionStart(); return QString("%1 %2").arg(s + 1).arg(s + e->selectedText().size() + 1); } return "1 1"; }
        if (op == "replaceSel") { if (auto *e = qobject_cast<QLineEdit *>(m)) { e->insert(oa); c->modified = true; } return "1"; }
        if (op == "line") { if (auto *t = qobject_cast<QPlainTextEdit *>(m)) return t->toPlainText().split('\n').value(oa.toInt() - 1); if (auto *e = qobject_cast<QLineEdit *>(m)) return oa == "1" ? e->text() : ""; return ""; }
        if (op == "cue") { if (auto *e = qobject_cast<QLineEdit *>(m)) e->setPlaceholderText(oa); return "1"; }
        // v0.21.0: the edit's cue and lines, a control's tab stop, an item's lasting number, padding, row height
        if (c && c->kind == "SCROLLBAR" && op.startsWith("sb.")) {   // v0.24.0: the program owns the thumb's place
            auto *sb = qobject_cast<QScrollBar *>(m);
            if (!sb) return "0";
            const int pos = sb->property("oodPos").toInt();
            if (op == "sb.range") {
                QSignalBlocker hush(sb);
                sb->setRange(oa.toInt(), ob.toInt());
                sb->setPageStep(std::max(1, (sb->maximum() - sb->minimum()) / 10));   // (the thumb's size only: the program says how far a page goes)
                const int np = std::clamp(pos, sb->minimum(), std::max(sb->minimum(), sb->maximum()));
                sb->setProperty("oodPos", np); sb->setValue(np); return "1";
            }
            if (op == "sb.getRange") return QString::number(sb->minimum()) + " " + QString::number(sb->maximum());
            if (op == "sb.pos") {
                const int np = std::clamp(oa.toInt(), sb->minimum(), std::max(sb->minimum(), sb->maximum()));
                sb->setProperty("oodPos", np);
                if (!sb->isSliderDown()) { QSignalBlocker hush(sb); sb->setValue(np); }   // (while the thumb is dragged it follows the pointer)
                return "1";
            }
            if (op == "sb.getPos") return QString::number(pos);
            return "";
        }
        if (op == "scrollPos") {                          // v0.24.0: H or V, [new]: answers the place, or the place before
            QAbstractScrollArea *area = c ? qobject_cast<QAbstractScrollArea *>(c->kind == "EDIT" ? m : c->el) : nullptr;
            if (!area && c) area = qobject_cast<QAbstractScrollArea *>(m);
            if (!area) return "0";
            QScrollBar *bar = oa == "H" ? area->horizontalScrollBar() : area->verticalScrollBar();
            const int old = bar->value();
            if (!ob.isEmpty()) bar->setValue(ob.toInt());
            return QString::number(old);
        }
        if (op == "idealSize") {                          // v0.24.0: the size the content wants, "w h"
            const QSize z = (c ? c->el : static_cast<QWidget *>(d->win))->sizeHint();
            return QString::number(z.width()) + " " + QString::number(z.height());
        }
        if (op == "optAt") {                              // v0.24.0: the item nearest a point of a list box, and is the point in it: "index inside"
            auto *lw = qobject_cast<QListWidget *>(m);
            const QPoint at(oa.toInt(), ob.toInt());
            const int inside = QRect(QPoint(0, 0), m->size()).contains(at) ? 1 : 0;
            if (!lw) return "-1 " + QString::number(inside);
            const QPoint vp = lw->viewport()->mapFrom(lw, at);
            int best = -1, far = INT_MAX;
            for (int k = 0; k < lw->count(); ++k) {
                const QRect r = lw->visualItemRect(lw->item(k));
                if (r.height() <= 0 || lw->item(k)->isHidden()) continue;
                const int dist = vp.y() < r.top() ? r.top() - vp.y() : (vp.y() > r.bottom() ? vp.y() - r.bottom() : 0);
                if (dist < far) { far = dist; best = k; }
            }
            return QString::number(best) + " " + QString::number(inside);
        }
        if (op == "childAt") {                            // v0.24.0: the control at a point of the client area, 0 for none, '' outside it
            const QPoint at(oa.toInt(), ob.toInt());
            if (!d->client->rect().contains(at)) return "";
            for (auto k = d->order.rbegin(); k != d->order.rend(); ++k) {
                const Ctl &x = d->ctrls[*k];
                if (*k <= 0 || !x.el || !x.el->isVisible()) continue;
                const QRect r(x.el->mapTo(d->client, QPoint(0, 0)), x.el->size());
                if (r.contains(at)) return QString::number(*k);
            }
            return "0";
        }
        if (op == "gbAlign") {                            // v0.24.0: a group box's title, LEFT CENTER RIGHT
            auto *g = qobject_cast<QGroupBox *>(m);
            if (!g) return "0";
            g->setAlignment(oa == "RIGHT" ? Qt::AlignRight : oa == "CENTER" ? Qt::AlignHCenter : Qt::AlignLeft);
            return "1";
        }
        if (op == "getCue") { auto *e = qobject_cast<QLineEdit *>(m); return e ? e->placeholderText() : QString(); }
        if (op == "tabStop") { if (!c) return "0"; m->setFocusPolicy(oa == "1" ? Qt::StrongFocus : Qt::ClickFocus); return "1"; }
        if (op == "optUid") {                             // an item of a combo or list box, however it moves: its number, made on first ask
            static const int UID = Qt::UserRole + 7;
            auto give = [&](auto *w, auto *item) -> QString {
                if (!item) return "0";
                QVariant v = item->data(UID);
                if (!v.isValid()) { const int n = w->property("oodOptUid").toInt() + 1; w->setProperty("oodOptUid", n); item->setData(UID, n); v = n; }
                return QString::number(v.toInt());
            };
            if (auto *lw = qobject_cast<QListWidget *>(m)) return give(lw, lw->item(oa.toInt()));
            if (auto *cb = qobject_cast<QComboBox *>(m)) {
                const int i = oa.toInt();
                if (i < 0 || i >= cb->count()) return "0";
                QVariant v = cb->itemData(i, UID);
                if (!v.isValid()) { const int n = cb->property("oodOptUid").toInt() + 1; cb->setProperty("oodOptUid", n); cb->setItemData(i, n, UID); v = n; }
                return QString::number(v.toInt());
            }
            return "0";
        }
        if (op == "lineOf" || op == "lineStart" || op == "lineLen") {   // EM_LINEFROMCHAR, EM_LINEINDEX, EM_LINELENGTH
            QString text; int caret = 0;
            if (auto *t = qobject_cast<QPlainTextEdit *>(m)) { text = t->toPlainText(); caret = t->textCursor().selectionStart(); }
            else if (auto *e = qobject_cast<QLineEdit *>(m)) { text = e->text(); caret = e->hasSelectedText() ? e->selectionStart() : e->cursorPosition(); }
            const QStringList ls = text.split('\n');
            const bool none = oa.isEmpty() || oa.toInt() < 0;
            if (op == "lineOf") { const int at = none ? caret : oa.toInt(); return QString::number(text.left(at).count('\n')); }
            const int n = none ? text.left(caret).count('\n') : oa.toInt();
            if (op == "lineLen") return n < ls.size() ? QString::number(ls[n].size()) : "0";
            if (n >= ls.size()) return "-1";
            int at = 0; for (int k = 0; k < n; ++k) at += ls[k].size() + 1;
            return QString::number(at);
        }
        if (op == "tabSize") { if (auto *t = qobject_cast<QPlainTextEdit *>(m)) t->setTabStopDistance(std::max(1, oa.toInt()) * QFontMetricsF(t->font()).horizontalAdvance(' ')); return "1"; }
        if (op == "pad") {                                // a control's or the client area's padding, l t r b in pixels
            QWidget *t = c ? c->el : d->client;
            if (!oa.isEmpty()) {                          // given as CSS's padding: top right bottom left, with its rules for fewer values
                const QStringList v = oa.split(' ', Qt::SkipEmptyParts);
                const int top = v.value(0).toInt(), right = v.value(1, v.value(0)).toInt(), bottom = v.value(2, v.value(0)).toInt(), left = v.value(3, v.value(1, v.value(0))).toInt();
                t->setContentsMargins(left, top, right, bottom);
            }
            const QMargins g = t->contentsMargins();
            return QString("%1 %2 %3 %4").arg(g.left()).arg(g.top()).arg(g.right()).arg(g.bottom());
        }
        if (op == "rowHeight") {                          // a row of a list-view, tree-view or list box
            if (auto *v = qobject_cast<QAbstractItemView *>(m)) { const int h = v->sizeHintForRow(0); return QString::number(h > 0 ? h : 16); }
            return "16";
        }
        auto *lw = qobject_cast<QListWidget *>(m);
        auto *cb = qobject_cast<QComboBox *>(m);
        if (op == "add" || op == "insert") {
            const QString text = op == "add" ? oa : ob;
            int at = op == "add" ? -1 : oa.toInt();
            const bool sorted = op == "add" && m->property("oodSort").toBool();
            if (sorted && (lw || cb)) {                   // v0.42.0, CBS_SORT and LBS_SORT: after the last item not above it, case apart, as the page
                const int n = lw ? lw->count() : cb->count();
                for (at = 0; at < n && sortCompare(lw ? lw->item(at)->text() : cb->itemText(at), text) <= 0; ++at) {}
            }
            if (lw) { if (at < 0 || at >= lw->count()) { lw->addItem(text); return QString::number(sorted ? lw->count() - 1 : lw->row(lw->findItems(text, Qt::MatchExactly).value(0))); } lw->insertItem(at, text); return QString::number(at); }
            if (cb) {
                // Qt makes the first item added the current one.  Windows leaves an editable combo's edit as it
                // was, and so does the page's datalist input; a drop-down list keeps Qt's way, as the page's <select> does.
                const int was = cb->currentIndex();
                const QString edit = cb->currentText();
                QSignalBlocker hush(cb);
                int r;
                if (at < 0 || at >= cb->count()) { cb->addItem(text); r = sorted ? cb->count() - 1 : cb->findText(text); } else { cb->insertItem(at, text); r = at; }
                if (was < 0 && cb->isEditable()) { cb->setCurrentIndex(-1); cb->setEditText(edit); }
                return QString::number(r);
            }
            return "-1";
        }
        if (op == "itemText") { const int i = oa.toInt(); if (lw) return lw->item(i) ? lw->item(i)->text() : ""; if (cb) return cb->itemText(i); return ""; }
        if (op == "find") {
            const bool exact = arg(5) == "1";
            const int start = ob.toInt();
            const int n = lw ? lw->count() : cb ? cb->count() : 0;
            for (int k = 1; k <= n; ++k) {
                const int i = (start + k + n) % n;
                const QString t = lw ? lw->item(i)->text() : cb->itemText(i);
                if (exact ? t.compare(oa, Qt::CaseInsensitive) == 0 : t.startsWith(oa, Qt::CaseInsensitive)) return QString::number(i);
            }
            return "-1";
        }
        if (op == "selItems") {
            QStringList out;
            if (lw) for (int i = 0; i < lw->count(); ++i) if (lw->item(i)->isSelected()) out << QString::number(i + 1);
            return out.join(' ');
        }
        if (op == "selectText") {
            if (lw) { auto items = lw->findItems(oa, Qt::MatchStartsWith); const int i = items.isEmpty() ? -1 : lw->row(items[0]); lw->setCurrentRow(i); return QString::number(i); }
            if (cb) { const int i = cb->findText(oa, Qt::MatchStartsWith); if (i >= 0) cb->setCurrentIndex(i); else if (cb->isEditable()) cb->setEditText(oa); return QString::number(i); }
            return "-1";
        }
        fprintf(stderr, "oodqt: op not implemented yet: %s\n", qPrintable(op));
        return "";
    }
    fprintf(stderr, "oodqt: message not implemented yet: %s\n", qPrintable(name));
    return "";
}

/*======================================================================*/
/* Steps player: the browser harness's .steps files, against Qt widgets */
/*======================================================================*/
struct Steps {
    QStringList lines;
    int at = 0;
    QElapsedTimer since;
    QString marked;                                       // v0.21.0: markvalue
    qint64 sleepUntil = -1;
    QString shots;
    QTimer timer;
    QTimer glide;                                         // v0.36.0: mouse glide, one move every 40 ms (oodialog-wasm v0.43.1's oodtest.py)
    QPointer<QWidget> glideTarget;
    QPoint glideFrom, glideTo;
    int glideN = 0, glideK = 0;
} *steps = nullptr;

QWidget *topDialog() {
    QWidget *best = nullptr;
    for (auto &kv : dialogs) if (kv.second->win->isVisible() && kv.second->win->isWindow()) best = kv.second->win;   // the newest visible window
    if (QWidget *m = QApplication::activeModalWidget()) if (m->objectName() == "ood-msgbox") return m;
    return best;
}

QString dtpViewText(QWidget *w);
QString widgetText(QWidget *w) {
    if (w && w->objectName() == "ood-dtp") return dtpViewText(w);
    if (auto *b = qobject_cast<QAbstractButton *>(w)) return plain(b->text());
    if (auto *l = qobject_cast<QLabel *>(w)) return l->text();
    if (auto *g = qobject_cast<QGroupBox *>(w)) return g->title();
    return QString();
}

/* Playwright text=X, unquoted: case-insensitive substring; an exact match is preferred. */
bool quoted(const QString &w) { return w.size() >= 2 && w.startsWith('"') && w.endsWith('"'); }
template <typename T, typename F> T matchText(const QList<T> &items, const QString &want, F text) {
    if (quoted(want)) { for (T i : items) if (text(i) == want.mid(1, want.size() - 2)) return i; return nullptr; }   // text="X": X exactly, as Playwright's
    if (want.size() > 2 && want.startsWith('/') && want.endsWith('/')) {   // v0.21.0: text=/RE/, a regular expression, as Playwright's
        const QRegularExpression re(want.mid(1, want.size() - 2));
        for (T i : items) if (re.match(text(i)).hasMatch()) return i;
        return nullptr;
    }
    for (T i : items) if (text(i) == want) return i;
    for (T i : items) if (text(i).contains(want, Qt::CaseInsensitive)) return i;
    const QString w = want.simplified();                  // v0.25.0: Playwright collapses white space ("EDGE  S R" finds "EDGE S R", "OPENED line_added" "OPENED  line_added")
    for (T i : items) if (text(i).simplified().contains(w, Qt::CaseInsensitive)) return i;
    return nullptr;
}

/* Selectors used by the .steps files:
 *   SCOPE >> text=TEXT   SCOPE input[.ood-edit]   SCOPE .ood-check input   SCOPE textarea   SCOPE select
 *   SCOPE .ood-static[:not(:empty)]
 * SCOPE is .ood-dlg (the newest visible dialog), .ood-msgbox, .ood-menubar or .ood-menu. */
QTreeWidgetItem *pendingItem = nullptr;               // the row or node a .ood-lv / .ood-tv selector found
int pendingCol = -1;                                   // the header a .ood-lv th selector found
bool pendingCheck = false;                             // the row's check box, not the row
struct { int kind = 0; int n = 0; QString s; } pendingDtp;   // a part of a date-time picker: 1 the Nth field, 2 a callback field, 3 a spin arrow, 4 the box, 5 a day of the calendar
int pendingCell = -1;                                  // the cell a .ood-lv tbody tr >> nth=R >> td >> nth=C selector found
int pendingTab = -1;                                   // the tab a .ood-tabbtn selector found

QWidget *scopeRoot = nullptr;                          // set while a .ood-child selector searches one child
QObject *find(const QString &selector, QString *why) {
    pendingCheck = false; pendingCell = -1;
    pendingItem = nullptr; pendingTab = -1; pendingCol = -1;   // set again by the selector that finds a row, node, tab or header
    pendingDtp = {};
    QString sel = selector.trimmed();
    if (sel == ".ood-top") {                              // v0.30.0: any window the program shows, a message box or a dialog (the sweep's word)
        for (QWidget *w : QApplication::topLevelWidgets()) if (w->isVisible() && w->objectName() == "ood-msgbox") return w;
        for (auto it = dialogs.rbegin(); it != dialogs.rend(); ++it) if (it->second->win->isVisible() && it->second->win->isWindow()) return it->second->win;
        *why = "no shown dialog or message box"; return nullptr;
    }
    // v0.44.0: a dialog by its title, as the page's tests name it: .ood-title >> text=X, and .ood-dlg:has(.ood-title:has-text("X")) [>>] REST
    QString title, inTitled;
    if (sel.startsWith(".ood-title >> text=")) title = sel.mid(19).trimmed();
    else if (QRegularExpressionMatch m = QRegularExpression(R"re(^\.ood-dlg:has\(\.ood-title:has-text\("([^"]*)"\)\)\s*(.*)$)re").match(sel); m.hasMatch()) { title = m.captured(1); inTitled = m.captured(2).trimmed(); }
    if (!title.isNull()) {
        for (auto it = dialogs.rbegin(); it != dialogs.rend(); ++it) {
            QWidget *win = it->second->win;
            if (!win->isVisible() || !win->isWindow() || !win->windowTitle().contains(title, Qt::CaseInsensitive)) continue;
            if (inTitled.isEmpty()) return win;
            scopeRoot = win;
            QObject *o = find(".ood-dlg " + inTitled, why);
            scopeRoot = nullptr;
            return o;
        }
        *why = "no shown dialog titled " + title; return nullptr;
    }
    if (sel.startsWith(".ood-dtp")) {                     // v0.19.0: the date-time picker and its parts, as the page's selectors
        QWidget *top = topDialog();
        if (sel == ".ood-dtp-parse") { for (auto *p : dtpsIn(top)) if (p->edit) return p->edit.data(); *why = "no picker's text is being edited"; return nullptr; }
        if (sel == ".ood-dtp-pop") { for (auto *p : dtpsIn(top)) if (p->pop) return p->pop; *why = "no calendar is open"; return nullptr; }
        if (QRegularExpressionMatch m = QRegularExpression(R"re(^\.ood-dtp-grid >> text="?(\d+)"?$)re").match(sel); m.hasMatch()) {
            for (auto *p : dtpsIn(top)) if (p->pop) { pendingDtp = {5, 0, m.captured(1)}; return p->pop; }
            *why = "no calendar is open"; return nullptr;
        }
        QRegularExpressionMatch m = QRegularExpression(R"re(^\.ood-dtp(?: >> nth=(\d+))?(?:(?: >>)? (.+))?$)re").match(sel);
        if (!m.hasMatch()) { *why = "not a date-time picker selector: " + sel; return nullptr; }
        const QList<OodDtp *> all = dtpsIn(top);
        const QString part = m.captured(2);
        const int nth = m.captured(1).isEmpty() ? -1 : m.captured(1).toInt();
        for (int k = 0; k < all.size(); ++k) {
            if (nth >= 0 && k != nth) continue;
            OodDtp *p = all[k];
            if (part.isEmpty()) return p;
            QRegularExpressionMatch q;
            if ((q = QRegularExpression(R"re(^\[data-cb="(X+)"\]$)re").match(part)).hasMatch()) { if (p->fieldOfCb(q.captured(1)) >= 0) { pendingDtp = {2, 0, q.captured(1)}; return p; } }
            else if ((q = QRegularExpression(R"(^\.ood-dtp-f(?: >> nth=(\d+))?$)").match(part)).hasMatch()) { if (q.captured(1).toInt() < (int)p->fields.size()) { pendingDtp = {1, q.captured(1).toInt(), QString()}; return p; } }
            else if ((q = QRegularExpression(R"(^\.ood-dtp-spin span(?: >> nth=(\d+))?$)").match(part)).hasMatch()) { if (p->spins()) { pendingDtp = {3, q.captured(1).toInt(), QString()}; return p; } }
            else if (part == ".ood-dtp-check") { if (p->box) { pendingDtp = {4, 0, QString()}; return p; } }
            else if (part == ".ood-dtp-view") return p;
            else { *why = "no such part of a date-time picker: " + part; return nullptr; }
        }
        *why = "no date-time picker for " + sel; return nullptr;
    }
    QString scope = sel.section(' ', 0, 0);
    QString rest = sel.section(' ', 1).trimmed();
    if (scope == ".ood-deliver") {                         // the standby printer's panel (v0.20.0); >> text=LABEL its buttons
        if (!deliverPanel || !deliverPanel->isVisible()) { *why = "no deliver panel"; return nullptr; }
        if (rest.startsWith(">>")) rest = rest.mid(2).trimmed();
        if (rest.isEmpty()) return deliverPanel;
        if (rest.startsWith("text=")) for (auto *b : deliverPanel->findChildren<QPushButton *>()) if (b->text() == rest.mid(5)) return b;
        *why = "nothing in the deliver panel is " + rest; return nullptr;
    }
    if (QRegularExpressionMatch m = QRegularExpression(R"re(^\.ood-child:has-text\("(.+)"\) input$)re").match(sel); m.hasMatch()) {   // the edit of the child dialog showing this text (v0.27.0)
        for (auto &e : dialogs) {
            QWidget *w = e.second->win;
            if (w->isWindow() || !w->isVisible()) continue;
            bool hasIt = false; for (auto *l : w->findChildren<QLabel *>()) if (l->isVisible() && l->text().contains(m.captured(1))) hasIt = true;
            if (!hasIt) continue;
            for (auto *ed : w->findChildren<QLineEdit *>()) if (ed->isVisible()) return ed;
        }
        *why = "no child dialog with an edit and " + m.captured(1); return nullptr;
    }
    if (scope == ".ood-labeledit") {                      // a list-view's or tree-view's label being edited (v0.33.0)
        for (QWidget *w : QApplication::allWidgets()) if (w->objectName() == "ood-labeledit" && w->isVisible()) return w;
        *why = "no label being edited"; return nullptr;
    }
    if (scope == ".ood-rb") {                              // a re-bar of the top dialog (v0.23.0): >> text=LABEL a button in it, "select" its combo box, "input" its edit
        QWidget *top = topDialog();
        for (QWidget *bar : top ? top->findChildren<QWidget *>("ood-rb") : QList<QWidget *>()) {
            if (!bar->isVisible()) continue;
            if (rest.startsWith(">>")) rest = rest.mid(2).trimmed();
            if (rest.isEmpty()) return bar;
            if (rest == "select") { if (auto *c = bar->findChild<QComboBox *>()) return c; }
            else if (rest == "input") { if (auto *e = bar->findChild<QLineEdit *>()) return e; }
            else if (rest.startsWith("text=")) {
                if (QAbstractButton *b = matchText(bar->findChildren<QAbstractButton *>(), rest.mid(5), [](QAbstractButton *x) { return x->text(); })) return b;
                if (QLabel *l = matchText(bar->findChildren<QLabel *>("ood-rbtext"), rest.mid(5), [](QLabel *x) { return x->text(); })) return l;
            }
        }
        *why = "no re-bar " + rest; return nullptr;
    }
    if (scope == ".ood-tb") {                              // a tool bar of the top dialog (v0.22.0); >> text=LABEL its buttons
        QWidget *top = topDialog();
        for (QWidget *bar : top ? top->findChildren<QWidget *>("ood-tb") : QList<QWidget *>()) {
            if (!bar->isVisible()) continue;
            if (rest.startsWith(">>")) rest = rest.mid(2).trimmed();
            if (rest.isEmpty()) return bar;
            if (rest.startsWith("text=")) if (QToolButton *b = matchText(bar->findChildren<QToolButton *>("ood-tbbtn"), rest.mid(5), [](QToolButton *x) { return x->text(); })) return b;
        }
        *why = "no tool bar button " + rest; return nullptr;
    }
    if (scope != ".ood-dlg" && scope != ".ood-child" && scope != ".ood-menubar" && scope != ".ood-menu" && scope != ".ood-mi" && scope != ".ood-msgbox") { rest = sel; scope = ".ood-dlg"; }
    if (rest.startsWith(">>")) rest = rest.mid(2).trimmed();
    if (scope == ".ood-dlg" && !scopeRoot) if (QRegularExpressionMatch m = QRegularExpression(R"(^nth=(\d+)(?: >> (.+))?$)").match(rest); m.hasMatch()) {
        int n = m.captured(1).toInt();                    // v0.20.0: .ood-dlg >> nth=N [>> REST]: the Nth shown top-level dialog, oldest first, as the page's order
        for (auto &kv : dialogs) {
            QWidget *win = kv.second->win;
            if (!win->isVisible() || !win->isWindow() || n-- > 0) continue;
            if (m.captured(2).isEmpty()) return win;
            scopeRoot = win;
            QObject *o = find(".ood-dlg " + m.captured(2), why);
            scopeRoot = nullptr;
            return o;
        }
        *why = "no shown dialog " + rest; return nullptr;
    }
    if (scope == ".ood-dlg" && !scopeRoot) {              // every shown dialog, the newest first, as the page's .ood-dlg elements
        QWidget *m = QApplication::activeModalWidget();
        if (!(m && m->objectName() == "ood-msgbox")) {
            for (auto it = dialogs.rbegin(); it != dialogs.rend(); ++it) {
                QWidget *win = it->second->win;
                if (!win->isVisible() || !win->isWindow()) continue;
                if (rest.isEmpty()) return win;               // the bare .ood-dlg: the newest shown dialog
                QString no;
                scopeRoot = win;
                QObject *o = find(".ood-dlg " + rest, &no);
                scopeRoot = nullptr;
                if (o) return o;
                *why = no;
            }
            if (why->isEmpty()) *why = "no visible dialog";
            return nullptr;
        }
    }
    if (scope == ".ood-child") {                           // the shown child dialogs, each searched as a dialog
        QWidget *top = topDialog();
        for (QWidget *ch : top ? top->findChildren<QWidget *>("ood-child") : QList<QWidget *>()) {
            if (!ch->isVisible()) continue;
            QString no;
            scopeRoot = ch;
            if (rest.isEmpty()) return ch;
            QObject *o = find(".ood-dlg " + rest, &no);
            scopeRoot = nullptr;
            if (o) return o;
        }
        *why = "no shown child dialog has " + rest; return nullptr;
    }
    QWidget *root = scopeRoot ? scopeRoot : topDialog();
    if (scope == ".ood-msgbox") {
        root = nullptr;
        for (QWidget *w : QApplication::topLevelWidgets()) if (w->objectName() == "ood-msgbox" && w->isVisible()) root = w;
        if (!root) { *why = "no message box"; return nullptr; }
    }
    if (scope == ".ood-menubar") {
        if (!root) { *why = "no dialog"; return nullptr; }
        auto *bar = root->findChild<QMenuBar *>("ood-menubar");
        if (!bar) { *why = "no menu bar"; return nullptr; }
        if (rest.startsWith("text=")) if (QAction *a = matchText(bar->actions(), rest.mid(5), [](QAction *x) { return plain(x->text()); })) return a;
        *why = "no menu bar item " + rest; return nullptr;
    }
    if (scope == ".ood-menu" || scope == ".ood-mi") {      // .ood-mi: the page's item of a pop-up menu (v0.25.0); here an item of the open QMenu
        for (QWidget *w : QApplication::topLevelWidgets()) if (auto *m = qobject_cast<QMenu *>(w)) if (m->isVisible())
            if (rest.startsWith("text=")) if (QAction *a = matchText(m->actions(), rest.mid(5), [](QAction *x) { return plain(x->text()); })) return a;
        *why = "no open menu item " + rest; return nullptr;
    }
    if (!root) { *why = "no visible dialog"; return nullptr; }
    if (rest.startsWith("button >> text=")) {             // v0.25.0: SCOPE button >> text=X, a push button by its text (OodFlowChart's tests)
        QList<QAbstractButton *> shown;
        for (QPushButton *b : root->findChildren<QPushButton *>()) if (b->isVisible()) shown << b;
        if (QAbstractButton *b = matchText(shown, rest.mid(15), [](QAbstractButton *x) { return plain(x->text()); })) return b;
        *why = "no button " + rest.mid(15); return nullptr;
    }
    if (QRegularExpressionMatch m = QRegularExpression(R"(^\.ood-lv tbody tr >> nth=(\d+)(?: >> td >> nth=(\d+))?$)").match(rest); m.hasMatch()) {
        for (auto *tw : root->findChildren<QTreeWidget *>("ood-lv")) {    // a row, or one cell of it, of the first list-view
            if (!tw->isVisible()) continue;
            const int row = m.captured(1).toInt();
            if (row >= tw->topLevelItemCount()) break;
            pendingItem = tw->topLevelItem(row);
            pendingCell = m.captured(2).isEmpty() ? -1 : m.captured(2).toInt();
            return tw;
        }
        *why = "no list-view row " + m.captured(1); return nullptr;
    }
    if (QRegularExpressionMatch m = QRegularExpression(R"(^\.(ood-[a-z]+) >> nth=(\d+)$)").match(rest); m.hasMatch() && m.captured(1) != "ood-c") {
        QList<QWidget *> shown;                           // the Nth of a kind, in the order the page has them
        for (auto *w : root->findChildren<QWidget *>(m.captured(1))) if (w->isVisible()) shown << w;
        const int n = m.captured(2).toInt();
        if (n < shown.size()) return shown[n];
        if (!shown.isEmpty()) { *why = "no ." + m.captured(1) + " number " + m.captured(2); return nullptr; }
        // (none by that name: a kind the candidates below know, as .ood-track; v0.21.0)
    }
    if (QRegularExpressionMatch m = QRegularExpression(R"(^\.ood-lv >> nth=(\d+) >> \.ood-lvchk >> nth=(\d+)$)").match(rest); m.hasMatch()) {
        QList<QTreeWidget *> shown;                       // v0.32.0, as the page's: the Nth list-view's Rth check box
        for (auto *tw : root->findChildren<QTreeWidget *>("ood-lv")) if (tw->isVisible()) shown << tw;
        const int n = m.captured(1).toInt(), row = m.captured(2).toInt();
        if (n < shown.size() && row < shown[n]->topLevelItemCount()) { pendingItem = shown[n]->topLevelItem(row); pendingCheck = true; return shown[n]; }
        *why = "no check box " + m.captured(2) + " in list-view " + m.captured(1); return nullptr;
    }
    if (QRegularExpressionMatch m = QRegularExpression(R"(^\.ood-lv tr:nth-child\((\d+)\)( \.ood-lvchk)?$)").match(rest); m.hasMatch()) {
        const int row = m.captured(1).toInt() - 1;
        for (auto *tw : root->findChildren<QTreeWidget *>("ood-lv")) {
            if (!tw->isVisible() || row < 0 || row >= tw->topLevelItemCount()) continue;
            pendingItem = tw->topLevelItem(row); pendingCheck = !m.captured(2).isEmpty();
            return tw;
        }
        *why = "no list-view row " + m.captured(1); return nullptr;
    }
    if (rest.startsWith(".ood-lv th")) {                  // a report view's column header
        const QString want = rest.section("text=", 1);
        pendingItem = nullptr; pendingTab = -1; pendingCol = -1;
        for (auto *tw : root->findChildren<QTreeWidget *>("ood-lv")) {
            if (!tw->isVisible() || tw->isHeaderHidden()) continue;
            QTreeWidgetItem *h = tw->headerItem();
            for (int k = 0; k < tw->columnCount(); ++k) if (h->text(k) == want) { pendingCol = k; return tw; }
            for (int k = 0; k < tw->columnCount(); ++k) if (h->text(k).contains(want, Qt::CaseInsensitive)) { pendingCol = k; return tw; }
        }
        *why = "no column header " + want; return nullptr;
    }
    if (QRegularExpressionMatch m = QRegularExpression(R"(^\.ood-c >> nth=(\d+)$)").match(rest); m.hasMatch()) {   // v0.21.0: the Nth shown control, in the order made, as the page's .ood-c elements
        for (auto &kv : dialogs) if (kv.second->win == root || kv.second->client == root) {
            int n = m.captured(1).toInt();
            for (int id : kv.second->order) { Ctl &c = kv.second->ctrls[id]; QWidget *w = c.main ? c.main : c.el; if (w && w->isVisible() && n-- == 0) return w; }
        }
        *why = "no control " + rest; return nullptr;
    }
    if (rest == ".ood-client" || rest == ".ood-title") {   // the client area; the title bar is outside the window, the player moves above it
        for (auto &kv : dialogs) if (kv.second->win == root) return rest == ".ood-client" ? kv.second->client : (QWidget *)kv.second->win;
        *why = "no dialog for " + rest; return nullptr;
    }
    if (rest.startsWith(".ood-mc")) {                     // a month calendar; -next and -prev its arrows, -foot its Today line
        for (auto *box : root->findChildren<QWidget *>("ood-mc")) {
            if (!box->isVisible()) continue;
            if (rest == ".ood-mc") return box;
            if (rest == ".ood-mc-title") {                // v0.29.0: the title: in the month view QCalendarWidget's month button
                QWidget *views = box->findChild<QWidget *>("ood-mc-views");
                if (views && views->isVisible()) return views->findChild<QWidget *>("ood-mc-title");
                if (QWidget *w = box->findChild<QWidget *>("qt_calendar_monthbutton")) return w;
            }
            if (QRegularExpressionMatch cm = QRegularExpression(R"(^\.ood-mc-cell(?: >> nth=(\d+))?$)").match(rest); cm.hasMatch()) {   // a cell of the year, decade or century view
                QList<QWidget *> cells;
                for (auto *b : box->findChildren<QToolButton *>("ood-mc-cell")) if (b->isVisible()) cells << b;
                std::sort(cells.begin(), cells.end(), [](QWidget *a, QWidget *b) { return a->y() != b->y() ? a->y() < b->y() : a->x() < b->x(); });
                const int n = cm.captured(1).toInt();
                if (n < cells.size()) return cells[n];
            }
            const char *name = rest == ".ood-mc-next" ? "qt_calendar_nextmonth" : rest == ".ood-mc-prev" ? "qt_calendar_prevmonth" : rest == ".ood-mc-foot" ? "ood-mc-foot" : "";
            if (QWidget *w = box->findChild<QWidget *>(name)) return w;
        }
        *why = "no month calendar part " + rest; return nullptr;
    }
    if (rest.startsWith(".ood-image")) {                  // a static image; " img" when it shows a picture
        for (auto *l : root->findChildren<QLabel *>("ood-image")) {
            if (!l->isVisible()) continue;
            if (!rest.contains(" img") || !l->pixmap().isNull()) return l;
        }
        *why = "no image shown"; return nullptr;
    }
    if (rest.startsWith("button.ood-bmp")) {              // a bitmap button with its picture
        for (auto *b : root->findChildren<QPushButton *>()) if (b->isVisible() && b->property("oodBmp").toBool()) return b;
        *why = "no bitmap button"; return nullptr;
    }
    if (rest.startsWith("button.ood-def")) {              // the default push button
        for (auto *b : root->findChildren<QPushButton *>()) if (b->isVisible() && b->isDefault()) return b;
        *why = "no default button"; return nullptr;
    }
    if (rest.startsWith("button:text-is(\"")) {           // a push button whose whole text is this
        const QString want = rest.section('"', 1, 1);
        for (auto *b : root->findChildren<QPushButton *>()) if (b->isVisible() && plain(b->text()) == want) return b;
        *why = "no button with exactly " + want; return nullptr;
    }
    if (rest.startsWith(".ood-lv") || rest.startsWith(".ood-tv") || rest.startsWith(".ood-tabbtn")) {
        QString want = rest.contains("text=") ? rest.section("text=", 1) : QString();
        if (want.endsWith(" >> nth=0")) want.chop(9);        // v0.44.0: the first match, which is what is given
        pendingItem = nullptr; pendingTab = -1; pendingCol = -1;
        if (rest.startsWith(".ood-tabbtn")) {
            for (auto *bar : root->findChildren<QTabBar *>("ood-tabstrip")) {
                if (!bar->isVisible()) continue;
                QList<int> idx; for (int k = 0; k < bar->count(); ++k) idx << k;
                if (quoted(want)) {                           // text="X": the tab named X exactly (v0.23.0)
                    for (int k : idx) if (plain(bar->tabText(k)) == want.mid(1, want.size() - 2)) { pendingTab = k; return bar; }
                    continue;
                }
                for (int k : idx) if (plain(bar->tabText(k)) == want) { pendingTab = k; return bar; }
                for (int k : idx) if (plain(bar->tabText(k)).contains(want, Qt::CaseInsensitive)) { pendingTab = k; return bar; }
            }
            *why = "no tab " + want; return nullptr;
        }
        const QString name = rest.startsWith(".ood-lv") ? "ood-lv" : "ood-tv";
        int nth = -1;                                     // .ood-lv >> nth=N [>> text=X]: the Nth shown, from 0 (v0.33.0)
        if (QRegularExpressionMatch m = QRegularExpression(R"(^\.ood-[lt]v >> nth=(\d+))").match(rest); m.hasMatch()) nth = m.captured(1).toInt();
        for (auto *tw : root->findChildren<QTreeWidget *>(name)) {
            if (!tw->isVisible()) continue;
            if (nth > 0) { --nth; continue; }
            if (want.isEmpty()) return tw;
            if (quoted(want)) {                           // text="X": a row or item with X exactly
                const QString exact = want.mid(1, want.size() - 2);
                for (QTreeWidgetItemIterator it(tw); *it; ++it) {
                    bool open = true; for (QTreeWidgetItem *p = (*it)->parent(); p; p = p->parent()) if (!p->isExpanded()) open = false;
                    if (!open) continue;
                    for (int k = 0; k < (*it)->columnCount(); ++k) if ((*it)->text(k) == exact) { pendingItem = *it; return tw; }
                }
                if (nth == 0) break;
                continue;
            }
            QList<QTreeWidgetItem *> shown;
            for (QTreeWidgetItemIterator it(tw); *it; ++it) {
                bool open = true;
                for (QTreeWidgetItem *p = (*it)->parent(); p; p = p->parent()) if (!p->isExpanded()) open = false;
                if (open) shown << *it;
            }
            auto rowText = [](QTreeWidgetItem *x) { QStringList t; for (int k = 0; k < x->columnCount(); ++k) t << x->text(k); return t; };
            for (auto *x : shown) if (rowText(x).contains(want)) { pendingItem = x; return tw; }
            for (auto *x : shown) for (const QString &t : rowText(x)) if (t.contains(want, Qt::CaseInsensitive)) { pendingItem = x; return tw; }
        }
        *why = "no " + name + " item " + want; return nullptr;
    }
    if (rest.startsWith("text=")) {
        const QString want = rest.mid(5);
        QList<QWidget *> shown;
        for (QWidget *w : root->findChildren<QWidget *>()) if (w->isVisible() && !widgetText(w).isEmpty()) shown << w;
        if (QWidget *w = matchText(shown, want, [](QWidget *x) { return widgetText(x); })) return w;
        if (!quoted(want) && root->isWindow() && root->windowTitle().contains(want, Qt::CaseInsensitive)) return root;   // the page draws the caption as an element
        // (v0.23.0, REQ-00010441) a quoted text="X" also reaches rows, nodes and tabs, matched exactly there
        for (const char *in : {".ood-lv >> text=", ".ood-tv >> text=", ".ood-tabbtn >> text="}) {   // the page's rows, nodes and tabs are elements too
            QString no;
            if (QObject *o = find(scope + " " + in + want, &no)) return o;
        }
        *why = "no visible widget with text " + want; return nullptr;
    }
    if (rest == "> .ood-client > button") {               // a push button of the dialog itself, not of a child
        for (auto *b : root->findChildren<QPushButton *>()) {
            QWidget *owner = b->parentWidget() ? b->parentWidget()->parentWidget() : nullptr;   // client, then the dialog
            if (b->isVisible() && owner == root) return b;
        }
        *why = "no button in the dialog's client"; return nullptr;
    }
    if (QRegularExpressionMatch m = QRegularExpression(R"(^combo:has\((.+)\)$)").match(rest); m.hasMatch()) {   // the combo box with this item (v0.28.0)
        for (auto *cb : root->findChildren<QComboBox *>()) if (cb->isVisible() && cb->findText(m.captured(1)) >= 0) return cb;
        *why = "no combo box with " + m.captured(1); return nullptr;
    }
    if (QRegularExpressionMatch m = QRegularExpression(R"(^input(:not\(\[readonly\]\))? >> nth=(\d+)$)").match(rest); m.hasMatch()) {   // the Nth edit of the dialog, in its controls' order (v0.25.0); :not([readonly]) skips read-only ones (v0.28.0)
        if (Dlg *d = [&]() -> Dlg * { for (auto &e : dialogs) if (e.second->win == root || e.second->win->isAncestorOf(root) || root->isAncestorOf(e.second->win)) return e.second; return nullptr; }()) {
            int n = m.captured(2).toInt();
            const bool writable = !m.captured(1).isEmpty();
            for (int id : d->order) if (auto *e = qobject_cast<QLineEdit *>(d->ctrls[id].main)) if (e->isVisible() && !(writable && e->isReadOnly()) && n-- == 0) return e;
        }
        *why = "no edit number " + m.captured(2); return nullptr;
    }
    if (rest.startsWith(".ood-ud")) {                      // an up-down: the box, or its up (first) or down (last) button
        for (auto *u : root->findChildren<QWidget *>("ood-ud")) {
            if (!u->isVisible()) continue;
            const auto bs = u->findChildren<QToolButton *>();
            if (rest.contains("button:first-child") && !bs.isEmpty()) return bs.first();
            if (rest.contains("button:last-child") && !bs.isEmpty()) return bs.last();
            return u;
        }
        *why = "no up-down"; return nullptr;
    }
    if (rest.startsWith("input[type=date]") || rest.startsWith("input[type=time]")) {
        for (auto *e : dtpsIn(root)) return e;
        *why = "no date-time picker"; return nullptr;
    }
    QList<QWidget *> cands;
    int candN = 0;                                        // v0.21.0: KIND >> nth=N, the Nth shown of the kind
    if (QRegularExpressionMatch m = QRegularExpression(R"(^(.+) >> nth=(\d+)$)").match(rest); m.hasMatch()) { rest = m.captured(1); candN = m.captured(2).toInt(); }
    if (rest.startsWith("input") && !rest.contains("ood-check")) {   // an edit: not a picker's or a combo's own line; [readonly] or :not([readonly])
        const bool ro = rest.startsWith("input[readonly]"), rw = rest.startsWith("input:not([readonly])");
        for (auto *e : root->findChildren<QLineEdit *>()) {
            if (qobject_cast<QAbstractSpinBox *>(e->parentWidget()) || qobject_cast<QComboBox *>(e->parentWidget())) continue;
            if ((ro && !e->isReadOnly()) || (rw && e->isReadOnly())) continue;
            cands << e;
        }
    }
    else if (rest.contains(".ood-check")) for (auto *b : root->findChildren<QAbstractButton *>()) { if (qobject_cast<QCheckBox *>(b) || qobject_cast<QRadioButton *>(b)) cands << b; }
    else if (rest.startsWith(".ood-track")) for (auto *s : root->findChildren<QSlider *>()) cands << s;   // a track bar
    else if (rest.startsWith(".ood-stb")) for (auto *w : root->findChildren<QWidget *>("ood-stb")) cands << w;   // a status bar (v0.29.0)
    else if (rest.startsWith(".ood-rbband")) for (auto *w : root->findChildren<QWidget *>("ood-rbband")) cands << w;   // a re-bar's band (v0.29.0)
    else if (rest.startsWith("textarea")) for (auto *t : root->findChildren<QPlainTextEdit *>()) cands << t;
    else if (rest.startsWith("select[size]")) { for (auto *l : root->findChildren<QListWidget *>()) cands << l; }   // a list box
    else if (rest.startsWith("select")) { for (auto *c : root->findChildren<QComboBox *>()) cands << c; for (auto *l : root->findChildren<QListWidget *>()) cands << l; }
    else if (rest.startsWith(".ood-static")) {
        const bool nonEmpty = rest.contains(":not(:empty)");
        for (auto *l : root->findChildren<QLabel *>()) if (l->objectName() != "ood-todo" && (!nonEmpty || !l->text().isEmpty())) cands << l;
        if (const int t = rest.indexOf(">> text="); t >= 0) {   // v0.44.0: the one with this text (before, the text was not looked at and any static would do)
            QList<QWidget *> shown;
            for (QWidget *w : cands) if (w->isVisible()) shown << w;
            if (QWidget *w = matchText(shown, rest.mid(t + 8), [](QWidget *x) { return widgetText(x); })) return w;
            *why = "no static text " + rest.mid(t + 8); return nullptr;
        }
    }
    for (QWidget *w : cands) if (w->isVisible() && candN-- == 0) return w;
    *why = "nothing matches " + rest; return nullptr;
}

QString valueOf(QObject *o) {
    if (auto *e = qobject_cast<QLineEdit *>(o)) return e->text();
    if (auto *t = qobject_cast<QPlainTextEdit *>(o)) return t->toPlainText();
    if (auto *c = qobject_cast<QComboBox *>(o)) return c->currentText();
    if (auto *w = qobject_cast<QWidget *>(o)) return widgetText(w);
    return QString();
}

QString markedState;                                   // what `mark SELECTOR` saw, for `expect moved`
QString pictureState(QObject *o) {                     // a bitmap button's picture and where it sits, or a widget's text
    for (auto &kv : dialogs) for (auto &cc : kv.second->ctrls) if (cc.second.main == o)
        return cc.second.bmp + "@" + QString::number(cc.second.bmpX) + "," + QString::number(cc.second.bmpY);
    return o ? valueOf(o) : QString();
}
/* The browser checks the designer's and the suite's steps use, translated to the same
 * question about the Qt widgets.  Anything else stays a failure that asks for a .qt.steps. */
QString dialogText(QWidget *root) {                     // what innerText would show
    QStringList out;
    for (QWidget *w : root->findChildren<QWidget *>()) {
        if (!w->isVisible()) continue;
        if (auto *tw = qobject_cast<QTreeWidget *>(w)) {
            for (QTreeWidgetItemIterator it(tw); *it; ++it) for (int k = 0; k < (*it)->columnCount(); ++k) out << (*it)->text(k);
        } else if (auto *bar = qobject_cast<QTabBar *>(w)) {
            for (int k = 0; k < bar->count(); ++k) out << plain(bar->tabText(k));
        } else if (!qobject_cast<QLineEdit *>(w) && !qobject_cast<QPlainTextEdit *>(w)) {
            const QString t = widgetText(w);
            if (!t.isEmpty()) out << t;
        }
    }
    return out.join('\n');
}
/* -> true and sets got when the step is one of the translated forms; ok says whether it holds */
bool translatedExpect(const QString &rest, bool *ok, QString *got, QString *why) {
    static const QRegularExpression value(R"(^document\.querySelector\('([^']+)'\)\.(value|textContent|title)(?:\.trim\(\))? ==> (.*)$)");
    static const QRegularExpression includes(R"(^document\.querySelector\('([^']+)'\)\.innerText\.includes\('([^']*)'\) ==> (\w+)$)");
    static const QRegularExpression rows(R"(^(?:\[\.\.\.)?document\.querySelectorAll\('([^']+) tbody tr'\)\]?\.length ==> (\d+)$)");
    static const QRegularExpression shown(R"(^\[\.\.\.document\.querySelectorAll\('([^']+) textarea'\)\]\.map\(e=>e\.offsetParent!==null\)\.join\(\) ==> (.*)$)");
    QRegularExpressionMatch m;
    static const QRegularExpression valueIs(R"(^document\.querySelector\('([^']+)'\)\.value === '([^']*)' ==> (\w+)$)");
    static const QRegularExpression firstCell(R"(^document\.querySelector\('([^']*)\.ood-lv tbody tr td'\)\.textContent ==> (.*)$)");
    static const QRegularExpression barsFilled(R"(^\[\.\.\.document\.querySelectorAll\('\.ood-progress div'\)\]\.every\(b => parseFloat\(b\.style\.(?:height|width)\) > 0\) ==> (\w+)$)");
    if ((m = barsFilled.match(rest)).hasMatch()) {        // every progress bar shows some progress
        QWidget *root = topDialog();
        bool all = root != nullptr;
        for (auto *p : root ? root->findChildren<QProgressBar *>() : QList<QProgressBar *>()) all = all && p->value() > p->minimum();
        *got = all ? "True" : "False";
        *ok = (*got).compare(m.captured(1), Qt::CaseInsensitive) == 0;
        return true;
    }
    static const QRegularExpression inked(R"(^\(\(\) => \{ const cv = .*canvas\.ood-gdi.*return n > (\d+); \}\)\(\) ==> (\w+)$)");
    static const QRegularExpression inkAt(R"(^\(\(\) => \{ const cv = .*canvas\.ood-gdi.*getImageData\((\d+), (\d+), 1, 1\)\.data; return p\[3\] > 0; \}\)\(\) ==> (\w+)$)");
    static const QRegularExpression rexxErrors(R"(^\(window\.oodOut\.join\(''\)\.match\(.*Error.*\) ?\|\| ?\[\]\)\.length ==> 0$)");
    if ((m = inked.match(rest)).hasMatch() || (m = inkAt.match(rest)).hasMatch()) {   // the largest drawing layer
        GdiLayer *big = nullptr;
        for (auto &kv : dialogs) for (auto &g : kv.second->gdi) {
            auto *l = static_cast<GdiLayer *>(g.second);
            if (l->isVisible() && (!big || l->img.width() * l->img.height() > big->img.width() * big->img.height())) big = l;
        }
        bool yes = false;
        if (big && m.lastCapturedIndex() == 2) {           // inked pixels: of the largest layer, or of all when the step sums them
            long count = 0;
            const bool sum = rest.contains("for (const c of cv)");
            for (auto &kv : dialogs) for (auto &g : kv.second->gdi) {
                auto *l = static_cast<GdiLayer *>(g.second);
                if (!l->isVisible() || (!sum && l != big)) continue;
                for (int y = 0; y < l->img.height(); ++y) for (int x = 0; x < l->img.width(); ++x) count += qAlpha(l->img.pixel(x, y)) ? 1 : 0;
            }
            yes = count > m.captured(1).toLong();
        } else if (big) {
            const int x = m.captured(1).toInt(), y = m.captured(2).toInt();
            yes = big->img.valid(x, y) && qAlpha(big->img.pixel(x, y)) > 0;
        }
        *got = big ? (yes ? "True" : "False") : "no drawing layer";
        *ok = (*got).compare(m.captured(m.lastCapturedIndex()), Qt::CaseInsensitive) == 0;
        return true;
    }
    if (rexxErrors.match(rest).hasMatch()) {             // the runner fails a test on any Rexx error on stderr
        *got = "0"; *ok = true; return true;
    }
    static const QRegularExpression options(R"(^\[\.\.\.document\.querySelectorAll\('([^']+) select\[size\] option'\)\]\.map\(o => o\.textContent\)\.(includes\('([^']*)'\)|join\(','\)) ==> (.*)$)");
    static const QRegularExpression wizardButtons(R"(^\[\.\.\.document\.querySelectorAll\('\.ood-dlg:not\(\.ood-child\) > \* button\.ood-c, .*\.join\(','\) ==> (.*)$)");
    static const QRegularExpression buttonDisabled(R"(^\[\.\.\.document\.querySelectorAll\('\.ood-dlg button\.ood-c'\)\]\.find\(b => b\.textContent\.trim\(\) === '([^']*)'\)\.disabled ==> (\w+)$)");
    if ((m = options.match(rest)).hasMatch()) {           // a list box's items
        auto *lw = qobject_cast<QListWidget *>(find(m.captured(1) + " select[size]", why));
        QStringList items;
        for (int i = 0; lw && i < lw->count(); ++i) items << lw->item(i)->text();
        if (m.captured(2).startsWith("includes")) *got = items.contains(m.captured(3)) ? "True" : "False";
        else *got = items.join(',');
        *ok = (*got).compare(m.captured(4), m.captured(2).startsWith("includes") ? Qt::CaseInsensitive : Qt::CaseSensitive) == 0;
        return true;
    }
    if ((m = wizardButtons.match(rest)).hasMatch()) {     // the dialog's own push buttons, not a page's: text, (h) hidden, (d) disabled
        QWidget *root = topDialog();
        QStringList out;
        for (auto *b : root ? root->findChildren<QPushButton *>() : QList<QPushButton *>()) {
            bool inChild = false;
            for (QWidget *p = b->parentWidget(); p && p != root; p = p->parentWidget()) if (p->objectName() == "ood-child") inChild = true;
            if (inChild) continue;
            out << plain(b->text()) + (b->isHidden() ? "(h)" : "") + (b->isEnabled() ? "" : "(d)");
        }
        *got = out.join(',');
        *ok = *got == m.captured(1);
        return true;
    }
    if ((m = buttonDisabled.match(rest)).hasMatch()) {
        QPushButton *hit = nullptr;
        for (auto &kv : dialogs) if (kv.second->win->isVisible()) for (auto *b : kv.second->win->findChildren<QPushButton *>()) if (plain(b->text()) == m.captured(1)) hit = b;
        *got = hit ? (hit->isEnabled() ? "False" : "True") : "no button";
        *ok = (*got).compare(m.captured(2), Qt::CaseInsensitive) == 0;
        return true;
    }
    static const QRegularExpression bmpUrl(R"(^document\.querySelector\('button\.ood-bmp'\)\.style\.backgroundImage\.startsWith\('url\("([^"]+)'\) ==> (\w+)$)");
    static const QRegularExpression imgShown(R"(^document\.querySelector\('([^']*)\.ood-image img'\)\.naturalWidth > 0 ==> (\w+)$)");
    if ((m = bmpUrl.match(rest)).hasMatch()) {            // the bitmap button's picture came as this kind of data URL
        bool yes = false;
        for (auto &kv : dialogs) for (auto &cc : kv.second->ctrls) {
            auto it = images.find(cc.second.bmp);
            if (it != images.end() && cc.second.kind == "BUTTON" && (it->second.first + ",").startsWith(m.captured(1)) && !it->second.second.isNull()) yes = true;
        }
        *got = yes ? "True" : "False";
        *ok = (*got).compare(m.captured(2), Qt::CaseInsensitive) == 0;
        return true;
    }
    if ((m = imgShown.match(rest)).hasMatch()) {
        auto *l = qobject_cast<QLabel *>(find(m.captured(1) + ".ood-image img", why));
        *got = l && l->pixmap().width() > 0 ? "True" : "False";
        *ok = (*got).compare(m.captured(2), Qt::CaseInsensitive) == 0;
        return true;
    }
    static const QRegularExpression enabledNamed(R"(^\[\.\.\.document\.querySelectorAll\('\.ood-dlg button\.ood-c'\)\]\.filter\(x => x\.textContent\.trim\(\) === '([^']*)' && !x\.disabled\)\.length ==> (\d+)$)");
    if ((m = enabledNamed.match(rest)).hasMatch()) {      // enabled push buttons with exactly this text
        int count = 0;
        for (auto &kv : dialogs) if (kv.second->win->isVisible()) for (auto *b : kv.second->win->findChildren<QPushButton *>())
            if (b->isVisible() && b->isEnabled() && plain(b->text()) == m.captured(1)) ++count;
        *got = QString::number(count);
        *ok = *got == m.captured(2);
        return true;
    }
    static const QRegularExpression lvRowsAll(R"(^\[\.\.\.document\.querySelectorAll\('\.ood-lv'\)\]\.map\(l => l\.querySelectorAll\('tbody tr'\)\.length\)\.join\(','\) ==> (.*)$)");
    static const QRegularExpression lvFirstRow(R"(^\[\.\.\.document\.querySelectorAll\('\.ood-lv'\)\]\[(\d+)\]\.querySelector\('tbody tr'\)\.innerText\.replace\(/\\s\+/g, ' '\)\.trim\(\) ==> (.*)$)");
    static const QRegularExpression lvCell0(R"(^document\.querySelector\('\.ood-lv tbody tr'\)\.cells\[(\d+)\]\.textContent ==> (.*)$)");
    static const QRegularExpression bodyCursor(R"(^document\.body\.style\.cursor ==> (.*)$)");
    static const QRegularExpression bodyCursorUrl(R"(^document\.body\.style\.cursor\.startsWith\('url\("([^']*)'\) ==> (\w+)$)");
    static const QRegularExpression scrollTop(R"(^document\.querySelector\('([^']+) textarea'\)\.scrollTop ==> (\d+)$)");
    static const QRegularExpression scrollTopBetween(R"(^\(\(\) => \{ const t = document\.querySelector\('([^']+) textarea'\)\.scrollTop; return t > (\d+) && t < (\d+); \}\)\(\) ==> (\w+)$)");
    auto lvs = [] {                                       // the shown list-views, in the page's order
        QList<QTreeWidget *> out;
        QWidget *root = topDialog();
        for (auto *t : root ? root->findChildren<QTreeWidget *>("ood-lv") : QList<QTreeWidget *>()) if (t->isVisible()) out << t;
        return out;
    };
    auto rowText = [](QTreeWidgetItem *it) { QStringList s; for (int k = 0; k < it->columnCount(); ++k) s << it->text(k); return s.join(' ').simplified(); };
    auto pixelsDown = [](const QString &scope, QString *why) -> int {   // a multi-line edit's scrollTop, in pixels as the page counts it
        auto *t = qobject_cast<QPlainTextEdit *>(find(scope + " textarea", why));
        if (!t) return -1;
        return t->verticalScrollBar()->value() * QFontMetrics(t->font()).lineSpacing();
    };
    if ((m = lvRowsAll.match(rest)).hasMatch()) {
        QStringList n; for (auto *t : lvs()) n << QString::number(t->topLevelItemCount());
        *got = n.join(','); *ok = *got == m.captured(1); return true;
    }
    if ((m = lvFirstRow.match(rest)).hasMatch()) {
        const auto all = lvs(); const int k = m.captured(1).toInt();
        *got = k < all.size() && all[k]->topLevelItemCount() ? rowText(all[k]->topLevelItem(0)) : "no row";
        *ok = *got == m.captured(2); return true;
    }
    if ((m = lvCell0.match(rest)).hasMatch()) {
        const auto all = lvs();
        *got = !all.isEmpty() && all[0]->topLevelItemCount() ? all[0]->topLevelItem(0)->text(m.captured(1).toInt()) : "no row";
        *ok = *got == m.captured(2); return true;
    }
    if ((m = bodyCursorUrl.match(rest)).hasMatch()) {    // the cursor is a picture Rexx sent, of this kind
        auto it = images.find(cursorName);
        const bool yes = it != images.end() && (it->second.first + ",").startsWith(m.captured(1));
        *got = yes ? "True" : "False (" + cursorName + ")"; *ok = (*got).compare(m.captured(2), Qt::CaseInsensitive) == 0; return true;
    }
    if ((m = bodyCursor.match(rest)).hasMatch()) {
        *got = cursorName; *ok = *got == m.captured(1); return true;
    }
    if ((m = scrollTop.match(rest)).hasMatch()) {
        *got = QString::number(pixelsDown(m.captured(1), why)); *ok = *got == m.captured(2); return true;
    }
    if ((m = scrollTopBetween.match(rest)).hasMatch()) {
        const int t = pixelsDown(m.captured(1), why);
        *got = t > m.captured(2).toInt() && t < m.captured(3).toInt() ? "True" : "False";
        if (*got == "False") *got += " (" + QString::number(t) + " px)";
        *ok = (*got).compare(m.captured(4), Qt::CaseInsensitive) == 0; return true;
    }
    static const QRegularExpression overCell(R"(^\(\(\) => \{ const e = document\.querySelector\('\.ood-dlg ([^']+)'\); const r = e\.getBoundingClientRect\(\), td = document\.querySelectorAll\('\.ood-lv tbody tr'\)\[(\d+)\]\.children\[(\d+)\]\.getBoundingClientRect\(\); return .*\}\)\(\) ==> (\w+)$)");
    static const QRegularExpression cellText(R"(^document\.querySelectorAll\('\.ood-lv tbody tr'\)\[(\d+)\]\.children\[(\d+)\]\.textContent ==> (.*)$)");
    static const QRegularExpression hiddenOne(R"(^document\.querySelector\('\.ood-dlg ([^']+)'\)(?:\.hidden(?: \|\| document\.querySelector\('\.ood-dlg [^']+'\)\.closest\('\[hidden\]'\) !== null)?|\.closest\('\[hidden\]'\) !== null) ==> (\w+)$)");
    static const QRegularExpression firstOptionJson(R"(^JSON\.stringify\(\[\.\.\.document\.querySelectorAll\('\.ood-dlg'\)\]\.pop\(\)\.querySelector\('select option'\)\.textContent\) ==> (.*)$)");
    static const QRegularExpression tabbedUnder(R"(^\(\(\) => \{ const d = \[\.\.\.document\.querySelectorAll\('\.ood-dlg'\)\]\.pop\(\), o = d\.querySelector\('select option'\);.*o\.label\.indexOf\('([^']+)'\).*x\.textContent\.trim\(\) === '([^']+)'\).*return Math\.abs\(at - want\) < (\d+); \}\)\(\) ==> (\w+)$)");
    auto inPlace = [](const QString &sel) -> QWidget * {  // the page's in-place editor: an edit, or a drop-down combo
        QWidget *root = topDialog();
        if (!root) return nullptr;
        if (sel.startsWith("select")) { for (auto *cb : root->findChildren<QComboBox *>()) return cb; return nullptr; }
        if (sel.contains("[list]")) { for (auto *cb : root->findChildren<QComboBox *>()) if (cb->isEditable()) return cb; return nullptr; }   // an editable combo: an edit with a datalist
        for (auto *e : root->findChildren<QLineEdit *>()) {
            if (qobject_cast<QAbstractSpinBox *>(e->parentWidget()) || qobject_cast<QComboBox *>(e->parentWidget())) continue;
            return e;
        }
        return nullptr;
    };
    auto firstLv = [] { QWidget *root = topDialog(); return root ? root->findChild<QTreeWidget *>("ood-lv") : nullptr; };
    if ((m = overCell.match(rest)).hasMatch()) {          // the editor lies over the cell and has the focus
        QWidget *e = inPlace(m.captured(1));
        QTreeWidget *tw = firstLv();
        QTreeWidgetItem *it = tw ? tw->topLevelItem(m.captured(2).toInt()) : nullptr;
        if (!e || !it) { *got = "no editor or no row"; *ok = false; return true; }
        QRect r = tw->visualItemRect(it);
        const int col = m.captured(3).toInt();
        r.setLeft(tw->columnViewportPosition(col)); r.setWidth(tw->columnWidth(col));
        const QRect cell(tw->viewport()->mapToGlobal(r.topLeft()), r.size());
        const QRect ed(e->mapToGlobal(QPoint(0, 0)), e->size());
        QWidget *f = QApplication::focusWidget();
        const bool focused = f && (f == e || e->isAncestorOf(f));
        const bool yes = e->isVisible() && std::abs(ed.left() - cell.left()) < 3 && std::abs(ed.top() - cell.top()) < 4
                      && std::abs(ed.width() - cell.width()) < 4 && ed.height() < 40 && focused;
        *got = yes ? "True" : QString("False (editor %1,%2 %3x%4, cell %5,%6 %7x%8, focus %9)").arg(ed.left()).arg(ed.top()).arg(ed.width()).arg(ed.height())
                                 .arg(cell.left()).arg(cell.top()).arg(cell.width()).arg(cell.height()).arg(focused ? "yes" : "no");
        *ok = (*got).compare(m.captured(4), Qt::CaseInsensitive) == 0;
        return true;
    }
    static const QRegularExpression datalist(R"(^\[\.\.\.document\.querySelector\('\.ood-dlg datalist'\)\.children\]\.map\(o => o\.value\)\.join\(','\) ==> (.*)$)");
    if ((m = datalist.match(rest)).hasMatch()) {          // an editable combo box's items
        QComboBox *cb = qobject_cast<QComboBox *>(inPlace("[list]"));
        QStringList v;
        for (int i = 0; cb && i < cb->count(); ++i) v << cb->itemText(i);
        *got = cb ? v.join(',') : "no editable combo box"; *ok = *got == m.captured(1); return true;
    }
    if ((m = cellText.match(rest)).hasMatch()) {
        QTreeWidget *tw = firstLv();
        QTreeWidgetItem *it = tw ? tw->topLevelItem(m.captured(1).toInt()) : nullptr;
        *got = it ? it->text(m.captured(2).toInt()) : "no row";
        *ok = *got == m.captured(3); return true;
    }
    if ((m = hiddenOne.match(rest)).hasMatch()) {
        QWidget *e = inPlace(m.captured(1));
        *got = !e || !e->isVisible() ? "True" : "False";
        *ok = (*got).compare(m.captured(2), Qt::CaseInsensitive) == 0; return true;
    }
    if ((m = firstOptionJson.match(rest)).hasMatch()) {   // the newest dialog's first list box item, as JSON
        QWidget *root = topDialog();
        auto *lw = root ? root->findChild<QListWidget *>() : nullptr;
        QString t = lw && lw->count() ? lw->item(0)->text() : QString();
        *got = "\"" + t.replace("\\", "\\\\").replace("\"", "\\\"").replace("\t", "\\t") + "\"";
        *ok = *got == m.captured(1); return true;
    }
    if ((m = tabbedUnder.match(rest)).hasMatch()) {       // a tabbed column starts under its heading
        QWidget *root = topDialog();
        auto *lw = root ? root->findChild<QListWidget *>() : nullptr;
        QWidget *head = nullptr;
        for (QWidget *w : root ? root->findChildren<QWidget *>() : QList<QWidget *>()) if (w->isVisible() && plain(widgetText(w)) == m.captured(2)) { head = w; break; }
        if (!lw || !lw->count() || !head) { *got = "no list box, item or heading"; *ok = false; return true; }
        const QString text = lw->item(0)->text();
        const int upTo = text.indexOf(m.captured(1));
        auto *dl = dynamic_cast<TabStopDelegate *>(lw->itemDelegate());
        const QFontMetrics fm(lw->font());
        int x = 0;
        const QStringList parts = text.left(upTo).split('\t');
        for (int k = 0; k < parts.size(); ++k) { x += fm.horizontalAdvance(parts[k]); if (k < parts.size() - 1) x = TabStopDelegate::nextStop(dl ? dl->stops : QList<int>(), x); }
        const int want = head->mapToGlobal(QPoint(0, 0)).x() - lw->mapToGlobal(QPoint(0, 0)).x();
        const bool yes = std::abs(x - want) < m.captured(3).toInt();
        *got = yes ? "True" : QString("False (text at %1, heading at %2)").arg(x).arg(want);
        *ok = (*got).compare(m.captured(4), Qt::CaseInsensitive) == 0; return true;
    }
    if ((m = valueIs.match(rest)).hasMatch()) {
        QObject *o = find(m.captured(1), why);
        const bool same = o && valueOf(o) == m.captured(2);
        *got = o ? (same ? "True" : "False") : "nothing";
        *ok = (*got).compare(m.captured(3), Qt::CaseInsensitive) == 0;
        return true;
    }
    if ((m = firstCell.match(rest)).hasMatch()) {         // the first cell of the first row
        QObject *o = find(m.captured(1) + ".ood-lv", why);
        auto *tw = qobject_cast<QTreeWidget *>(o);
        *got = tw && tw->topLevelItemCount() ? tw->topLevelItem(0)->text(0) : "no row";
        *ok = *got == m.captured(2);
        return true;
    }
    if ((m = value.match(rest)).hasMatch()) {
        const QString sel = m.captured(1), want = m.captured(3);
        if (sel == ".ood-tabbtn.ood-cur") {
            QWidget *root = topDialog();
            for (auto *bar : root ? root->findChildren<QTabBar *>("ood-tabstrip") : QList<QTabBar *>()) if (bar->isVisible()) { *got = plain(bar->tabText(bar->currentIndex())); break; }
        } else {
            QObject *o = find(sel, why);
            if (o) *got = m.captured(2) == "title" ? (qobject_cast<QWidget *>(o) ? qobject_cast<QWidget *>(o)->toolTip() : QString()) : valueOf(o);
        }
        *ok = *got == want;
        return true;
    }
    if ((m = includes.match(rest)).hasMatch()) {
        QWidget *root = topDialog();
        const bool has = root && dialogText(root).contains(m.captured(2));
        *got = has ? "True" : "False";
        *ok = (*got).compare(m.captured(3), Qt::CaseInsensitive) == 0;
        return true;
    }
    if ((m = rows.match(rest)).hasMatch()) {
        QObject *o = find(m.captured(1), why);
        auto *tw = qobject_cast<QTreeWidget *>(o);
        *got = tw ? QString::number(tw->topLevelItemCount()) : "no list view";
        *ok = *got == m.captured(2);
        return true;
    }
    static const QRegularExpression children(R"(^\[\.\.\.document\.querySelectorAll\('\.ood-child'\)\]\.filter\(e => e\.style\.visibility !== 'hidden'\)\.length ==> (\d+)$)");
    static const QRegularExpression weight(R"(^getComputedStyle\(document\.querySelector\('([^']+)'\)\)\.fontWeight ==> (\d+)$)");
    static const QRegularExpression dialogsShown(R"(^document\.querySelectorAll\('\.ood-dlg'\)\.length ==> (\d+)$)");
    if ((m = children.match(rest)).hasMatch()) {
        QWidget *root = topDialog();
        int n = 0;
        for (QWidget *ch : root ? root->findChildren<QWidget *>("ood-child") : QList<QWidget *>()) n += ch->isVisible() ? 1 : 0;
        *got = QString::number(n);
        *ok = *got == m.captured(1);
        return true;
    }
    if ((m = weight.match(rest)).hasMatch()) {
        QObject *o = find(m.captured(1), why);
        auto *w = qobject_cast<QWidget *>(o);
        *got = w ? QString::number(w->font().bold() ? 700 : 400) : "nothing";
        *ok = *got == m.captured(2);
        return true;
    }
    if ((m = dialogsShown.match(rest)).hasMatch()) {      // the page's dialogs: the windows, each child is .ood-child
        int n = 0;
        for (auto &kv : dialogs) n += kv.second->win->isVisible() && kv.second->win->isWindow() ? 1 : 0;
        *got = QString::number(n);
        *ok = *got == m.captured(1);
        return true;
    }
    if ((m = shown.match(rest)).hasMatch()) {
        QWidget *root = topDialog();
        QStringList v;
        for (auto *t : root ? root->findChildren<QPlainTextEdit *>() : QList<QPlainTextEdit *>()) v << (t->isVisible() ? "true" : "false");
        *got = v.join(',');
        *ok = *got == m.captured(2);
        return true;
    }
    return false;
}

/* The player's layout mark (marklayout): the client area's size and each control's rectangle, in the order
 * the page has them as .ood-c children of the client; the steps' month calendar pick (mcpick). */
struct LayoutMark { Dlg *d = nullptr; QSize client; std::vector<QRect> rects, pages; std::vector<std::vector<QRect>> pageCtls; } layoutMark;
QDate pickedDay;

Dlg *dialogOf(QWidget *w) { for (auto &kv : dialogs) if (w && kv.second->win == w->window()) return kv.second; return nullptr; }
std::vector<QRect> layoutNow(Dlg *d) {
    std::vector<QRect> out;
    for (int id : d->order) { auto &c = d->ctrls[id]; if (c.el && c.el->parentWidget() == d->client) out.push_back(c.el->geometry()); }
    return out;
}
std::vector<Dlg *> pagesOf(Dlg *d) {                       // the dialogs embedded in d's client area (ControlDialogs), as created
    std::vector<Dlg *> out;
    for (auto &kv : dialogs) if (kv.second != d && kv.second->win && d->client->isAncestorOf(kv.second->win)) out.push_back(kv.second);
    return out;
}
std::vector<QRect> pagesNow(Dlg *d) {                      // each embedded dialog's client area, in d's client area
    std::vector<QRect> out;
    for (Dlg *p : pagesOf(d)) out.push_back(QRect(p->client->mapTo(d->client, QPoint(0, 0)), p->client->size()));
    return out;
}
std::vector<std::vector<QRect>> pageCtlsNow(Dlg *d) {
    std::vector<std::vector<QRect>> out;
    for (Dlg *p : pagesOf(d)) out.push_back(layoutNow(p));
    return out;
}
Mc *mcOf(QObject *o) {
    for (auto &kv : dialogs) for (auto &c : kv.second->ctrls) if (c.second.mc && (QObject *)c.second.el == o) return c.second.mc.get();
    return nullptr;
}
/* One field of a Qt dialect expectation: N, *, >N, <N, =W or =H (the marked client size), or dxK dyK dwK dhK
 * (that change of the Kth control). */
bool fieldOk(const QString &want, double got, const std::vector<QRect> &now) {
    if (want == "*") return true;
    if (want.startsWith('>')) return got > want.mid(1).toDouble();
    if (want.startsWith('<')) return got < want.mid(1).toDouble();
    if (want == "=W") return got == layoutMark.client.width();
    if (want == "=H") return got == layoutMark.client.height();
    static const QRegularExpression ref(R"(^d([xywh])(\d+)$)");
    if (auto m = ref.match(want); m.hasMatch()) {
        const size_t k = m.captured(2).toUInt();
        if (k >= now.size() || k >= layoutMark.rects.size()) return false;
        const QRect a = layoutMark.rects[k], b = now[k];
        const QString f = m.captured(1);
        return got == (f == "x" ? b.x() - a.x() : f == "y" ? b.y() - a.y() : f == "w" ? b.width() - a.width() : b.height() - a.height());
    }
    return got == want.toDouble();
}
bool qtExpect(const QString &rest, bool *ok, QString *got, QString *why) {
    const QString what = rest.section(' ', 0, 0), arg = rest.section(" ==> ", 0, 0).section(' ', 1).trimmed(), want = rest.section(" ==> ", 1);   // (with no argument, arg is '': not the '==>' that follows)
    static const QStringList words = {"delta", "right", "scaled", "unchanged", "limits", "mcTitle", "mcBold", "mcBoldIn", "mcFits", "mcSel", "mcSelShown",
                                      "tipShown", "tipText", "tipTitle", "tipLines", "tipWidthSet", "tipBesideItem", "tipAtClient",
                                      "pages", "pagesSame", "pageDelta", "pageInTab", "pageCtlDelta",
                                      "inTab", "width", "lvColumn", "lvHeaders", "tabsWide", "tabCurrent", "disabled", "hasFocus",
                                      "delivered", "deliveredItem", "deliveredLine", "dialogs", "trackSel", "editWraps", "deliverActions", "deliverPanels",
                                      "lvRows", "lvFirsts", "stbDocked", "stbText", "stbPartWidths", "stbPartText", "stbPartTip",
                                      "clientBg", "buttonTexts", "counts", "lvColors",
                                      "tbDocked", "tbButtons", "tbPushed", "tbDisabled", "lvCd", "tvCd", "tvKids", "lvCount",
                                      "dlgReach", "rbDocked", "rbBands", "rbLayout", "rbColors", "rbFirst", "rbCount",
                                      "gbTitle", "lvHead", "sbars", "dtpRange", "tabsCur", "stbAll", "childShown", "statics",
                                      "svgImages", "msgIcon", "childInTab", "dlgTexts", "comboItems", "hiddenCount",
                                      "lvIcons", "tvIcons", "tabIcons", "tbIcons", "stbIcon", "lvIconImage", "dlgImages", "bmpPixels",
                                      "childVisible", "childKinds", "childLvRows", "childLvIcons", "childTvIcons", "childGeom",
                                      "lvMask", "lvLayout", "lvChecks", "tvStates", "labelEditing", "tvDrop", "tvRows",
                                      "dtpTexts", "dtpText", "dtpCbWidth", "dtpPopHead", "dtpPops", "dtpOff", "dtpCbs", "dtpCb", "dtpCbKeep", "dtpCbFlip", "editValues", "editFrames", "dlgHas", "tbLists", "frameSize", "menuBar", "btnPics", "greenPixels", "listItems", "gdiPixels", "gdiSame", "checks", "comboSel", "listSel", "title", "canvasCount", "oopaintView", "oopaintStatus", "lvColWidths", "lvGrid", "modality", "seenColors", "layerPixels", "fontFamily"};
    if (!words.contains(what)) return false;
    if (what == "gdiPixels") {                            // v0.21.0: GDIPIXELS X,Y ...: "r,g,b" of each point of the drawing layer of the top dialog's first control that has one
        Dlg *d = dialogOf(topDialog()); GdiLayer *g = nullptr;
        if (d) for (int id : d->order) if (d->gdi.count(id)) { g = static_cast<GdiLayer *>(d->gdi[id]); break; }
        if (!g) { *got = "no drawing layer"; *ok = false; return true; }
        QStringList v;
        for (const QString &xy : arg.split(' ', Qt::SkipEmptyParts)) {
            const int x = xy.section(',', 0, 0).toInt(), y = xy.section(',', 1, 1).toInt();
            if (!g->img.rect().contains(x, y)) { v << "outside"; continue; }
            const QColor c = g->img.pixelColor(x, y);
            v << QString("%1,%2,%3").arg(c.red()).arg(c.green()).arg(c.blue());
        }
        *got = v.join(' '); *ok = *got == want; return true;
    }
    if (what == "fontFamily") {                           // v0.29.0: FONTFAMILY SELECTOR: the family of the font the control shows (the page reads getComputedStyle's)
        QString w2; QObject *o = find(arg, &w2);
        if (!o || !o->isWidgetType()) { *got = w2; *ok = false; return true; }
        *got = static_cast<QWidget *>(o)->font().family(); *ok = *got == want; return true;
    }
    if (what == "layerPixels") {                          // v0.25.0: LAYERPIXELS SELECTOR @ X,Y ...: "r,g,b" of each point of the drawing layer laid over the control
        QString w2; QObject *o = find(arg.section(" @ ", 0, 0), &w2);   // the selector finds, as it is shown (the page reads its canvas there: OodFlowChart's tests)
        GdiLayer *g = o && o->isWidgetType() ? layerOver(static_cast<QWidget *>(o)) : nullptr;
        if (!g) { *got = o ? QString("no drawing layer over it") : w2; *ok = false; return true; }
        const QImage &shown = g->shownImage();
        QStringList v;
        for (const QString &xy : arg.section(" @ ", 1).split(' ', Qt::SkipEmptyParts)) {
            const int x = xy.section(',', 0, 0).toInt(), y = xy.section(',', 1, 1).toInt();
            if (!shown.rect().contains(x, y)) { v << "outside"; continue; }
            const QColor c = shown.pixelColor(x, y);
            v << QString("%1,%2,%3").arg(c.red()).arg(c.green()).arg(c.blue());
        }
        *got = v.join(' '); *ok = *got == want; return true;
    }
    if (what == "gdiSame") {                              // v0.23.0: GDISAME X1,Y1 X2,Y2 W,H: "same" when the two W x H boxes of the drawing layer
        Dlg *d = dialogOf(topDialog()); GdiLayer *g = nullptr;   // (as gdiPixels finds it) hold the same pixels, else "N differ" (t49 draws "->" whole and in two parts)
        if (d) for (int id : d->order) if (d->gdi.count(id)) { g = static_cast<GdiLayer *>(d->gdi[id]); break; }
        const QStringList p = arg.split(' ', Qt::SkipEmptyParts);
        if (!g || p.size() < 3) { *got = "no drawing layer"; *ok = false; return true; }
        auto pt = [](const QString &xy) { return QPoint(xy.section(',', 0, 0).toInt(), xy.section(',', 1, 1).toInt()); };
        const QPoint a = pt(p[0]), b = pt(p[1]), wh = pt(p[2]);
        int n = 0, ink = 0;
        for (int y = 0; y < wh.y(); ++y) for (int x = 0; x < wh.x(); ++x) {
            const QRgb ca = g->img.rect().contains(a + QPoint(x, y)) ? g->img.pixel(a + QPoint(x, y)) : 0;
            const QRgb cb = g->img.rect().contains(b + QPoint(x, y)) ? g->img.pixel(b + QPoint(x, y)) : 0;
            if (ca != cb) ++n;
            if (qAlpha(ca) && qGray(ca) < 128) ++ink;
        }
        *got = ink == 0 ? QString("nothing drawn") : n == 0 ? QString("same") : QString::number(n) + " differ";
        *ok = *got == want; return true;
    }
    /* v0.23.0, for the Qt dialects of ooPaint v0.3.0's tests (t42, t43, t45, t46): */
    if (what == "checks") {                               // CHECKS: the top dialog's shown check boxes, text=true|false, joined by ", " (as t42's expect)
        QWidget *top = topDialog(); QStringList v;
        if (top) for (QCheckBox *c : top->findChildren<QCheckBox *>()) if (c->isVisible()) v << plain(c->text()) + "=" + (c->isChecked() ? "true" : "false");
        *got = v.join(", "); *ok = *got == want; return true;
    }
    if (what == "comboSel" || what == "listSel") {        // COMBOSEL N: the Nth shown combo box's current text; LISTSEL: the first shown list box's selected item
        QWidget *top = topDialog(); *got = "none";
        if (top && what == "comboSel") { int n = arg.toInt(); for (QComboBox *c : top->findChildren<QComboBox *>()) if (c->isVisible() && n-- == 0) { *got = c->currentText(); break; } }
        if (top && what == "listSel") for (QListWidget *l : top->findChildren<QListWidget *>()) if (l->isVisible()) { *got = l->currentItem() ? l->currentItem()->text() : QString(); break; }
        *ok = *got == want; return true;
    }
    if (what == "title") {                                // TITLE: the top dialog's caption
        QWidget *top = topDialog(); *got = top ? top->windowTitle() : QString("no dialog"); *ok = *got == want; return true;
    }
    if (what == "canvasCount") {                          // CANVASCOUNT KIND X0,Y0 X1,Y1: on the top dialog's tallest drawing layer 300 pixels high or more (ooPaint's
        const QStringList p = arg.split(' ', Qt::SkipEmptyParts);   // canvas), the pixels of the box that are KIND: green or darkgreen (t43), blue (t45) or sketch (t46),
        QWidget *top = topDialog(); GdiLayer *g = nullptr;          // as the page's tests count them; X may be R+N: N from the view's right, 1200 - its width (t45)
        if (top) for (QWidget *w : top->findChildren<QWidget *>("ood-gdi")) if (w->height() >= 300 && (!g || w->height() > g->height())) g = static_cast<GdiLayer *>(w);
        if (!g || p.size() < 3) { *got = "no drawing layer"; *ok = false; return true; }
        auto num = [g](const QString &t) { return t.startsWith("R+") ? 1200 - g->width() + t.mid(2).toInt() : t.toInt(); };
        const int x0 = num(p[1].section(',', 0, 0)), y0 = p[1].section(',', 1, 1).toInt(), x1 = num(p[2].section(',', 0, 0)), y1 = p[2].section(',', 1, 1).toInt();
        int n = 0;
        for (int y = y0; y < y1; ++y) for (int x = x0; x < x1; ++x) {
            if (!g->img.rect().contains(x, y)) continue;
            const QColor c = g->img.pixelColor(x, y);
            const int r = c.red(), gr = c.green(), b = c.blue();
            if (p[0] == "darkgreen" ? gr * 10 > r * 11 && gr * 10 > b * 11 && r + gr + b < 600 :   // v0.36.0: t43 on port v0.43.1 (ooPaint v0.8.0): 10% above red and blue, darker than the paper
                p[0] == "blue40" ? b > r + 40 && b > gr + 40 :   // v0.36.0: t56's oopaintBlue
                p[0] == "green" ? gr > r + 8 && gr > b + 8 : p[0] == "blue" ? b > r + 60 && b > gr + 40 : r > b + 10 && r > 70 && r < 200) ++n;
        }
        *got = QString::number(n);
        *ok = want.startsWith('>') ? n > want.mid(1).toInt() : want.startsWith('<') ? n < want.mid(1).toInt() : *got == want;
        return true;
    }
    if (what == "oopaintView" || what == "oopaintStatus") {   // OOPAINTVIEW: "fits" when ooPaint's status names a view the canvas's size and its scroll bars
        Dlg *d = dialogOf(topDialog());                   // reach the picture's edges (1200 x 800) from 0, 0, as t45's oopaintBarsFit; OOPAINTSTATUS: the status,
        if (!d || d->order.size() < 5) { *got = "no ooPaint"; *ok = false; return true; }   // with the view's x written R when it is 1200 - the canvas's width
        QWidget *canvas = d->ctrls[d->order[0]].el;
        auto *vbar = qobject_cast<QScrollBar *>(d->ctrls[d->order[1]].main), *hbar = qobject_cast<QScrollBar *>(d->ctrls[d->order[2]].main);
        QString status;
        for (QLabel *l : d->win->findChildren<QLabel *>()) if (QRegularExpression("^(Picture|View from|Left button)").match(l->text()).hasMatch()) { status = l->text(); break; }
        const int w = canvas->width(), h = canvas->height();
        if (what == "oopaintStatus") {
            *got = status;
            if (auto m = QRegularExpression(R"(^View from (\d+),)").match(status); m.hasMatch() && m.captured(1).toInt() == 1200 - w) got->replace(0, m.capturedEnd(1), "View from R");
            *ok = *got == want; return true;
        }
        const auto m = QRegularExpression(R"(view (\d+) x (\d+) from (\d+), (\d+))").match(status);
        QStringList bad;
        if (!m.hasMatch()) bad << "status: " + status;
        else if (m.captured(1).toInt() != w || m.captured(2).toInt() != h) bad << QString("view %1 x %2, canvas %3 x %4").arg(m.captured(1), m.captured(2)).arg(w).arg(h);
        if (!vbar || !hbar) bad << "no scroll bars";
        else if (vbar->maximum() != 800 - h || hbar->maximum() != 1200 - w || vbar->value() || hbar->value())
            bad << QString("bars %1:%2 %3:%4, want %5 %6").arg(vbar->maximum()).arg(vbar->value()).arg(hbar->maximum()).arg(hbar->value()).arg(800 - h).arg(1200 - w);
        *got = bad.isEmpty() ? QString("fits") : bad.join("; "); *ok = *got == want; return true;
    }
    if (what == "listItems") {                            // v0.21.0: the top dialog's first shown list box, its items joined by |
        QWidget *top = topDialog(); QStringList v; bool found = false;
        if (top) for (QListWidget *l : top->findChildren<QListWidget *>()) if (l->isVisible()) { found = true; for (int i = 0; i < l->count(); ++i) v << l->item(i)->text(); break; }
        *got = found ? v.join("|") : QString("no list box"); *ok = *got == want; return true;
    }
    if (what == "greenPixels") {                          // v0.21.0: GREENPIXELS X Y: in the top dialog's tallest drawing layer 500 pixels wide or more, the pixels
        const QStringList xy = arg.split(' ', Qt::SkipEmptyParts);   // in the 25 x 80 box around x-12, y-40 that are green (g over r and b by more than 8), as t43 counts
        const QString cmp = want;                         // N, >N or <N
        QWidget *top = topDialog(); GdiLayer *g = nullptr;
        if (top) for (QWidget *w : top->findChildren<QWidget *>("ood-gdi")) if (w->width() >= 500 && (!g || w->height() > g->height())) g = static_cast<GdiLayer *>(w);   // the canvas: the tallest of the wide ones
        if (!g || xy.size() < 2) { *got = "no drawing layer"; *ok = false; return true; }
        const int x0 = xy[0].toInt() - 12, y0 = xy[1].toInt() - 40; int n = 0;
        for (int y = y0; y < y0 + 80; ++y) for (int x = x0; x < x0 + 25; ++x) {
            if (!g->img.rect().contains(x, y)) continue;
            const QColor c = g->img.pixelColor(x, y);
            if (c.green() > c.red() + 8 && c.green() > c.blue() + 8) ++n;
        }
        *got = QString::number(n);
        *ok = cmp.startsWith('>') ? n > cmp.mid(1).toInt() : cmp.startsWith('<') ? n < cmp.mid(1).toInt() : *got == cmp;
        return true;
    }
    if (what == "btnPics") {                              // v0.21.0: the top dialog's push buttons that draw an image list: text:state WxH, and whether the button is as tall as the picture
        QWidget *top = topDialog();
        QStringList v;
        if (top) for (QPushButton *b : top->findChildren<QPushButton *>()) {
            if (!b->property("oodIconState").isValid()) continue;
            BtnPics *bp = findDirectHelper<BtnPics>(b);
            if (!bp) continue;
            const IconCell &ic = bp->cells[b->property("oodIconState").toInt()];
            v << plain(b->text()) + ":" + b->property("oodIconState").toString() + " " + QString::number(ic.w) + "x" + QString::number(ic.h) + " fits " + (b->height() >= ic.h ? "true" : "false");
        }
        *got = v.join(" | "); *ok = *got == want; return true;
    }
    if (what == "menuBar") {                              // v0.20.0: the top dialog's menu bar, its items' texts
        QWidget *top = topDialog();
        auto *bar = top ? top->findChild<QMenuBar *>("ood-menubar") : nullptr;
        QStringList v; if (bar) for (QAction *a : bar->actions()) v << plain(a->text());
        *got = bar ? v.join(" ") : QString("no menu bar"); *ok = *got == want; return true;
    }
    if (what == "frameSize") {                            // v0.20.0: the newest shown dialog's whole window, frame included, as the page's dialog element
        QWidget *top = nullptr;
        for (auto &kv : dialogs) if (kv.second->win->isVisible() && kv.second->win->isWindow()) top = kv.second->win;
        if (!top) { *got = "no dialog"; *ok = false; return true; }
        const QRect f = top->frameGeometry();
        *got = QString::number(f.width()) + " " + QString::number(f.height());
        *ok = want.section(' ', 1) == "*" ? got->section(' ', 0, 0) == want.section(' ', 0, 0) : *got == want; return true;
    }
    if (what == "editWraps") {                            // v0.38.0: the top dialog's multi-line edits in control order: "wrap", or "nowrap" and the number of
        Dlg *d = dialogOf(topDialog());                   // lines laid out (one a paragraph when nothing wraps)
        if (!d) { *got = "no dialog"; *ok = false; return true; }
        QStringList v;
        for (int id : d->order) if (auto *t = qobject_cast<QPlainTextEdit *>(d->ctrls[id].main)) {
            int lines = 0;
            for (QTextBlock b = t->document()->begin(); b.isValid(); b = b.next()) lines += b.layout() ? std::max(1, b.layout()->lineCount()) : 1;
            v << QString("%1 %2").arg(t->lineWrapMode() == QPlainTextEdit::NoWrap ? "nowrap" : "wrap").arg(lines);
        }
        *got = v.join("|"); *ok = *got == want; return true;
    }
    if (what == "editFrames") {                           // v0.33.0: the top dialog's edits in control order, each "frame" or "none"
        Dlg *d = dialogOf(topDialog());
        if (!d) { *got = "no dialog"; *ok = false; return true; }
        QStringList v;
        for (int id : d->order) {
            QWidget *w = d->ctrls[id].main;
            if (auto *e = qobject_cast<QLineEdit *>(w)) v << (e->hasFrame() ? "frame" : "none");
            else if (auto *t = qobject_cast<QPlainTextEdit *>(w)) v << (t->frameShape() == QFrame::NoFrame ? "none" : "frame");
        }
        *got = v.join(" "); *ok = *got == want; return true;
    }
    if (what == "editValues" || what == "dlgHas") {       // v0.19.0: the top dialog's edits' texts, in control order; does any of its texts hold this
        QWidget *top = topDialog(); Dlg *d = dialogOf(top);
        if (!d) { *got = "no dialog"; *ok = false; return true; }
        QStringList v; bool hasIt = false;
        for (int id : d->order) {
            QWidget *w = d->ctrls[id].main;
            if (auto *e = qobject_cast<QLineEdit *>(w)) v << e->text();
            if (w && widgetText(w).contains(arg)) hasIt = true;
        }
        if (what == "editValues" && !arg.isEmpty()) { v = v.mid(arg.section(' ', 0, 0).toInt(), arg.section(' ', 1, 1).toInt() - arg.section(' ', 0, 0).toInt()); *got = v.join(' '); }   // editValues FROM TO: a slice, joined by blanks
        else *got = what == "dlgHas" ? (hasIt ? "True" : "False") : v.join(" | ");
        *ok = *got == want; return true;
    }
    if (what.startsWith("dtp") && what != "dtpRange") {   // v0.19.0: the date-time pickers of the top dialog, in order
        const QList<OodDtp *> all = dtpsIn(topDialog());
        QStringList v;
        if (what == "dtpTexts") { for (auto *p : all) v << p->viewText(); *got = v.join(" | "); }
        else if (what == "dtpText") *got = arg.toInt() < all.size() ? all[arg.toInt()]->viewText() : QString("no picker ") + arg;
        else if (what == "dtpOff") *got = arg.toInt() < all.size() ? (all[arg.toInt()]->showNone && !all[arg.toInt()]->valid ? "off" : "on") : "no picker";
        else if (what == "dtpPops") { int n = 0; for (auto *p : all) if (p->pop) ++n; *got = QString::number(n); }
        else if (what == "dtpPopHead") { *got = "no calendar"; for (auto *p : all) if (p->pop) *got = p->pop->head(); }
        else if (what == "dtpCbWidth") { *got = "none"; for (auto *p : all) if (p->fieldOfCb(arg) >= 0) { *got = QString::number(p->cbWidth(arg)) + "px"; break; } }
        else if (what == "dtpCb") { *got = "none"; for (auto *p : all) if (p->fieldOfCb(arg) >= 0) { *got = p->text(arg); break; } }
        else if (what == "dtpCbKeep" || what == "dtpCbFlip") {   // dtpCbKeep F: remember the field's text; dtpCbFlip F A B: it was A or B, and is now the other
            static QString kept;
            const QStringList a = arg.split(' ', Qt::SkipEmptyParts); QString now;
            for (auto *p : all) if (p->fieldOfCb(a.value(0)) >= 0) { now = p->text(a.value(0)); break; }
            if (what == "dtpCbKeep") { kept = now; *got = want; }
            else *got = a.mid(1).contains(kept) && a.mid(1).contains(now) && kept != now ? "True" : "False (" + kept + ", " + now + ")";
        }
        else if (what == "dtpCbs") { for (auto *p : all) { for (const QString &f : p->cbFields()) v << f + (p->cbWidth(f) > 20 ? " sized" : " unsized"); if (!v.isEmpty()) break; } *got = v.join(", "); }
        *ok = *got == want; return true;
    }
    if (what == "labelEditing" || what == "tvDrop" || what == "tvRows") {   // v0.33.0: a label being edited (how many), the tree's drop target (or none), its rows
        QStringList v;
        if (what == "labelEditing") { int n = 0; for (QWidget *w : QApplication::allWidgets()) if (w->objectName() == "ood-labeledit" && w->isVisible()) ++n; v << QString::number(n); }
        else {
            QWidget *top = topDialog();
            QTreeWidget *tw = nullptr;
            for (auto *x : top ? top->findChildren<QTreeWidget *>("ood-tv") : QList<QTreeWidget *>()) if (x->isVisible()) { tw = x; break; }
            if (!tw) { *got = "no tree-view"; *ok = false; return true; }
            for (QTreeWidgetItemIterator it(tw); *it; ++it) {
                bool open = true; for (QTreeWidgetItem *p = (*it)->parent(); p; p = p->parent()) if (!p->isExpanded()) open = false;
                if (!open) continue;
                if (what == "tvDrop") { if ((*it)->data(0, Qt::UserRole + 10).toBool()) v << (*it)->text(0); }
                else v << ((*it)->parent() ? "  " : "") + (*it)->text(0);   // (the page: a row with a left padding gets two spaces)
            }
            if (what == "tvDrop" && v.isEmpty()) v << "none";
        }
        *got = v.join(what == "tvRows" ? "|" : " "); *ok = *got == want; return true;
    }
    static const QStringList v021 = {"lvRows", "lvFirsts", "stbDocked", "stbText", "stbPartWidths", "stbPartText", "stbPartTip", "clientBg", "buttonTexts", "counts", "lvColors"};
    if (v021.contains(what)) {                            // v0.21.0: list-view rows, the status bar, colours and kinds of the top dialog
        Dlg *d = dialogOf(topDialog());
        if (!d) { *got = "no dialog"; *ok = false; return true; }
        Ctl *lv = nullptr, *sb = nullptr;
        for (int id : d->order) { Ctl &c = d->ctrls[id]; if (c.lv && !lv) lv = &c; if (c.stb && !sb) sb = &c; }
        if (!lv) for (auto &e : dialogs) {                 // (v0.18.0) none of its own: the first shown on one of its pages (child dialogs)
            QWidget *w = e.second->win;
            if (w->isWindow() || !w->isVisible() || w->window() != d->win) continue;
            for (int id : e.second->order) { Ctl &c = e.second->ctrls[id]; if (c.lv && c.lv->w->isVisible()) { lv = &c; break; } }
            if (lv) break;
        }
        auto rgb = [](const QColor &c) { return QString("rgb(%1, %2, %3)").arg(c.red()).arg(c.green()).arg(c.blue()); };
        auto answer = [&](const QString &v) { *got = v; *ok = *got == want; return true; };
        if (what == "lvRows" || what == "lvFirsts") {     // every row's cells joined by /, rows by a space; or only the first cells
            if (!lv) return answer("no list-view");
            if (lv->lv->dirty) { lv->lv->dirty = false; lvRender(*lv->lv, d->fx); }
            QTreeWidget *tw = lv->lv->w; QStringList rows;
            for (int i = 0; i < tw->topLevelItemCount(); ++i) {
                QStringList cells;
                for (int k = 0; k < (what == "lvRows" ? tw->columnCount() : 1); ++k) cells << tw->topLevelItem(i)->text(k);
                rows << cells.join('/');
            }
            return answer(rows.join(' '));
        }
        if (what == "lvColors") { if (!lv) return answer("no list-view"); const QPalette p = lv->main->palette(); return answer(rgb(p.color(QPalette::Base)) + " " + rgb(p.color(QPalette::Text))); }
        if (what == "clientBg") return answer(rgb(d->client->palette().color(QPalette::Window)));
        if (what == "buttonTexts" || what == "counts") {  // push buttons, check boxes, radios and group titles, in creation order; or how many of each kind
            QStringList v; int checks = 0, radios = 0, selects = 0;
            for (int id : d->order) {
                QWidget *m = d->ctrls[id].main;
                if (auto *b = qobject_cast<QAbstractButton *>(m)) { const QString t = plain(b->text()).trimmed(); if (!t.isEmpty()) v << t; if (qobject_cast<QCheckBox *>(m)) ++checks; if (qobject_cast<QRadioButton *>(m)) ++radios; }
                else if (auto *g = qobject_cast<QGroupBox *>(m)) { const QString t = plain(g->title()).trimmed(); if (!t.isEmpty()) v << t; }
                else if (qobject_cast<QComboBox *>(m) || qobject_cast<QListWidget *>(m)) ++selects;
            }
            if (what == "buttonTexts") return answer(v.join('|'));
            const int heads = lv && !lv->lv->w->isHeaderHidden() ? lv->lv->w->columnCount() : 0;
            return answer(QString("%1 %2 %3 %4").arg(checks).arg(radios).arg(selects).arg(heads));
        }
        if (!sb) return answer("no status bar");
        Stb &s = *sb->stb;
        QList<QLabel *> parts;
        for (int k = 0; k < s.bar->layout()->count(); ++k) if (auto *l = qobject_cast<QLabel *>(s.bar->layout()->itemAt(k)->widget())) parts << l;
        if (what == "stbDocked") {                        // along the bottom of the client area, its full width, at least 18 high
            const QRect b = s.bar->geometry(), c = d->client->rect();
            const bool yes = std::abs(b.bottom() - c.bottom()) <= 1 && std::abs(b.left() - c.left()) <= 1 && std::abs(b.right() - c.right()) <= 1 && b.height() >= 18;
            *got = yes ? "True" : QString("False (bar %1,%2 %3x%4, client %5x%6)").arg(b.x()).arg(b.y()).arg(b.width()).arg(b.height()).arg(c.width()).arg(c.height());
            *ok = (yes ? QString("True") : QString("False")).compare(want, Qt::CaseInsensitive) == 0; return true;
        }
        if (what == "stbText") { QString t; for (auto *l : parts) t += l->text(); return answer(t); }
        if (what == "stbPartWidths") { QStringList v; for (int k = 0; k < std::min((int)parts.size(), arg.toInt()); ++k) v << parts[k]->text() + ":" + QString::number(parts[k]->width()); return answer(v.join(' ')); }
        const int k = arg.toInt();
        if (k < 0 || k >= parts.size()) return answer("no part " + arg);
        return answer(what == "stbPartText" ? parts[k]->text() : parts[k]->toolTip());
    }
    if (what.startsWith("deliver")) {                     // the standby printer (v0.20.0): what was handed over, and its panel
        if (what == "delivered") { *got = QString::number(delivered.size()); *ok = *got == want; return true; }
        if (what == "deliverPanels") { *got = deliverPanel && deliverPanel->isVisible() ? "1" : "0"; *ok = *got == want; return true; }
        if (what == "deliverActions") {
            QStringList v;
            if (deliverPanel) for (auto *b : deliverPanel->findChildren<QPushButton *>("ood-deliveract")) v << b->text();
            *got = v.join(' '); *ok = *got == want; return true;
        }
        const size_t k = arg.section(' ', 0, 0).toUInt();   // deliveredItem K ==> name|mime|title|magic
        if (k >= delivered.size()) { *got = "nothing delivered as " + arg; *ok = false; return true; }
        const Delivered &f = delivered[k];
        if (what == "deliveredLine") {                    // v0.36.0: deliveredLine K PREFIX: the first line of the Kth file delivered that starts with PREFIX (t56: SIZE)
            QFile in(f.path); const QString prefix = arg.section(' ', 1);
            *got = "no line " + prefix;
            if (in.open(QIODevice::ReadOnly)) for (const QString &l : QString::fromUtf8(in.readAll()).split('\n')) if (l.startsWith(prefix)) { *got = QString(l).remove('\r'); break; }
            *ok = *got == want; return true;
        }
        *got = f.name + "|" + f.mime + "|" + f.title + "|" + f.magic; *ok = *got == want; return true;
    }
    if (what == "trackSel") {                             // v0.37.0: each track bar of the top dialog: START-END and drawn (the middle of the range's
        QStringList v;                                    // part of the channel is the highlight colour) or none (nothing is drawn)
        QWidget *top = topDialog();
        for (QSlider *q : top ? top->findChildren<QSlider *>() : QList<QSlider *>()) {
            auto *t = static_cast<SelSlider *>(q);
            const QRect r = t->selRect();
            QString state = "none";
            if (!r.isEmpty()) state = t->grab().toImage().pixelColor(r.center()).rgb() == t->palette().color(QPalette::Active, QPalette::Highlight).rgb() ? "drawn" : "hidden";
            v << QString("%1-%2 %3").arg(t->property("oodSelStart").toInt()).arg(t->property("oodSelEnd").toInt()).arg(state);
        }
        *got = v.join("|"); *ok = *got == want; return true;
    }
    if (what == "dialogs") {                              // v0.36.0: the dialogs shown, as the page's count of .ood-dlg (t56)
        int n = 0; for (auto &kv : dialogs) if (kv.second->win->isVisible() && kv.second->win->isWindow()) ++n;
        *got = QString::number(n); *ok = *got == want; return true;
    }
    if (what == "dlgReach") {                             // v0.23.0: "in" (all of the dialog in the free area), "top-left" (larger than it: its top left in it), "out"
        QWidget *top = topDialog();
        if (!top) { *got = "no dialog"; *ok = false; return true; }
        const QRect area = reachOf(top), f = top->frameGeometry();
        *got = area.contains(f) ? "in" : area.contains(f.topLeft()) && (f.width() > area.width() || f.height() > area.height()) ? "top-left" : "out";
        *got += QString(" (%1,%2 %3x%4 in %5x%6)").arg(f.x()).arg(f.y()).arg(f.width()).arg(f.height()).arg(area.width()).arg(area.height());
        *ok = got->section(' ', 0, 0) == want; return true;
    }
    static const QStringList v030 = {"lvIcons", "tvIcons", "tabIcons", "tbIcons", "stbIcon", "lvIconImage", "dlgImages", "bmpPixels",
                                     "childVisible", "childKinds", "childLvRows", "childLvIcons", "childTvIcons", "childGeom",
                                     "lvMask", "lvLayout", "lvChecks", "tvStates", "tbLists"};
    if (v030.contains(what)) {                            // v0.29.0 to v0.31.0: pictures from image lists and resources, and a tab owner's pages
        QWidget *top = topDialog();
        Dlg *d = dialogOf(top);
        if (!d) { *got = "no dialog"; *ok = false; return true; }
        auto at = [](const QVariant &v) { return v.isValid() ? v.toString().section(' ', 1) : QString("none"); };   // "image x y" -> the page's background-position
        auto mime = [](const QString &name) { return images[name].first.section(';', 0, 0).section('/', 1); };   // "data:image/x-icon;base64" -> x-icon
        auto natural = [](const QString &name) {          // the size of the whole image, as the page's naturalWidth x naturalHeight
            if (svgImages.count(name)) { QBuffer b(&svgImages[name]); b.open(QIODevice::ReadOnly); QImageReader r(&b, "svg"); const QSize z = r.size(); return QString("%1x%2").arg(z.width()).arg(z.height()); }
            const QSize z = images[name].second.size(); return QString("%1x%2").arg(z.width()).arg(z.height()); };
        QStringList v;
        auto firstOf = [&](auto pred) -> Ctl * { for (int id : d->order) if (pred(d->ctrls[id])) return &d->ctrls[id]; return nullptr; };
        if (what == "lvIcons" || what == "lvIconImage") { // each row's text and its picture's place, or none; lvIconImage: the size of the first picture's image
            Ctl *c = firstOf([](Ctl &x) { return (bool)x.lv; });
            if (c) { if (c->lv->dirty) { c->lv->dirty = false; lvRender(*c->lv, d->fx); }
                QTreeWidget *tw = c->lv->w;
                for (int i = 0; i < tw->topLevelItemCount(); ++i) { QTreeWidgetItem *it = tw->topLevelItem(i); QString t; for (int k = 0; k < tw->columnCount(); ++k) t += it->text(k);
                    const QVariant ic = it->data(0, Qt::UserRole + 7);
                    if (what == "lvIconImage") { if (ic.isValid()) { v << natural(ic.toString().section(' ', 0, 0)); break; } continue; }
                    v << t + ":" + at(ic); } }
            *got = v.join(what == "lvIcons" ? " | " : ""); *ok = *got == want; return true;
        }
        if (what == "lvMask" || what == "lvLayout" || what == "lvChecks") {   // v0.32.0; lvChecks N: the Nth list-view (from 0), the others the first
            std::vector<Ctl *> lvs; for (int id : d->order) if (d->ctrls[id].lv) lvs.push_back(&d->ctrls[id]);
            const int n = what == "lvChecks" ? arg.toInt() : 0;
            if (n >= (int)lvs.size()) { *got = "no list-view " + QString::number(n); *ok = false; return true; }
            Lv &L = *lvs[n]->lv; if (L.dirty) { L.dirty = false; lvRender(L, d->fx); }
            QTreeWidget *tw = L.w;
            if (what == "lvMask") {                       // the first item's picture's image, as masked: its size, the pixels at 0,0 and 16,16 (r,g,b,alpha)
                QTreeWidgetItem *it = tw->topLevelItem(0);
                const QString name = it ? it->data(0, Qt::UserRole + 7).toString().section(' ', 0, 0) : QString();
                const IconCell *ic = it ? iconCell(L.il.get(), L.rows[0].icon, L.view == "ICON" ? "NORMAL" : "SMALL") : nullptr;
                if (!ic || ic->mask.isEmpty()) { *got = "no masked picture"; *ok = false; return true; }
                const QImage im = maskedPix(ic->image, ic->mask).toImage();
                auto px = [&](int x, int y) { const QColor c = im.pixelColor(x, y); return QString("%1,%2,%3,%4").arg(c.red()).arg(c.green()).arg(c.blue()).arg(c.alpha()); };
                *got = QString("masked %1x%2 corner %3 middle %4").arg(im.width()).arg(im.height()).arg(px(0, 0), px(16, 16));
            } else if (what == "lvChecks") {              // each row's state picture: state and place
                for (int i = 0; i < tw->topLevelItemCount(); ++i) { const QVariant sv = tw->topLevelItem(i)->data(0, Qt::UserRole + 8); v << (sv.isValid() ? sv.toString() : QString("none")); }
                *got = v.join(" | ");
            } else {                                      // the page's checks of the layout, on the view that shows the rows
                QAbstractItemView *view = L.iv && L.iv->isVisible() ? (QAbstractItemView *)L.iv : tw;
                auto b = [&](int i) { return view->visualRect(tw->model()->index(i, 0)); };
                const int nrows = tw->topLevelItemCount();
                if (nrows < 7) { *got = "fewer than 7 rows"; *ok = false; return true; }
                auto tf = [](bool x) { return x ? QString("true") : QString("false"); };
                const int iw = iconSize(L.il.get(), L.view == "ICON" ? "NORMAL" : "SMALL").width();
                if (L.view == "ICON") {
                    const bool above = b(0).height() >= iconSize(L.il.get(), "NORMAL").height() + 8 && qobject_cast<QListView *>(view) && L.iv->viewMode() == QListView::IconMode;
                    *got = "ICON beside " + tf(b(1).left() > b(0).left() && b(1).top() == b(0).top()) + " icon " + QString::number(iw) + " above text " + tf(above)
                         + " wraps " + tf(b(6).top() > b(0).top()) + " pos " + tw->topLevelItem(1)->data(0, Qt::UserRole + 7).toString().section(' ', 1);
                } else if (L.view == "SMALLICON")
                    *got = "SMALLICON beside " + tf(b(1).left() > b(0).left() && b(1).top() == b(0).top()) + " icon " + QString::number(iw) + " wraps " + tf(b(6).top() > b(0).top());
                else if (L.view == "LIST")
                    *got = "LIST below " + tf(b(1).top() > b(0).top() && b(1).left() == b(0).left()) + " second column " + tf(b(6).left() > b(0).left() && b(6).top() < b(1).bottom() + 60);
                else
                    *got = "REPORT below " + tf(b(1).top() > b(0).top() && b(1).left() == b(0).left()) + " header " + QString::number(tw->isHeaderHidden() ? 0 : tw->columnCount()) + " one column " + tf(b(6).left() == b(0).left());
            }
            *ok = *got == want; return true;
        }
        if (what == "tvStates") {                         // v0.32.0: the rows shown, text, then state and place of the state picture
            Ctl *c = firstOf([](Ctl &x) { return (bool)x.tv; });
            if (c) { if (c->tv->dirty) { c->tv->dirty = false; tvRender(*c->tv); }
                for (QTreeWidgetItemIterator it(c->tv->w); *it; ++it) { bool shown = true; for (QTreeWidgetItem *p = (*it)->parent(); p; p = p->parent()) if (!p->isExpanded()) shown = false;
                    if (shown) v << (*it)->text(0) + " " + (*it)->data(0, Qt::UserRole + 8).toString(); } }
            *got = v.join(" | "); *ok = *got == want; return true;
        }
        if (what == "tvIcons") {                          // tvIcons [N]: the rows shown, text:place:width; only the first N
            Ctl *c = firstOf([](Ctl &x) { return (bool)x.tv; });
            if (c) { if (c->tv->dirty) { c->tv->dirty = false; tvRender(*c->tv); }
                const int w = c->tv->w->iconSize().width();
                for (QTreeWidgetItemIterator it(c->tv->w); *it; ++it) { bool shown = true; for (QTreeWidgetItem *p = (*it)->parent(); p; p = p->parent()) if (!p->isExpanded()) shown = false;
                    if (!shown) continue; const QVariant ic = (*it)->data(0, Qt::UserRole + 7);
                    v << (*it)->text(0) + ":" + at(ic) + ":" + (ic.isValid() ? QString::number(w) : QString("0"));
                    if (!arg.isEmpty() && v.size() >= arg.toInt()) break; } }
            *got = v.join(" | "); *ok = *got == want; return true;
        }
        if (what == "tabIcons") { Ctl *c = firstOf([](Ctl &x) { return (bool)x.tab; });
            if (c) for (int k = 0; k < c->tab->bar->count(); ++k) v << c->tab->bar->tabText(k) + ":" + at(c->tab->bar->tabData(k));
            *got = v.join(" | "); *ok = *got == want; return true; }
        if (what == "tbLists") { Ctl *c = firstOf([](Ctl &x) { return (bool)x.tb; });   // v0.20.0: each button's text, the list its picture is from, and the picture's place
            if (c) for (QWidget *w : c->tb->items) if (auto *b = qobject_cast<QToolButton *>(w)) v << b->text() + " " + b->property("oodIconList").toString() + " " + at(b->property("oodIconAt"));
            *got = v.join(" | "); *ok = *got == want; return true; }
        if (what == "tbIcons") { Ctl *c = firstOf([](Ctl &x) { return (bool)x.tb; });
            if (c) for (QWidget *w : c->tb->items) if (auto *b = qobject_cast<QToolButton *>(w)) v << b->text() + ":" + at(b->property("oodIconAt"));
            *got = v.join(" | "); *ok = *got == want; return true; }
        if (what == "stbIcon") {                          // the first part with an icon: its text, svg, drawn
            for (auto *l : top->findChildren<QLabel *>("ood-stbpart")) if (auto *im = l->findChild<QLabel *>("ood-icon")) {
                v << l->text() << (im->property("oodIconSvg").toBool() ? "true" : "false") << (im->property("oodIconDrawn").toBool() ? "true" : "false"); break; }
            *got = v.join(' '); *ok = *got == want; return true;
        }
        if (what == "dlgImages" || what == "bmpPixels") { // every picture of the top dialog in control order: type and whole size; bmpPixels: two pixels of each bitmap
            QStringList names;
            for (int id : d->order) { Ctl &c = d->ctrls[id];
                if (!c.bmp.isEmpty() && images.count(c.bmp)) names << c.bmp;
                if (c.lv) { if (c.lv->dirty) { c.lv->dirty = false; lvRender(*c.lv, d->fx); }
                    for (int i = 0; i < c.lv->w->topLevelItemCount(); ++i) { const QVariant ic = c.lv->w->topLevelItem(i)->data(0, Qt::UserRole + 7); if (ic.isValid()) names << ic.toString().section(' ', 0, 0); } } }
            if (what == "dlgImages") for (const QString &n : names) v << mime(n) + " " + (svgImages.count(n) ? natural(n) : QString("%1x%2").arg(images[n].second.width()).arg(images[n].second.height()));
            else { QStringList seen;                     // (the page: the distinct bitmaps; the pixels at x 2 and width - 3, y 5)
                for (const QString &n : names) { if (mime(n) != "bmp" || seen.contains(n)) continue; seen << n;
                    const QImage im = images[n].second.toImage(); auto px = [&](int x) { const QColor c = im.pixelColor(x, 5); return QString("%1,%2,%3").arg(c.red()).arg(c.green()).arg(c.blue()); };
                    v << px(2) + " " + px(im.width() - 3); } }
            *got = v.join(" | "); *ok = *got == want; return true;
        }
        // the tab owner's pages: the child dialogs of the top dialog
        std::vector<Dlg *> kids, shown;
        for (auto &e : dialogs) { QWidget *w = e.second->win; if (w->isWindow() || w->window() != top) continue; kids.push_back(e.second); if (w->isVisible()) shown.push_back(e.second); }
        auto has = [](Dlg *k, const char *kind) { int n = 0; for (int id : k->order) if (k->ctrls[id].kind == kind) ++n; return n; };
        if (what == "childVisible") {                     // how many pages are shown, does one show a tree-view, does one show a list-view
            bool tv = false, lv = false; for (Dlg *k : shown) { tv = tv || has(k, "TREEVIEW"); lv = lv || has(k, "LISTVIEW"); }
            v << QString::number(shown.size()) << (tv ? "true" : "false") << (lv ? "true" : "false");
        } else if (what == "childKinds") {                // childKinds KIND: the most controls of KIND on one page shown
            int most = 0; for (Dlg *k : shown) most = std::max(most, has(k, qPrintable(arg))); v << QString::number(most);
        } else if (what == "childLvRows") {               // the rows of the pages' list-views
            int n = 0; for (Dlg *k : kids) for (int id : k->order) if (k->ctrls[id].lv) n += (int)k->ctrls[id].lv->rows.size(); v << QString::number(n);
        } else if (what == "childLvIcons") {              // the pages' list-view pictures: how many, all 16 wide and bitmaps, more than one place
            int n = 0; bool same = true; QSet<QString> places;
            for (Dlg *k : kids) for (int id : k->order) if (Lv *L = k->ctrls[id].lv.get()) { if (L->dirty) { L->dirty = false; lvRender(*L, k->fx); }
                for (int i = 0; i < L->w->topLevelItemCount(); ++i) { const QVariant ic = L->w->topLevelItem(i)->data(0, Qt::UserRole + 7); if (!ic.isValid()) continue;
                    ++n; places << at(ic); same = same && L->w->iconSize().width() == 16 && mime(ic.toString().section(' ', 0, 0)) == "bmp"; } }
            v << QString::number(n) << (same ? "true" : "false") << (places.size() > 1 ? "true" : "false");
        } else if (what == "childTvIcons") {              // the shown page with a tree-view: more than 3 pictures, 32 wide
            int n = 0, w = 0; for (Dlg *k : shown) for (int id : k->order) if (Tv *T = k->ctrls[id].tv.get()) { w = T->w->iconSize().width();
                for (QTreeWidgetItemIterator it(T->w); *it; ++it) if ((*it)->data(0, Qt::UserRole + 7).isValid()) ++n; }
            v << (n > 3 && w == 32 ? "True" : QString("False (%1 pictures, %2 wide)").arg(n).arg(w));
        } else if (what == "childGeom") {                 // how many different left+width, and different sizes, among the pages
            QSet<QString> lw, sz; for (Dlg *k : kids) { QWidget *w = k->win; lw << QString("%1 %2").arg(w->x()).arg(w->width()); sz << QString("%1x%2").arg(w->width()).arg(w->height()); }
            v << QString::number(lw.size()) << QString::number(sz.size());
        }
        *got = v.join(' '); *ok = *got == want; return true;
    }
    static const QStringList v024 = {"gbTitle", "lvHead", "sbars", "dtpRange", "tabsCur", "stbAll", "childShown", "statics",
                                                    "svgImages", "msgIcon", "childInTab", "dlgTexts", "comboItems", "hiddenCount"};
    if (what == "msgIcon") {                              // the message box's icon: kind and source (svg: the KDE icon; qt: Qt's own)
        *got = "no message box";
        for (auto *w : QApplication::topLevelWidgets()) if (w->objectName() == "ood-msgbox" && w->isVisible()) { *got = w->property("oodIcon").toString(); break; }
        *ok = *got == want; return true;
    }
    if (v024.contains(what)) {                            // v0.24.0 and v0.25.0
        QWidget *top = topDialog();
        Dlg *d = dialogOf(top);
        if (!d) { *got = "no dialog"; *ok = false; return true; }
        QStringList v;
        if (what == "gbTitle") {                          // the first group box: its title and where it sits
            for (auto *g : top->findChildren<QGroupBox *>()) { const Qt::Alignment a = g->alignment(); v << g->title() << (a & Qt::AlignRight ? "right" : a & Qt::AlignHCenter ? "center" : "left"); break; }
        } else if (what == "lvHead") {                    // lvHead N: the first list-view's header N, its text and alignment
            for (auto *tw : top->findChildren<QTreeWidget *>("ood-lv")) {
                const int k = arg.toInt();
                if (k >= tw->columnCount()) { v << "no column"; break; }
                const Qt::Alignment a = Qt::Alignment(tw->headerItem()->textAlignment(k));
                v << tw->headerItem()->text(k) << (a & Qt::AlignRight ? "right" : a & Qt::AlignHCenter ? "center" : "left");
                break;
            }
        } else if (what == "sbars") {                     // the scroll bars, min-max:value; sbars N: the value of the Nth; sbars text: does the first static say "position V 1" for the first bar
            const QList<QScrollBar *> bars = top->findChildren<QScrollBar *>("ood-sbar");
            if (arg == "text") {
                QLabel *st = nullptr; for (int id : d->order) if (auto *l = qobject_cast<QLabel *>(d->ctrls[id].main)) { st = l; break; }
                v << (st && !bars.isEmpty() && st->text() == "position " + QString::number(bars[0]->value()) + " 1" ? "True" : "False (" + (st ? st->text() : QString()) + ", " + QString::number(bars.isEmpty() ? -1 : bars[0]->value()) + ")");
            } else if (!arg.isEmpty()) v << (arg.toInt() < bars.size() ? QString::number(bars[arg.toInt()]->value()) : QString("none"));
            else for (auto *sb : bars) v << QString("%1-%2:%3").arg(sb->minimum()).arg(sb->maximum()).arg(sb->value());
        } else if (what == "dtpRange") {                  // the first date-time picker's earliest and latest
            for (auto *e : dtpsIn(top)) { v << e->dmin << e->dmax; break; }
        } else if (what == "tabsCur") {                   // every tab of the top dialog's tab controls, the current one with *
            QList<QTabBar *> bars;                        // in the dialog's control order, as the page's document order
            for (int id : d->order) if (d->ctrls[id].kind == "TAB" && d->ctrls[id].el) for (auto *b : d->ctrls[id].el->findChildren<QTabBar *>()) if (!bars.contains(b)) bars << b;
            for (auto *b : top->findChildren<QTabBar *>()) if (!bars.contains(b)) bars << b;
            for (auto *b : bars) { if (!b->isVisible()) continue; for (int k = 0; k < b->count(); ++k) v << b->tabText(k) + (k == b->currentIndex() ? "*" : ""); }
        } else if (what == "childShown") {                 // the child dialogs shown: the first static text of each, joined by |
            QStringList k;
            for (auto &e : dialogs) { QWidget *w = e.second->win; if (w->isWindow() || !w->isVisible() || w->window() != top) continue;
                for (int id : e.second->order) if (auto *l = qobject_cast<QLabel *>(e.second->ctrls[id].main)) { k << l->text(); break; } }
            k.sort(); v << k.join('|');                  // (sorted, as the page's check sorts them)
        } else if (what == "svgImages") {                 // v0.26.0: the controls of the top dialog showing an SVG image (the KDE icons), drawn
            int n = 0;
            for (int id : d->order) { const Ctl &c = d->ctrls[id];
                if (c.bmp.isEmpty() || !svgImages.count(c.bmp)) continue;
                if (auto *l = qobject_cast<QLabel *>(c.main); l && !l->pixmap().isNull()) ++n;
                else if (auto *b = qobject_cast<QAbstractButton *>(c.main); b && !b->icon().isNull()) ++n; }
            v << QString::number(n);
        } else if (what == "msgIcon") {                   // the message box's icon: kind and source (svg: the KDE icon; qt: Qt's own)
            for (auto *w : QApplication::topLevelWidgets()) if (w->objectName() == "ood-msgbox" && w->isVisible()) { v << w->property("oodIcon").toString(); break; }
        } else if (what == "childInTab") {                // childInTab TEXT: the child dialog showing TEXT lies inside the first tab control, below its strip
            QWidget *tab = nullptr; for (int id : d->order) if (d->ctrls[id].kind == "TAB") { tab = d->ctrls[id].el; break; }
            QWidget *page = nullptr;
            for (auto &e : dialogs) { QWidget *w = e.second->win; if (w->isWindow() || !w->isVisible() || w->window() != top) continue;
                for (auto *l : w->findChildren<QLabel *>()) if (l->text().contains(arg)) page = w; }
            if (!tab || !page) v << "False (no " + QString(tab ? "page" : "tab") + ")";
            else { const QRect t(tab->mapTo(top, QPoint(0, 0)), tab->size()), p(page->mapTo(top, QPoint(0, 0)), page->size());
                const bool in = p.left() >= t.left() && p.right() <= t.right() + 1 && p.top() > t.top() + 10 && p.bottom() <= t.bottom() + 1 && p.width() > t.width() - 20;
                v << (in ? QString("True") : QString("False (tab %1,%2 %3x%4, page %5,%6 %7x%8)").arg(t.x()).arg(t.y()).arg(t.width()).arg(t.height()).arg(p.x()).arg(p.y()).arg(p.width()).arg(p.height())); }
        } else if (what == "dlgTexts") {                  // dlgTexts A,B,...: is each shown somewhere in the top dialog (a label, button or edit), true/false each
            QStringList all;
            for (auto *w : top->findChildren<QWidget *>()) { if (!w->isVisible()) continue;
                if (auto *l = qobject_cast<QLabel *>(w)) all << l->text(); else if (auto *b = qobject_cast<QAbstractButton *>(w)) all << plain(b->text());
                else if (auto *e = qobject_cast<QLineEdit *>(w)) all << e->text(); else if (auto *g = qobject_cast<QGroupBox *>(w)) all << g->title();
                else if (auto *c = qobject_cast<QComboBox *>(w)) all << c->currentText(); }
            const QString text = all.join('\n');
            for (const QString &x : arg.split(',')) v << (text.contains(x) ? "true" : "false");
            *got = v.join(','); *ok = *got == want; return true;
        } else if (what == "comboItems") {                // comboItems REGEX: the items of the top dialog's combo boxes that match, joined by ,
            QStringList k; const QRegularExpression re(arg);
            for (auto *c : top->findChildren<QComboBox *>()) if (c->isVisible()) for (int i = 0; i < c->count(); ++i) if (re.match(c->itemText(i)).hasMatch()) k << c->itemText(i);
            *got = k.join(','); *ok = *got == want; return true;
        } else if (what == "hiddenCount") {               // the controls of the top dialog that are hidden while it is shown
            int n = 0; for (int id : d->order) if (id > 0 && d->ctrls[id].el && d->ctrls[id].el->isHidden()) ++n;
            v << QString::number(n);
        } else if (what == "statics") {                   // statics PREFIX: the static texts of every dialog that start with PREFIX, joined by ,
            QStringList k;
            for (auto &e : dialogs) for (int id : e.second->order) if (auto *l = qobject_cast<QLabel *>(e.second->ctrls[id].main)) if (l->text().startsWith(arg)) k << l->text();
            v << k.join(',');
        } else if (what == "stbAll") {                    // every status bar part's text
            QString all; for (auto *l : top->findChildren<QLabel *>("ood-stbpart")) if (l->isVisible()) all += l->text();   // (as the page's textContent: the parts run together)
            v << all;
        }
        *got = v.join(' '); *ok = *got == want; return true;
    }
    static const QStringList v023 = {"rbDocked", "rbBands", "rbLayout", "rbColors", "rbFirst", "rbCount"};
    if (v023.contains(what)) {                            // v0.23.0: the re-bar
        Dlg *d = dialogOf(topDialog());
        Ctl *rc = nullptr;
        if (d) for (int id : d->order) if (d->ctrls[id].rb) { rc = &d->ctrls[id]; break; }
        if (!rc) { *got = "no re-bar"; *ok = false; return true; }
        Rb &R = *rc->rb;
        QStringList v;
        if (what == "rbDocked") {
            const QRect b = R.bar->geometry(), c = d->client->rect();
            v << (std::abs(b.top() - c.top()) <= 1 && std::abs(b.left() - c.left()) <= 1 && std::abs(b.right() - c.right()) <= 1 ? "True" : "False");
        } else if (what == "rbBands" || what == "rbFirst") {   // text:kind:grip per band shown; rbFirst: the first band's text:width
            for (size_t i = 0; i < R.shown.size(); ++i) if (QWidget *band = R.shown[i]) {
                QLabel *t = band->findChild<QLabel *>("ood-rbtext");
                if (what == "rbFirst") { v << (t ? t->text() : QString()) + ":" + QString::number(band->width()); break; }
                QString kind = "?";
                if (band->findChild<QWidget *>("ood-tb")) kind = "toolbar"; else if (band->findChild<QComboBox *>()) kind = "combo"; else if (band->findChild<QLineEdit *>()) kind = "edit";
                v << (t ? t->text() : QString("undefined")) + ":" + kind + ":" + (band->findChild<QWidget *>("ood-rbgrip") ? "grip" : "nogrip");
            }
        } else if (what == "rbLayout") {                  // as t25: band 2 is 140 wide, band 3 is under band 1 and as wide as the bar
            std::vector<QRect> g; for (QWidget *w : R.shown) if (w) g.push_back(w->geometry());
            v << (g.size() >= 3 && g[1].width() == 140 && g[2].top() >= g[0].bottom() && std::abs(g[2].width() - R.bar->width()) <= 2 ? "True"
                  : QString("False (%1)").arg([&] { QStringList r; for (const QRect &x : g) r << QString("%1,%2 %3x%4").arg(x.x()).arg(x.y()).arg(x.width()).arg(x.height()); return r.join(' '); }()));
        } else if (what == "rbColors") {
            const QColor bg = R.bk.isEmpty() ? QColor(240, 240, 240) : cssColor(R.bk), fg = R.fg.isEmpty() ? QColor(34, 34, 34) : cssColor(R.fg);
            v << QString("rgb(%1, %2, %3) rgb(%4, %5, %6)").arg(bg.red()).arg(bg.green()).arg(bg.blue()).arg(fg.red()).arg(fg.green()).arg(fg.blue());
            QLabel *t = R.bar->findChild<QLabel *>("ood-rbtext");   // and what is drawn: the bar's background and a band text's colour
            if (t) { const QColor drawn = t->palette().color(QPalette::WindowText); if (drawn != fg) v << "(text drawn " + drawn.name() + ")"; }
        } else if (what == "rbCount") {
            v << QString::number(R.bands.size()) << (R.bar->findChild<QLineEdit *>() ? "false" : "true");
        }
        *got = v.join(' '); *ok = *got == want || (got->startsWith("True") && want == "True"); return true;
    }
    static const QStringList v022 = {"tbDocked", "tbButtons", "tbPushed", "tbDisabled", "lvCd", "tvCd", "tvKids", "lvCount"};
    if (v022.contains(what)) {                            // v0.22.0: the tool bar, custom draw, a tree-view's children
        Dlg *d = dialogOf(topDialog());
        if (!d) { *got = "no dialog"; *ok = false; return true; }
        Ctl *tb = nullptr, *lv = nullptr, *tv = nullptr;
        for (int id : d->order) { Ctl &c = d->ctrls[id]; if (c.tb && !tb) tb = &c; if (c.lv && !lv) lv = &c; if (c.tv && !tv) tv = &c; }
        auto answer = [&](const QString &v) { *got = v; *ok = *got == want; return true; };
        auto rgb = [](const QColor &c) { return QString("rgb(%1, %2, %3)").arg(c.red()).arg(c.green()).arg(c.blue()); };
        auto look = [&](QTreeWidgetItem *item, int col, QWidget *w, bool family) {   // as getComputedStyle: text colour on background [font family]
            const QBrush fg = item->foreground(col), bg = item->background(col);
            QString v = rgb(fg.style() == Qt::NoBrush ? w->palette().color(QPalette::Text) : fg.color()) + " on " + rgb(bg.style() == Qt::NoBrush ? w->palette().color(QPalette::Base) : bg.color());
            if (family) v += " " + item->font(col).family();
            return v;
        };
        if (what.startsWith("tb")) {
            if (!tb) return answer("no tool bar");
            QWidget *bar = tb->tb->bar;
            if (what == "tbDocked") {                     // along the top of the client area, its full width, at least 22 high
                const QRect b = bar->geometry(), c = d->client->rect();
                const bool yes = std::abs(b.top() - c.top()) <= 1 && std::abs(b.left() - c.left()) <= 1 && std::abs(b.right() - c.right()) <= 1 && b.height() >= 22;
                *got = yes ? "True" : QString("False (bar %1,%2 %3x%4, client %5x%6)").arg(b.x()).arg(b.y()).arg(b.width()).arg(b.height()).arg(c.width()).arg(c.height());
                *ok = (yes ? QString("True") : QString("False")).compare(want, Qt::CaseInsensitive) == 0; return true;
            }
            QStringList v; QList<QToolButton *> btns;
            for (QWidget *w : tb->tb->items) {
                if (w->objectName() == "ood-tbsep") { if (what == "tbButtons") v << "|"; continue; }
                auto *b = qobject_cast<QToolButton *>(w); if (!b) continue;
                btns << b;
                const bool on = b->property("oodPushed").toBool();
                if (what == "tbButtons") v << b->text() + (b->isEnabled() ? "" : "(off)") + (on ? "(on)" : "");
                else if (what == "tbPushed" && on) v << b->text();
            }
            if (what == "tbDisabled") {                   // tbDisabled N: is button N (from 0) disabled
                const int k = arg.toInt();
                if (k < 0 || k >= btns.size()) return answer("no button " + arg);
                return answer(btns[k]->isEnabled() ? "False" : "True");
            }
            return answer(v.join(' '));
        }
        if (what == "lvCount") { if (!lv) return answer("no list-view"); return answer(QString::number(lv->lv->rows.size())); }
        if (what == "lvCd") {                             // lvCd R: row R's second cell, as the page's check reads it
            if (!lv) return answer("no list-view");
            if (lv->lv->dirty) { lv->lv->dirty = false; lvRender(*lv->lv, d->fx); }
            QTreeWidget *w = lv->lv->w;
            const int r = arg.section(' ', 0, 0).toInt();
            if (r < 0 || r >= w->topLevelItemCount()) return answer("no row " + arg);
            return answer(look(w->topLevelItem(r), std::min(1, w->columnCount() - 1), w, arg.contains("font")));
        }
        if (!tv) return answer("no tree-view");
        QTreeWidget *w = tv->tv->w;
        if (tv->tv->dirty) { tv->tv->dirty = false; tvRender(*tv->tv); }
        if (what == "tvCd") {                             // tvCd TEXT: that item's colours
            for (QTreeWidgetItemIterator it(w); *it; ++it) if ((*it)->text(0) == arg) return answer(look(*it, 0, w, false));
            return answer("none");
        }
        for (QTreeWidgetItemIterator it(w); *it; ++it) if ((*it)->text(0) == arg) {   // tvKids TEXT: its children, joined by |
            QStringList v; for (int k = 0; k < (*it)->childCount(); ++k) v << (*it)->child(k)->text(0);
            return answer(v.join('|'));
        }
        return answer("no item " + arg);
    }
    if (what == "hasFocus") {                             // the widget SELECTOR names, or a part of it, has the keyboard focus
        auto *w = qobject_cast<QWidget *>(find(arg, why));
        QWidget *f = QApplication::focusWidget();
        const bool yes = w && f && (f == w || w->isAncestorOf(f));
        *got = yes ? "True" : QString("False (focus on %1)").arg(f ? f->metaObject()->className() : "nothing");
        *ok = (yes ? QString("True") : QString("False")).compare(want, Qt::CaseInsensitive) == 0; return true;
    }
    {                                                     // controls of the top dialog (v0.10.0: oodListViews)
        Dlg *d = dialogOf(topDialog());
        auto first = [&](bool lv) -> Ctl * {               // in the dialog, then in its embedded dialogs
            if (!d) return nullptr;
            std::vector<Dlg *> all{d}; for (Dlg *p : pagesOf(d)) all.push_back(p);
            for (Dlg *x : all) for (int id : x->order) { Ctl &c = x->ctrls[id]; if (lv ? (bool)c.lv : (bool)c.tab) return &c; }
            return nullptr;
        };
        auto firstLv = [&] { return first(true); };
        auto firstTab = [&] { return first(false); };
        auto truth = [&](bool v, const QString &detail = QString()) { *got = v ? "True" : "False" + detail; *ok = (v ? QString("True") : QString("False")).compare(want, Qt::CaseInsensitive) == 0; return true; };
        if (what == "inTab" || what == "width") {         // SELECTOR inside the tab control, below its strip; its width
            auto *w = qobject_cast<QWidget *>(find(arg, why));
            if (!w || !d) { *got = "no " + arg; *ok = false; return true; }
            const QRect r(w->mapTo(d->client, QPoint(0, 0)), w->size());
            if (what == "width") { *got = QString::number(r.width()); *ok = fieldOk(want, r.width(), {}); return true; }
            Ctl *t = firstTab();
            if (!t) { *got = "no tab control"; *ok = false; return true; }
            const QRect tr = t->el->geometry();
            const int below = tr.top() + t->tab->bar->sizeHint().height();
            return truth(r.top() >= below && r.left() >= tr.left() && r.right() <= tr.right() && r.bottom() <= tr.bottom(), QString(" (%1,%2 %3x%4 in tab %5,%6 %7x%8)").arg(r.x()).arg(r.y()).arg(r.width()).arg(r.height()).arg(tr.x()).arg(tr.y()).arg(tr.width()).arg(tr.height()));
        }
        if (what == "lvColWidths" || what == "lvGrid") {   // v0.23.1: the first list-view's column widths in pixels, joined by |; whether it draws GRIDLINES
            Ctl *c = firstLv();
            if (!c) { *got = "no list-view"; *ok = false; return true; }
            QTreeWidget *tw = c->lv->w;
            QStringList v;
            for (int i = 0; i < tw->columnCount(); ++i) v << QString::number(tw->columnWidth(i));
            *got = what == "lvGrid" ? QString(dynamic_cast<GridDelegate *>(tw->itemDelegate()) ? "true" : "false") : v.join('|');
            *ok = *got == want; return true;
        }
        if (what == "seenColors") {                       // v0.24.0: the colours watchpixel saw shown, "r,g,b" sorted, apart by blanks
            QStringList v(gdiWatch.seen.begin(), gdiWatch.seen.end()); v.sort();
            *got = v.join(' '); *ok = *got == want; return true;
        }
        if (what == "modality") {                         // v0.23.1: the top dialog's modality, and the caption of the dialog it blocks: "window to Manuals", or "none"
            QWidget *top = topDialog(); *got = "none";
            if (top && top->windowModality() == Qt::WindowModal && top->windowHandle() && top->windowHandle()->transientParent())
                *got = "window to " + top->windowHandle()->transientParent()->title();
            else if (top && top->windowModality() == Qt::ApplicationModal) *got = "application";
            *ok = *got == want; return true;
        }
        if (what == "lvColumn" || what == "lvHeaders") {  // a column of the first list-view's rows; its header labels (none outside report view)
            Ctl *c = firstLv();
            if (!c) { *got = "no list-view"; *ok = false; return true; }
            QTreeWidget *tw = c->lv->w;
            QStringList v;
            if (what == "lvColumn") for (int i = 0; i < tw->topLevelItemCount(); ++i) v << tw->topLevelItem(i)->text(arg.toInt());
            else if (!tw->isHeaderHidden()) for (int i = 0; i < tw->columnCount(); ++i) v << tw->headerItem()->text(i);
            *got = v.join('|'); *ok = *got == want; return true;
        }
        if (what == "tabsWide") {                         // every tab of the first tab control at least N wide, and all alike
            Ctl *t = firstTab();
            if (!t) { *got = "no tab control"; *ok = false; return true; }
            QStringList ws; bool yes = t->tab->bar->count() > 0;
            for (int i = 0; i < t->tab->bar->count(); ++i) { const int w = t->tab->bar->tabRect(i).width(); ws << QString::number(w); if (w < arg.toInt() || w != t->tab->bar->tabRect(0).width()) yes = false; }
            return truth(yes, " (" + ws.join(' ') + ")");
        }
        if (what == "tabCurrent") {
            Ctl *t = firstTab();
            *got = t && t->tab->cur >= 0 ? plain(t->tab->tabs[t->tab->cur]) : QString();
            *ok = *got == want; return true;
        }
        if (what == "disabled") {                         // the button with that text
            QWidget *root = topDialog();
            for (auto *b : root ? root->findChildren<QAbstractButton *>() : QList<QAbstractButton *>())
                if (plain(b->text()).trimmed() == arg && b->isVisible()) return truth(!b->isEnabled());
            *got = "no button " + arg; *ok = false; return true;
        }
    }
    if (what.startsWith("page")) {                        // the dialogs embedded in the marked dialog (pagedTab, v0.19.0)
        Dlg *d = layoutMark.d;
        if (!d || !dialogs.count(d->key)) { *got = "no marklayout"; *ok = false; return true; }
        const std::vector<QRect> pages = pagesNow(d);
        const QStringList fields = want.split(' ', Qt::SkipEmptyParts), args = arg.split(' ', Qt::SkipEmptyParts);
        auto deltas = [&](const QRect &a, const QRect &b) {
            const double v[4] = {(double)b.x() - a.x(), (double)b.y() - a.y(), (double)b.width() - a.width(), (double)b.height() - a.height()};
            *got = QString("%1 %2 %3 %4").arg(v[0]).arg(v[1]).arg(v[2]).arg(v[3]);
            *ok = fields.size() == 4;
            for (int i = 0; i < 4 && *ok; ++i) *ok = fieldOk(fields[i], v[i], layoutNow(d));
            return true;
        };
        if (what == "pages") { *got = QString::number(pages.size()); *ok = *got == want; return true; }
        if (what == "pagesSame") {
            bool same = !pages.empty();
            for (const QRect &r : pages) if (r != pages[0]) same = false;
            *got = same ? "True" : "False"; *ok = (*got).compare(want, Qt::CaseInsensitive) == 0; return true;
        }
        const size_t k = args.value(0).toUInt();
        if (k >= pages.size() || k >= layoutMark.pages.size()) { *got = "no page " + args.value(0); *ok = false; return true; }
        if (what == "pageDelta") return deltas(layoutMark.pages[k], pages[k]);
        if (what == "pageCtlDelta") {
            const std::vector<std::vector<QRect>> now = pageCtlsNow(d);
            const size_t n = args.value(1).toUInt();
            if (k >= now.size() || n >= now[k].size() || n >= layoutMark.pageCtls[k].size()) { *got = "no control " + args.value(1) + " on page " + args.value(0); *ok = false; return true; }
            return deltas(layoutMark.pageCtls[k][n], now[k][n]);
        }
        if (what == "pageInTab") {                        // inside the tab control (the Nth control), below its strip
            const std::vector<QRect> ctls = layoutNow(d);
            const size_t t = args.value(1).toUInt();
            Ctl *tc = nullptr;
            size_t i = 0;
            for (int id : d->order) { auto &c = d->ctrls[id]; if (c.el && c.el->parentWidget() == d->client) { if (i == t) tc = &c; ++i; } }
            if (!tc || !tc->tab) { *got = "control " + args.value(1) + " is no tab"; *ok = false; return true; }
            const QRect tr = tc->el->geometry(), p = pages[k];
            const int strip = tc->tab->bar->sizeHint().height();
            const bool in = p.left() > tr.left() && p.top() >= tr.top() + strip && p.right() < tr.right() && p.bottom() < tr.bottom();
            *got = in ? "True" : QString("False (page %1,%2 %3x%4, tab %5,%6 %7x%8, strip %9)").arg(p.x()).arg(p.y()).arg(p.width()).arg(p.height()).arg(tr.x()).arg(tr.y()).arg(tr.width()).arg(tr.height()).arg(strip);
            *ok = in == (want.compare("True", Qt::CaseInsensitive) == 0); return true;
        }
    }
    if (what.startsWith("tip")) {                         // the tool tip box (v0.18.0): .ood-tip in the page
        const bool shown = tipBox.el && tipBox.el->isVisible();
        auto truth = [&](bool v, const QString &detail = QString()) { *got = v ? "True" : "False" + detail; *ok = (v ? QString("True") : QString("False")).compare(want, Qt::CaseInsensitive) == 0; return true; };
        if (what == "tipShown") return truth(shown);
        if (!shown) { *got = "no tip shown"; *ok = false; return true; }
        if (what == "tipText") { *got = tipBox.body->text().split('\n').join('/'); *ok = *got == want; return true; }
        if (what == "tipTitle") { *got = tipBox.title->isVisible() ? tipBox.title->text() : QString(); *ok = *got == want; return true; }
        if (what == "tipLines") { *got = QString::number(tipBox.body->text().split('\n').size()); *ok = *got == want; return true; }
        if (what == "tipWidthSet") return truth(tipBox.body->maximumWidth() < QWIDGETSIZE_MAX);
        const QPoint t = tipBox.el->pos();
        if (what == "tipAtClient") {                      // the tip's top left on the client area's, within 1 pixel
            Dlg *d = tipBox.d;
            if (!d || !dialogs.count(d->key)) { *got = "no dialog"; *ok = false; return true; }
            const QPoint c = d->client->mapToGlobal(QPoint(0, 0));
            return truth(std::abs(t.x() - c.x()) <= 1 && std::abs(t.y() - c.y()) <= 1, QString(" (tip %1,%2, client %3,%4)").arg(t.x()).arg(t.y()).arg(c.x()).arg(c.y()));
        }
        if (what == "tipBesideItem") {                    // left 5 pixels right of the item's row, top on its top, within 2
            QObject *o = find(".ood-dlg >> text=" + arg, why);
            auto *tw = qobject_cast<QTreeWidget *>(o);
            if (!tw || !pendingItem) { *got = "no item " + arg; *ok = false; return true; }
            QRect r = tw->visualItemRect(pendingItem); r.setLeft(0); r.setWidth(tw->viewport()->width());
            const QPoint tl = tw->viewport()->mapToGlobal(r.topLeft());
            const int right = tl.x() + r.width();
            return truth(std::abs(t.x() - (right + 5)) <= 2 && std::abs(t.y() - tl.y()) <= 2, QString(" (tip %1,%2, row right %3 top %4)").arg(t.x()).arg(t.y()).arg(right).arg(tl.y()));
        }
    }
    if (what.startsWith("mc")) {                          // the month calendar SELECTOR
        QObject *o = find(arg, why);
        Mc *m = mcOf(o);
        if (!m) { *got = "no month calendar"; *ok = false; return true; }
        const QDate f = mcFirstShown(*m);
        if (what == "mcTitle") {
            *got = QString(MONTHS[m->cal->monthShown() - 1]) + " " + QString::number(m->cal->yearShown());
            QString w = want;
            if (want == "@next") { const QDate n = pickedDay.addMonths(1); w = QString(MONTHS[n.month() - 1]) + " " + QString::number(n.year()); }
            *ok = *got == w; return true;
        }
        if (what == "mcBold" || what == "mcBoldIn") {
            QStringList v;
            for (int k = 0; k < 42; ++k) {
                const QDate d = f.addDays(k);
                if (what == "mcBoldIn" && d.month() != m->cal->monthShown()) continue;
                if (m->cal->dateTextFormat(d).fontWeight() == QFont::Bold) v << d.toString("yyyy-MM-dd");
            }
            *got = v.join(','); *ok = *got == want; return true;
        }
        if (what == "mcFits") {
            QWidget *box = m->cal->parentWidget();
            const bool yes = box->sizeHint().width() <= box->width() + 1;
            *got = yes ? "True" : QString("False (needs %1, has %2)").arg(box->sizeHint().width()).arg(box->width());
            *ok = (*got).compare(want, Qt::CaseInsensitive) == 0; return true;
        }
        if (what == "mcSel") { *got = m->sel.toString("yyyy-MM-dd"); *ok = want == "@picked" ? m->sel == pickedDay : *got == want; return true; }
        if (what == "mcSelShown") {                       // some other control of the dialog shows the selected day as Month D, YYYY
            const QString text = QString(MONTHS[m->sel.month() - 1]) + " " + QString::number(m->sel.day()) + ", " + QString::number(m->sel.year());
            QWidget *root = m->cal->window();
            bool yes = false;
            for (QWidget *w : root->findChildren<QWidget *>()) if (w->isVisible() && !m->cal->parentWidget()->isAncestorOf(w) && plain(widgetText(w)).trimmed() == text) yes = true;
            *got = yes ? "True" : "False (" + text + " not shown)";
            *ok = (*got).compare(want, Qt::CaseInsensitive) == 0; return true;
        }
    }
    Dlg *d = layoutMark.d;
    if (!d || !dialogs.count(d->key)) { *got = "no marklayout"; *ok = false; return true; }
    const std::vector<QRect> now = layoutNow(d);
    if (now.size() != layoutMark.rects.size()) { *got = "the number of controls changed"; *ok = false; return true; }
    const QStringList fields = want.split(' ', Qt::SkipEmptyParts);
    if (what == "delta" || what == "right") {
        const size_t k = arg.toUInt();
        if (k >= now.size()) { *got = "no control " + arg; *ok = false; return true; }
        const QRect a = layoutMark.rects[k], b = now[k];
        if (what == "right") {
            const int r = (b.x() + b.width()) - (a.x() + a.width());
            *got = QString::number(r); *ok = fieldOk(want, r, now); return true;
        }
        const double v[4] = {(double)b.x() - a.x(), (double)b.y() - a.y(), (double)b.width() - a.width(), (double)b.height() - a.height()};
        *got = QString("%1 %2 %3 %4").arg(v[0]).arg(v[1]).arg(v[2]).arg(v[3]);
        *ok = fields.size() == 4;
        for (int i = 0; i < 4 && *ok; ++i) *ok = fieldOk(fields[i], v[i], now);
        return true;
    }
    if (what == "scaled") {                               // every control is the marked one times F, within 2 pixels
        const double f = arg.toDouble();
        bool yes = true; QString bad;
        for (size_t k = 0; k < now.size(); ++k) {
            const QRect a = layoutMark.rects[k], b = now[k];
            const int av[4] = {a.x(), a.y(), a.width(), a.height()}, bv[4] = {b.x(), b.y(), b.width(), b.height()};
            for (int i = 0; i < 4; ++i) if (std::abs(bv[i] - f * av[i]) > 2) { yes = false; if (bad.isEmpty()) bad = QString(" (control %1: %2 %3 %4 %5 was %6 %7 %8 %9)").arg(k).arg(bv[0]).arg(bv[1]).arg(bv[2]).arg(bv[3]).arg(av[0]).arg(av[1]).arg(av[2]).arg(av[3]); }
        }
        *got = yes ? "True" : "False" + bad; *ok = (*got).compare(want, Qt::CaseInsensitive) == 0; return true;
    }
    if (what == "unchanged") {                            // the client area and every control as marked
        const bool yes = d->client->size() == layoutMark.client && now == layoutMark.rects;
        *got = yes ? "True" : QString("False (client %1x%2, marked %3x%4)").arg(d->client->width()).arg(d->client->height()).arg(layoutMark.client.width()).arg(layoutMark.client.height());
        *ok = (*got).compare(want, Qt::CaseInsensitive) == 0; return true;
    }
    if (what == "limits") {                               // the client area's minimum width, height, maximum width, height
        const QSize lo = d->client->minimumSize(), hi = d->client->maximumSize();
        const double v[4] = {(double)lo.width(), (double)lo.height(), (double)hi.width(), (double)hi.height()};
        *got = QString("%1 %2 %3 %4").arg(v[0]).arg(v[1]).arg(v[2]).arg(v[3]);
        *ok = fields.size() == 4;
        for (int i = 0; i < 4 && *ok; ++i) *ok = fieldOk(fields[i], v[i], now);
        return true;
    }
    return false;
}

GdiLayer *layerOver(QWidget *w) {                      // the drawing layer whose top left is the widget's (one per control that draws)
    if (!w || !w->window()) return nullptr;
    const QPoint at = w->mapTo(w->window(), QPoint(0, 0));
    for (QWidget *c : w->window()->findChildren<QWidget *>())   // dynamic_cast: GdiLayer is no Q_OBJECT, so findChildren<GdiLayer *> would take any widget
        if (auto *g = dynamic_cast<GdiLayer *>(c)) if (g->isVisible() && g->mapTo(g->window(), QPoint(0, 0)) == at) return g;
    return nullptr;
}

/* v0.25.0: a step's {...} values, for tests whose program shows where it drew (OodFlowChart's tests write
   "probes: ID x y ...; ID ..." in a static; the page's steps read it with JavaScript):
     {probe ID K}         the Kth number (from 1) of the row ID of the top dialog's "probes:" text
     {layerw SELECTOR}    the width of the drawing layer over the control, {layerh SELECTOR} its height
   each with an optional whole number added, as {probe P 1 -110}.  A null string when one cannot be had yet. */
QString stepValues(const QString &line, QString *why) {
    QString out; int at = 0;
    static const QRegularExpression value(R"(\{(?:probe|layerw|layerh) [^}]*\})");
    while (true) {
        const QRegularExpressionMatch vm = value.match(line, at);
        const int open = vm.hasMatch() ? vm.capturedStart() : -1;
        if (open < 0) { out += line.mid(at); break; }
        const int close = line.indexOf('}', open);
        if (close < 0) { *why = "a { with no }"; return QString(); }
        out += line.mid(at, open - at);
        QStringList p = line.mid(open + 1, close - open - 1).split(' ', Qt::SkipEmptyParts);
        long add = 0;
        if (p.size() > 1 && QRegularExpression("^[+-]\\d+$").match(p.last()).hasMatch()) add = p.takeLast().toLong();
        long v = 0;
        if (p.value(0) == "probe" && p.size() == 3) {
            QWidget *top = topDialog(); QString text;
            if (top) for (QLabel *l : top->findChildren<QLabel *>()) if (plain(l->text()).startsWith("probes:")) { text = plain(l->text()); break; }
            if (text.isEmpty()) { *why = "no probes: text in the top dialog"; return QString(); }
            bool found = false;
            for (const QString &row : text.mid(7).split(';')) {
                const QStringList f = row.split(' ', Qt::SkipEmptyParts);
                if (f.value(0) != p[1]) continue;
                const int k = p[2].toInt();
                if (k < 1 || k >= f.size()) { *why = "probe " + p[1] + " has no number " + p[2]; return QString(); }
                v = qRound(f[k].toDouble()); found = true; break;
            }
            if (!found) { *why = "no probe " + p[1]; return QString(); }
        } else if ((p.value(0) == "layerw" || p.value(0) == "layerh") && p.size() >= 2) {
            QString w2; QObject *o = find(p.mid(1).join(' '), &w2);
            GdiLayer *g = o && o->isWidgetType() ? layerOver(static_cast<QWidget *>(o)) : nullptr;
            if (!g) { *why = o ? QString("no drawing layer over ") + p.mid(1).join(' ') : w2; return QString(); }
            v = p[0] == "layerw" ? g->width() : g->height();
        } else { *why = "unknown value {" + p.join(' ') + "}"; return QString(); }
        out += QString::number(v + add);
        at = close + 1;
    }
    return out;
}

void stepFailed(const QString &line, const QString &why) {
    fflush(stdout);
    fprintf(stderr, "oodqt: STEP FAILED: %s (%s)\n", qPrintable(line), qPrintable(why));
    fflush(stderr);
    std::_Exit(3);
}

/* v0.44.0: exercise SECONDS: use whatever the program shows as a curious person would, each thing once: type in every field, pick in
 * every list, turn every tab, press every button and menu item, answer every message box, then close.  A window that an action opens
 * is used and closed before its owner goes on.  Each action is told on stderr before it happens, so that an error or a crash that
 * follows has its cause above it.  The order is fixed: two runs do the same. */
struct Exercise {
    QSet<QString> done;
    QElapsedTimer all, idle, closing;
    QPointer<QWidget> closed;
    int count = 0, stuck = 0, limit = 0;
    bool started = false;
    static void say(const QString &what) { fflush(stdout); fprintf(stderr, "oodqt: exercise: %s\n", qPrintable(what.simplified())); fflush(stderr); }
    static void mouse(QWidget *w, QPoint at, Qt::MouseButton b, bool twice = false) {
        const QPointF g = w->mapToGlobal(at);
        QPointer<QWidget> alive(w);
        auto send = [&](QEvent::Type t, Qt::MouseButtons held) { if (alive) { QMouseEvent e(t, QPointF(at), g, b, held, Qt::NoModifier); QApplication::sendEvent(alive, &e); } };
        send(QEvent::MouseButtonPress, b); send(QEvent::MouseButtonRelease, Qt::NoButton);
        if (twice) { send(QEvent::MouseButtonDblClick, b); send(QEvent::MouseButtonRelease, Qt::NoButton); }
        if (alive && b == Qt::RightButton) { QContextMenuEvent e(QContextMenuEvent::Mouse, at, g.toPoint()); QApplication::sendEvent(alive, &e); }
    }
    static void key(QWidget *w, int k, const QString &text = QString()) {
        QPointer<QWidget> alive(w);
        w->setFocus(Qt::TabFocusReason);
        QKeyEvent down(QEvent::KeyPress, k, Qt::NoModifier, text), up(QEvent::KeyRelease, k, Qt::NoModifier, text);
        if (alive) QApplication::sendEvent(alive, &down);
        if (alive) QApplication::sendEvent(alive, &up);
    }
    // the first time for this thing in this window: say it and answer true
    bool first(const QString &window, const QString &what) {
        const QString k = window + "|" + what;
        if (done.contains(k)) return false;
        done.insert(k); ++count; idle.restart();
        say(what + " in \"" + window + "\"");
        return true;
    }
    bool menu(const QString &window, const QList<QAction *> &actions, const QString &path) {
        for (QAction *a : actions) {
            if (a->isSeparator() || !a->isVisible() || !a->isEnabled()) continue;
            const QString name = path + plain(a->text()).section('\t', 0, 0);
            if (a->menu()) { if (path.count('/') < 5 && menu(window, a->menu()->actions(), name + "/")) return true; }
            else if (first(window, "menu " + name)) { a->trigger(); return true; }
        }
        return false;
    }
    bool act(QWidget *top, const QString &window) {
        QList<QWidget *> kids = top->findChildren<QWidget *>(), buttons;
        std::map<QString, int> nth;
        auto name = [&](const QString &kind) { return kind + " " + QString::number(++nth[kind]); };
        for (QWidget *w : kids) {
            if (!w->isVisible() || !w->isEnabled() || w->window() != top) continue;
            if (auto *b = qobject_cast<QAbstractButton *>(w)) { if (!w->objectName().startsWith("qt_")) buttons << b; continue; }
            if (auto *e = qobject_cast<QLineEdit *>(w)) { const QString n = name("edit"); if (!e->isReadOnly() && first(window, "type 7 in " + n)) { key(e, Qt::Key_7, "7"); return true; } continue; }
            if (auto *e = qobject_cast<QPlainTextEdit *>(w)) { const QString n = name("multi-line edit"); if (!e->isReadOnly() && first(window, "type a in " + n)) { key(e, Qt::Key_A, "a"); return true; } continue; }
            if (auto *c = qobject_cast<QComboBox *>(w)) { const QString n = name("combo box"); if (c->count() && first(window, "Down in " + n)) { key(c, Qt::Key_Down); return true; } continue; }
            if (auto *t = qobject_cast<QTabBar *>(w)) { const QString n = name("tab"); for (int i = 0; i < t->count(); ++i) if (i != t->currentIndex() && first(window, "turn " + n + " to " + t->tabText(i))) { t->setCurrentIndex(i); return true; } continue; }
            if (auto *v = qobject_cast<QAbstractItemView *>(w); v && v->model() && v->objectName() != "qt_calendar_calendarview") {
                const QString n = name("list or tree");
                for (int r = 0; r < qMin(3, v->model()->rowCount(v->rootIndex())); ++r) {
                    const QRect at = v->visualRect(v->model()->index(r, 0, v->rootIndex()));
                    if (!at.isValid() || !v->viewport()->rect().contains(at.center())) continue;
                    const QString row = "item " + QString::number(r + 1) + " of " + n;
                    if (first(window, "click " + row)) { mouse(v->viewport(), at.center(), Qt::LeftButton); return true; }
                    if (r == 0 && first(window, "double-click " + row)) { mouse(v->viewport(), at.center(), Qt::LeftButton, true); return true; }
                    if (r == 0 && first(window, "right-click " + row)) { mouse(v->viewport(), at.center(), Qt::RightButton); return true; }
                }
                if (first(window, "Down and F2 in " + n)) { key(v, Qt::Key_Down); key(v, Qt::Key_F2); return true; }
                if (auto *t = qobject_cast<QTreeWidget *>(v); t && !t->isHeaderHidden()) for (int c = 0; c < qMin(3, t->columnCount()); ++c)
                    if (first(window, "click header " + QString::number(c + 1) + " of " + n)) { emit t->header()->sectionClicked(c); return true; }
                continue;
            }
            if (qobject_cast<QAbstractSlider *>(w) && !w->objectName().startsWith("qt_") && !qobject_cast<QAbstractScrollArea *>(w->parentWidget()->parentWidget())) { const QString n = name("slider"); if (first(window, "Right in " + n)) { key(w, Qt::Key_Right); return true; } continue; }
            if (w->objectName() == "ood-dtp") { const QString n = name("date picker"); if (first(window, "Up in " + n)) { key(w, Qt::Key_Up); return true; } continue; }
        }
        for (QWidget *w : kids) if (auto *bar = qobject_cast<QMenuBar *>(w)) if (bar->isVisible() && menu(window, bar->actions(), "")) return true;
        if (first(window, "right-click the window")) { QWidget *at = top->childAt(3, top->height() - 3); mouse(at ? at : top, QPoint(1, 1), Qt::RightButton); return true; }
        // the buttons last, and of them those that end the dialog very last
        for (int ending = 0; ending < 2; ++ending) for (QWidget *w : buttons) {
            auto *b = static_cast<QAbstractButton *>(w);
            const QString text = plain(b->text()), low = text.toLower();
            const bool ends = low == "ok" || low == "cancel" || low == "close" || low == "quit" || low == "exit" || low == "done" || low == "abort" || low == "finish" || low.startsWith("sign out") || low.startsWith("log out");
            if (ends != (ending == 1)) continue;
            if (first(window, "press " + name(text.isEmpty() ? "picture button" : "button " + text))) { b->click(); return true; }
        }
        return false;
    }
    // true when there is no more to do
    bool tick() {
        if (!started) { started = true; all.start(); idle.start(); }
        if (all.elapsed() > limit * 1000) { say("time is up after " + QString::number(count) + " actions"); return true; }
        for (QWidget *w : QApplication::topLevelWidgets()) if (auto *m = qobject_cast<QMenu *>(w); m && m->isVisible()) {
            if (!menu("context menu", m->actions(), "")) idle.restart();
            m->hide(); return false;
        }
        QWidget *top = topDialog();
        for (QWidget *w : QApplication::topLevelWidgets()) if (w->isVisible() && w->inherits("QDialog") && w != top && w->isModal() && !qobject_cast<QMessageBox *>(w) && !dynamic_cast<OodDialog *>(w)) { say("close " + w->windowTitle()); static_cast<QDialog *>(w)->reject(); return false; }
        for (QWidget *w : QApplication::topLevelWidgets()) if (auto *mb = qobject_cast<QMessageBox *>(w); mb && mb->isVisible() && !mb->buttons().isEmpty()) {
            say("answer message box \"" + mb->windowTitle() + "\": " + mb->text().left(160)); ++count; idle.restart();
            mb->buttons().first()->click(); return false;
        }
        if (!top) { if (idle.elapsed() < 8000) return false; say("no window is left after " + QString::number(count) + " actions"); return true; }
        const QString window = top->windowTitle();
        if (act(top, window)) return false;
        if (closed != top) { closed = top; closing.start(); say("close \"" + window + "\""); idle.restart(); top->close(); return false; }
        if (closing.elapsed() > 4000) { say("STUCK: \"" + window + "\" does not close; " + QString::number(count) + " actions");
            for (auto &kv : dialogs) say("  dialog " + QString::number(kv.first) + " \"" + kv.second->win->windowTitle() + "\"" + (kv.second->win->isVisible() ? "" : " hidden") + (kv.second->win->isWindow() ? "" : " child") + (kv.second->win->isEnabled() ? "" : " disabled"));
            return true; }
        return false;
    }
} *exercise = nullptr;

void stepTick() {
    if (!steps || steps->at >= steps->lines.size()) { if (steps) steps->timer.stop(); return; }
    if (steps->glide.isActive()) return;                  // v0.36.0: a glide in progress; its own timer ends the step
    if (steps->sleepUntil >= 0) {
        if (steps->since.elapsed() < steps->sleepUntil) return;
        steps->sleepUntil = -1; steps->at++; steps->since.restart(); return;
    }
    QString line = steps->lines[steps->at].trimmed();
    if (line.isEmpty() || line.startsWith('#')) { steps->at++; return; }
    if (line.contains("{probe ") || line.contains("{layerw ") || line.contains("{layerh ")) {   // v0.25.0: {probe ID K [+-D]}, {layerw SEL [+-D]}, {layerh SEL [+-D]}: numbers the program shows (other braces are JavaScript's)
        QString why2; const QString subbed = stepValues(line, &why2);
        if (subbed.isNull()) { if (steps->since.elapsed() > 5000) stepFailed(line, why2); return; }
        line = subbed;
    }
    const QString verb = line.section(' ', 0, 0), rest = line.section(' ', 1);
    QString why;
    auto done = [&] { fprintf(stderr, "oodqt: step %d ok: %s\n", steps->at + 1, qPrintable(line)); steps->at++; steps->since.restart(); };
    if (verb == "exercise") {                             // v0.44.0: exercise SECONDS (30), one action at a time, when the program is idle
        if (!exercise) { exercise = new Exercise; exercise->limit = rest.toInt() > 0 ? rest.toInt() : 30; steps->since.restart(); }
        static int seen = 0;                              // only when the program is done with the last thing (or has not been idle for 15 s)
        if (steps->since.elapsed() < 150 || (idleWaits == seen && steps->since.elapsed() < 15000)) return;
        seen = idleWaits;
        steps->since.restart();
        if (exercise->tick()) { delete exercise; exercise = nullptr; done(); }
        return;
    }
    if (verb == "sleep") { steps->sleepUntil = rest.toInt(); steps->since.restart(); return; }
    if (verb == "shot") {
        if (QWidget *w = deliverPanel && deliverPanel->isVisible() ? deliverPanel : topDialog()) if (!steps->shots.isEmpty()) {   // the deliver panel covers the page when shown
            // the window, with the tool tip box painted where it stands (it is a window of its own, as on Windows)
            const QPoint origin = w->mapToGlobal(QPoint(0, 0));
            QRect area(origin, w->size());
            const bool tip = tipBox.el && tipBox.el->isVisible();
            if (tip) area = area.united(tipBox.el->geometry());
            QPixmap shot(area.size());
            shot.fill(QColor(240, 240, 240));
            QPainter p(&shot);
            p.drawPixmap(origin - area.topLeft(), w->grab());
            if (tip) p.drawPixmap(tipBox.el->pos() - area.topLeft(), tipBox.el->grab());
            p.end();
            shot.save(steps->shots + "/" + rest.trimmed() + ".png");
        }
        done(); return;
    }
    if (verb == "expect") {
        bool ok = false; QString got;
        if (qtExpect(rest, &ok, &got, &why) || translatedExpect(rest, &ok, &got, &why)) {
            const QString want = rest.section(" ==> ", 1);    // v0.34.0: ==> /RE/ matches the answer as a regular expression, as text=/RE/
            if (!ok && want.size() > 2 && want.startsWith('/') && want.endsWith('/'))
                ok = QRegularExpression(want.mid(1, want.size() - 2)).match(got).hasMatch();
            if (ok && got != want) fprintf(stderr, "oodqt: step %d got %s\n", steps->at + 1, qPrintable(got.left(200)));   // v0.36.0: a measure (>N, <N, /RE/) is logged, as the page's eval logs
            if (ok) { done(); return; }
            if (steps->since.elapsed() > 5000) stepFailed(line, "got " + got);
            return;
        }
    }
    if (verb == "eval" || (verb == "expect" && !rest.startsWith("text ") && !rest.startsWith("value ") && !rest.startsWith("size ") && !rest.startsWith("moved ") && !rest.startsWith("pixel ")))
        stepFailed(line, "a JavaScript step: give this test a Qt steps file, NAME.qt.steps in oodialog-qt6/tests/steps");
    if (verb == "expect") {                               // expect text|value|size SELECTOR ==> VALUE  (the Qt dialect; size is "W H" in pixels)
        const QString what = rest.section(' ', 0, 0), sel = rest.section(' ', 1).section(" ==> ", 0, 0), want = rest.section(" ==> ", 1);
        QObject *o = find(sel, &why);
        auto *ow = qobject_cast<QWidget *>(o);
        if (what == "moved") {                            // expect moved SELECTOR ==> True: changed since mark
            const QString now = o ? pictureState(o) : QString();
            const QString moved = o && now != markedState ? "True" : "False";
            if (moved.compare(want, Qt::CaseInsensitive) == 0) { done(); return; }
            if (steps->since.elapsed() > 5000) stepFailed(line, "got " + moved + " (" + now + ")");
            return;
        }
        if (what == "pixel") {                            // v0.43.0: expect pixel SELECTOR @ x y ==> #rrggbb: the colour the widget shows there
            const QStringList at = sel.section(" @ ", 1).split(' ', Qt::SkipEmptyParts);
            auto *pw = qobject_cast<QWidget *>(find(sel.section(" @ ", 0, 0), &why));
            const QString colour = pw ? pw->grab(QRect(at.value(0).toInt(), at.value(1).toInt(), 1, 1)).toImage().pixelColor(0, 0).name() : why;
            if (colour == want) { done(); return; }
            if (steps->since.elapsed() > 5000) stepFailed(line, "got " + colour);
            return;
        }
        const QString got = what == "size" ? (ow ? QString::number(ow->width()) + " " + QString::number(ow->height()) : QString()) : o ? valueOf(o) : QString();
        bool fits = o && got == want;
        if (o && !fits && what == "value") {              // v0.21.0: A..B a whole number in that range; +N (or -N) more than markvalue's
            const QRegularExpressionMatch r = QRegularExpression(R"(^(-?\d+)\.\.(-?\d+)$)").match(want);
            bool num = false; const int g = got.toInt(&num);
            if (num && r.hasMatch()) fits = g >= r.captured(1).toInt() && g <= r.captured(2).toInt();
            else if (num && QRegularExpression(R"(^[+-]\d+$)").match(want).hasMatch()) fits = g - steps->marked.toInt() == want.toInt();
        }
        if (fits) { done(); return; }
        if (steps->since.elapsed() > 5000) stepFailed(line, o ? "got " + got : why);
        return;
    }
    if (verb == "watchpixel") {                           // v0.24.0: watchpixel SELECTOR @ x y: record the colours a drawing layer over that widget shows there
        QString why; QObject *o = find(rest.section(" @ ", 0, 0), &why);
        if (!o || !o->isWidgetType()) { if (steps->since.elapsed() > 5000) stepFailed(line, why); return; }
        const QStringList at = rest.section(" @ ", 1).split(' ', Qt::SkipEmptyParts);
        gdiWatch.target = static_cast<QWidget *>(o); gdiWatch.at = QPoint(at.value(0).toInt(), at.value(1).toInt()); gdiWatch.seen.clear();
        done(); return;
    }
    if (verb == "clearseen") { gdiWatch.seen.clear(); done(); return; }
    if (verb == "markvalue") {                            // v0.21.0: remember a control's value, for expect value ... ==> +N
        QString why; QObject *o = find(rest, &why);
        if (!o) { if (steps->since.elapsed() > 5000) stepFailed(line, why); return; }
        steps->marked = valueOf(o); done(); return;
    }
    if (verb == "wait" || verb == "click" || verb == "fill" || verb == "select") {
        QString sel = rest, value;
        if (verb == "fill" || verb == "select") { sel = rest.section(" => ", 0, 0); value = rest.section(" => ", 1); }
        QObject *o = find(sel, &why);
        if (!o) { if (steps->since.elapsed() > 10000) stepFailed(line, why); return; }
        if (verb == "click") {
            if (auto *a = qobject_cast<QAction *>(o)) {
                if (a->menu()) {
                    auto *bar = topDialog()->findChild<QMenuBar *>("ood-menubar");
                    a->menu()->popup(bar ? bar->mapToGlobal(bar->actionGeometry(a).bottomLeft()) : QPoint(0, 0));
                } else if (a->isEnabled()) {          // a grayed item does nothing and the menu stays open, as on Windows
                    a->trigger();
                    for (QWidget *w : QApplication::topLevelWidgets()) if (auto *m = qobject_cast<QMenu *>(w)) m->hide();
                }
            }
            else if (auto *pop = dynamic_cast<OodDtpPop *>(o)) {   // a day of the open calendar: the first cell with that number
                for (int i = 0; i < 42; ++i) if (QString::number(pop->first().addDays(i).day()) == pendingDtp.s) { pop->pressAt(pop->cellRect(i).center()); break; }
            }
            else if (auto *dp = dynamic_cast<OodDtp *>(o)) {
                if (pendingDtp.kind == 1) dp->pickField(dp->fields[pendingDtp.n]);
                else if (pendingDtp.kind == 2) dp->pickField(dp->fieldOfCb(pendingDtp.s));
                else if (pendingDtp.kind == 3) dp->spin(pendingDtp.n == 0 ? 1 : -1);
                else if (pendingDtp.kind == 4) { dp->box->setChecked(!dp->box->isChecked()); dp->boxChanged(); }
                else { dp->repaint(); QMouseEvent pr(QEvent::MouseButtonPress, QPointF(dp->rect().center()), QPointF(dp->mapToGlobal(dp->rect().center())), Qt::LeftButton, Qt::LeftButton, Qt::NoModifier); QApplication::sendEvent(dp, &pr); }   // its centre, as Playwright clicks
            }
            else if (auto *tw = qobject_cast<QTreeWidget *>(o); tw && pendingCol >= 0) emit tw->header()->sectionClicked(pendingCol);
            else if (auto *tw = qobject_cast<QTreeWidget *>(o); tw && pendingItem) {
                if (tw->objectName() == "ood-lv") {
                    syntheticMouse = true;
                    if (!pendingCheck) tw->setCurrentItem(pendingItem);   // a current row first: focus would make row 0 current; a check box click selects nothing
                    tw->setFocus();
                    if (pendingCheck && pendingItem->data(0, Qt::UserRole + 8).isValid()) tw->setProperty("oodStateClick", true);   // a STATE picture check box
                    else if (pendingCheck) pendingItem->setCheckState(0, pendingItem->checkState(0) == Qt::Checked ? Qt::Unchecked : Qt::Checked);
                    emit tw->itemClicked(pendingItem, 0); syntheticMouse = false;
                }
                else { syntheticMouse = true; tw->setCurrentItem(pendingItem); tw->setFocus(); emit tw->itemClicked(pendingItem, 0); syntheticMouse = false; }   // (v0.33.0: a click, so a second one edits)
            }
            else if (auto *bar = qobject_cast<QTabBar *>(o); bar && pendingTab >= 0) { bar->setCurrentIndex(pendingTab); if (bar->focusPolicy() & Qt::ClickFocus) bar->setFocus(Qt::MouseFocusReason); }   // v0.29.0: and the focus, as a click gives it
            else if (auto *b = qobject_cast<QAbstractButton *>(o)) b->click();
            else if (auto *w = qobject_cast<QWidget *>(o)) { w->setFocus(); QMouseEvent p(QEvent::MouseButtonRelease, QPointF(2, 2), QPointF(2, 2), Qt::LeftButton, Qt::NoButton, Qt::NoModifier); QApplication::sendEvent(w, &p); }
        }
        if (verb == "fill") {
            if (auto *e = qobject_cast<QLineEdit *>(o)) { e->setFocus(); e->selectAll(); e->insert(value); }
            else if (auto *t = qobject_cast<QPlainTextEdit *>(o)) { t->setFocus(); t->setPlainText(value); }
            else if (auto *sl = qobject_cast<QSlider *>(o)) { sl->setValue(value.toInt()); emit sl->sliderMoved(sl->value()); emit sl->sliderReleased(); }   // v0.21.0: a track bar dragged to the value, then let go
            else if (auto *e = dynamic_cast<OodDtp *>(o)) {   // (the old page's date input: yyyy-MM-dd or HH:mm:ss; the part not given is kept)
                e->setFocus();
                QDateTime t = e->date;
                if (value.contains(':')) t.setTime(QTime::fromString(value, "HH:mm:ss")); else t.setDate(QDate::fromString(value, "yyyy-MM-dd"));
                if (t.isValid()) e->user(t);
            }
            for (auto &kv : dialogs) for (auto &cc : kv.second->ctrls) if (cc.second.main == o) cc.second.modified = true;
        }
        if (verb == "select") {
            if (auto *c = qobject_cast<QComboBox *>(o)) {   // by its text, or #N by its index (the Qt dialect)
                const int i = value.startsWith('#') ? value.mid(1).toInt() : c->findText(value);
                c->setCurrentIndex(i); emit c->activated(i);
            }
            if (auto *l = qobject_cast<QListWidget *>(o)) {
                const QStringList names = value.split(" | ");  // A | B: several, in a list box that takes several, as control clicks (v0.32.0)
                if (names.size() > 1 && l->selectionMode() != QAbstractItemView::SingleSelection) {
                    l->clearSelection();
                    for (const QString &n : names) { auto f = l->findItems(n, Qt::MatchExactly); if (!f.isEmpty()) l->setCurrentItem(f[0], QItemSelectionModel::Select); }
                } else { auto f = l->findItems(value, Qt::MatchExactly); if (!f.isEmpty()) l->setCurrentItem(f[0]); }
            }
        }
        done(); return;
    }
    if (verb == "resize") {                               // resize SELECTOR => W H: the dialog's client area to W x H pixels
        QObject *o = find(rest.section(" => ", 0, 0), &why);
        auto *w = qobject_cast<QWidget *>(o);
        Dlg *hit = nullptr;
        for (auto &kv : dialogs) if (w && kv.second->win == w->window()) hit = kv.second;
        if (!hit) { if (steps->since.elapsed() > 10000) stepFailed(line, why.isEmpty() ? "no dialog" : why); return; }
        const QStringList wh = rest.section(" => ", 1).split(' ', Qt::SkipEmptyParts);
        auto size = [&](const QString &v, int marked) {   // N pixels; +N or -N from the marked layout; xF times it
            if ((v.startsWith('+') || v.startsWith('-')) && layoutMark.d == hit) return marked + v.toInt();
            if (v.startsWith('x') && layoutMark.d == hit) return qRound(marked * v.mid(1).toDouble());
            return v.toInt();
        };
        const int cw = size(wh.value(0), layoutMark.client.width()), ch = size(wh.value(1), layoutMark.client.height());
        hit->sizingByPlayer = true;                       // as the user sizes it (RESIZING)
        hit->win->resize(hit->win->width() + cw - hit->client->width(), hit->win->height() + ch - hit->client->height());
        done(); return;
    }
    if (verb == "drag") {                                 // drag SELECTOR => N: a track bar's thumb to N, then let go
        auto *s = qobject_cast<QSlider *>(find(rest.section(" => ", 0, 0), &why));
        if (!s) { if (steps->since.elapsed() > 10000) stepFailed(line, why.isEmpty() ? "not a track bar" : why); return; }
        const int to = rest.section(" => ", 1).toInt();
        s->setSliderDown(true);
        s->setSliderPosition(to);                         // sliderMoved: DRAG
        s->setSliderDown(false);                          // sliderReleased: ENDTRACK
        done(); return;
    }
    if (verb == "type") {                                 // type TEXT: into whatever has the focus, a key at a time
        QWidget *f = QApplication::focusWidget();
        if (!f) { if (steps->since.elapsed() > 5000) stepFailed(line, "nothing has the focus"); return; }
        for (const QChar ch : rest) {                     // with the key a keyboard reports for the character (Qt's key is its code)
            static const QString shifted = "~!@#$%^&*()_+{}|:\"<>?";
            const int key = ch.isLetter() ? ch.toUpper().unicode() : ch.unicode() < 128 ? ch.unicode() : 0;
            const Qt::KeyboardModifiers mods = (ch.isUpper() || shifted.contains(ch)) ? Qt::ShiftModifier : Qt::NoModifier;
            QKeyEvent down(QEvent::KeyPress, key, mods, QString(ch));
            QKeyEvent up(QEvent::KeyRelease, key, mods, QString(ch));
            QApplication::sendEvent(f, &down);
            QApplication::sendEvent(f, &up);
        }
        done(); return;
    }
    if (verb == "vscroll") {                              // vscroll SELECTOR => N: a list-view or tree-view's vertical scroll bar moved N steps (v0.33.0; the page's scrollTop)
        auto *tw = qobject_cast<QTreeWidget *>(find(rest.section(" => ", 0, 0), &why));
        if (!tw) { if (steps->since.elapsed() > 10000) stepFailed(line, why); return; }
        tw->verticalScrollBar()->setValue(tw->verticalScrollBar()->value() + rest.section(" => ", 1).toInt());
        done(); return;
    }
    if (verb == "dropfiles") {                            // v0.22.0: dropfiles SELECTOR @ dx dy PATH [PATH ...]: files dropped from the desktop at that point
        QString why;                                      // (as Qt delivers a drop: to the widget under the point that takes drops, or its nearest ancestor that does)
        const bool refusal = rest.endsWith(" => refused");     // v0.24.0: ... => refused: the drop must be refused (and nothing is dropped)
        const QString body = refusal ? rest.left(rest.size() - 11) : rest;
        const QString sel = body.section(" @ ", 0, 0);
        const QStringList w = body.section(" @ ", 1).split(' ', Qt::SkipEmptyParts);
        auto *target = qobject_cast<QWidget *>(find(sel, &why));
        if (!target || w.size() < 3) { if (steps->since.elapsed() > 10000) stepFailed(line, target ? QString("dropfiles needs dx dy and a path") : why); return; }
        const QPoint p(w[0].toInt(), w[1].toInt());
        QList<QUrl> urls;
        for (int i = 2; i < w.size(); ++i) urls << QUrl::fromLocalFile(QFileInfo(w[i]).absoluteFilePath());
        QMimeData mime; mime.setUrls(urls);
        QWidget *under = target->childAt(p); if (!under) under = target;
        QWidget *recv = under; while (recv && !recv->acceptDrops()) recv = recv->parentWidget();
        if (!recv) { stepFailed(line, "nothing at that point takes drops"); return; }
        const QPoint lp = recv->mapFromGlobal(target->mapToGlobal(p));
        QDragEnterEvent enter(lp, Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
        QApplication::sendEvent(recv, &enter);
        if (refusal) { if (enter.isAccepted()) stepFailed(line, "the drop was taken"); else done(); return; }
        if (!enter.isAccepted()) { stepFailed(line, "the drop was refused"); return; }
        QDragMoveEvent move(lp, Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
        QApplication::sendEvent(recv, &move);
        QDropEvent drop(QPointF(lp), Qt::CopyAction, &mime, Qt::LeftButton, Qt::NoModifier);
        QApplication::sendEvent(recv, &drop);
        done(); return;
    }
    if (verb == "mouse") {                                // mouse move|down|up|wheel SELECTOR @ dx dy [delta]: as Playwright's mouse; rdown, rup, rclick: the right button
        const QString what = rest.section(' ', 0, 0), where = rest.section(' ', 1);
        QString sel = where.section(" @ ", 0, -2);
        const QStringList nums = where.section(" @ ", -1).split(' ', Qt::SkipEmptyParts);
        const bool thumb = sel.endsWith(" >> thumb");     // a scroll bar's thumb: from its centre (v0.24.0)
        if (thumb) sel.chop(9);
        auto *target = qobject_cast<QWidget *>(find(sel, &why));
        if (!target) { if (steps->since.elapsed() > 10000) stepFailed(line, why); return; }
        QPoint origin(0, 0);                              // a row or a cell: its top left, as the page's element
        if (sel.endsWith(".ood-title")) origin = QPoint(0, -30);   // the title bar: the window manager's, above the window
        static QPoint thumbAt;                            // (where the drag began: the thumb moves under it)
        if (auto *sb = qobject_cast<QScrollBar *>(target); sb && thumb && what != "down") origin = thumbAt;
        else if (auto *sb = qobject_cast<QScrollBar *>(target); sb && thumb) {
            QStyleOptionSlider opt; opt.initFrom(sb);
            opt.orientation = sb->orientation(); opt.minimum = sb->minimum(); opt.maximum = sb->maximum();
            opt.sliderPosition = sb->sliderPosition(); opt.sliderValue = sb->value(); opt.singleStep = sb->singleStep(); opt.pageStep = sb->pageStep();
            if (sb->orientation() == Qt::Horizontal) opt.state |= QStyle::State_Horizontal;
            origin = thumbAt = sb->style()->subControlRect(QStyle::CC_ScrollBar, &opt, QStyle::SC_ScrollBarSlider, sb).center();
        }
        if (auto *tw = qobject_cast<QTreeWidget *>(target); tw && pendingItem) {
            QRect r = tw->visualItemRect(pendingItem);
            if (pendingCell >= 0) r.setLeft(tw->columnViewportPosition(pendingCell));
            origin = tw->viewport()->mapTo(tw, r.topLeft());
        }
        const QPoint to = target->mapToGlobal(origin + QPoint(nums.value(0).toDouble(), nums.value(1).toDouble()));
        static QPoint at;                                 // where the player's pointer is
        static quint64 stamp = 1000;
        auto send = [&](QEvent::Type type, QPoint g, Qt::MouseButton b) {
            QWidget *top = target->window();
            QWidget *under = QApplication::widgetAt(g);
            if (!under || under->window() != top) under = target->childAt(target->mapFromGlobal(g));
            if (!under) under = target;
            QCursor::setPos(g);
            if (type == QEvent::MouseButtonPress && top->isWindow() && QApplication::activeWindow() != top && dlgOf(top))
                QApplication::setActiveWindow(top);      // v0.20.0: a press in a dialog that is not active makes it active, as the window manager does
            if (type == QEvent::MouseButtonPress)        // v0.20.0: as Qt does for a real press, the focus first goes to the widget that takes it on a click
                for (QWidget *f = under; f; f = f->parentWidget()) {
                    if (f->isEnabled() && (f->focusPolicy() & Qt::ClickFocus)) { if (!f->hasFocus()) f->setFocus(Qt::MouseFocusReason); break; }
                    if (f->isWindow()) break;
                }
            QMouseEvent ev(type, QPointF(under->mapFromGlobal(g)), QPointF(g), b, playerButtons, Qt::NoModifier);
            ev.setTimestamp(++stamp);
            QApplication::sendEvent(under, &ev);
        };
        if (what == "glide") {                            // v0.36.0: to the place at a set pace, as oodtest.py's glide: 4 pixels every 40 ms.  Each move is
            const QPoint from = at.isNull() ? to : at;     // sent by the glide timer; stepTick waits until the last one is sent, then the step is done
            const QPoint d = to - from;
            steps->glideTarget = target; steps->glideFrom = from; steps->glideTo = to;
            steps->glideN = std::max(1, std::max(std::abs(d.x()), std::abs(d.y())) / 4); steps->glideK = 0;
            const int stepNo = steps->at + 1; const QString text = line;
            steps->glide.disconnect();
            QObject::connect(&steps->glide, &QTimer::timeout, [stepNo, text] {
                if (!steps) return;
                const int k = ++steps->glideK;
                const QPoint g = steps->glideFrom + (steps->glideTo - steps->glideFrom) * k / steps->glideN;
                if (QWidget *t = steps->glideTarget) {
                    QWidget *under = QApplication::widgetAt(g);
                    if (!under || under->window() != t->window()) under = t->childAt(t->mapFromGlobal(g));
                    if (!under) under = t;
                    QCursor::setPos(g);
                    QMouseEvent ev(QEvent::MouseMove, QPointF(under->mapFromGlobal(g)), QPointF(g), Qt::NoButton, playerButtons, Qt::NoModifier);
                    ev.setTimestamp(QDateTime::currentMSecsSinceEpoch() & 0x7fffffff);
                    QApplication::sendEvent(under, &ev);
                }
                if (k >= steps->glideN) {
                    steps->glide.stop();
                    fprintf(stderr, "oodqt: step %d ok: %s\n", stepNo, qPrintable(text)); steps->at++; steps->since.restart();
                }
            });
            steps->glide.start(40);
            at = to;
            return;
        }
        if (what == "move" || what == "up" || what == "rup") {   // six steps from where the pointer was, as steps=6
            const QPoint from = at.isNull() ? to : at;
            for (int k = 1; k <= 6; ++k) send(QEvent::MouseMove, from + (to - from) * k / 6, Qt::NoButton);
        } else send(QEvent::MouseMove, to, Qt::NoButton);
        static QElapsedTimer lastDown; static QPoint lastDownAt;
        if (what == "rdown") { playerButtons |= Qt::RightButton; send(QEvent::MouseButtonPress, to, Qt::RightButton); }   // v0.33.0: the right button
        if (what == "rup") { playerButtons &= ~Qt::RightButton; send(QEvent::MouseButtonRelease, to, Qt::RightButton); }
        if (what == "rclick") {                           // v0.23.0 (REQ-00010375): a right click, as Playwright's click({button: 'right'}):
            playerButtons |= Qt::RightButton;             // press, the context-menu event (X11 and the browser on Linux give it on the press), release
            send(QEvent::MouseButtonPress, to, Qt::RightButton);
            QWidget *under = QApplication::widgetAt(to);
            if (!under || under->window() != target->window()) under = target->childAt(target->mapFromGlobal(to));
            if (!under) under = target;
            QContextMenuEvent cm(QContextMenuEvent::Mouse, under->mapFromGlobal(to), to, Qt::NoModifier);
            QApplication::sendEvent(under, &cm);
            playerButtons &= ~Qt::RightButton;
            send(QEvent::MouseButtonRelease, to, Qt::RightButton);
        }
        if (what == "down") {                             // a second press soon on the same spot is a double click, as Qt's window makes it
            playerButtons |= Qt::LeftButton;
            const bool twice = lastDown.isValid() && lastDown.elapsed() < QApplication::doubleClickInterval() && (to - lastDownAt).manhattanLength() < 4;
            send(QEvent::MouseButtonPress, to, Qt::LeftButton);
            if (twice) send(QEvent::MouseButtonDblClick, to, Qt::LeftButton);   // Qt 6: the press, then the double click
            if (qEnvironmentVariableIsSet("OODQT_DEBUG")) fprintf(stderr, "oodqt: mouse down%s at %d,%d over %s\n", twice ? " (double)" : "", to.x(), to.y(), qPrintable(QApplication::widgetAt(to) ? QApplication::widgetAt(to)->metaObject()->className() : QString("nothing")));
            if (twice) lastDown.invalidate(); else { lastDown.start(); lastDownAt = to; }
        }
        if (what == "up") { playerButtons &= ~Qt::LeftButton; send(QEvent::MouseButtonRelease, to, Qt::LeftButton); }
        if (what == "click" || what == "dblclick") {      // v0.25.0: Playwright's mouse.click and mouse.dblclick at the point (OodFlowChart's tests): press and release,
            for (int k = 0; k < (what == "click" ? 1 : 2); ++k) {   // twice for a double click, the second press followed by Qt's double-click event
                playerButtons |= Qt::LeftButton;
                send(QEvent::MouseButtonPress, to, Qt::LeftButton);
                if (k == 1) send(QEvent::MouseButtonDblClick, to, Qt::LeftButton);
                playerButtons &= ~Qt::LeftButton;
                send(QEvent::MouseButtonRelease, to, Qt::LeftButton);
            }
            lastDown.invalidate();
        }
        if (!QStringList{"move", "glide", "down", "up", "wheel", "rdown", "rup", "rclick", "click", "dblclick"}.contains(what))
            stepFailed(line, "the player has no mouse " + what);   // v0.25.0: was taken as a move
        if (what == "wheel") {                            // Playwright's deltaY: down is positive; Qt's angle: up is positive
            QWidget *under = target->childAt(target->mapFromGlobal(to));
            if (!under) under = target;
            const double dy = nums.value(2).toDouble();
            QWheelEvent ev(QPointF(under->mapFromGlobal(to)), QPointF(to), QPoint(0, -qRound(dy)), QPoint(0, dy > 0 ? -120 : 120), playerButtons, Qt::NoModifier, Qt::NoScrollPhase, false);
            ev.setTimestamp(++stamp);
            QApplication::sendEvent(under, &ev);
        }
        at = to;
        done(); return;
    }
    if (verb == "output") { done(); return; }             // output lines|count TEXT ==> WANT: checked by the runner on the program's output, after it ends
    if (verb == "pdf") {                                  // pdf K ==> PAGES ; text ; text: the Kth file delivered, read by pdfinfo and pdftotext, as the browser harness reads it
        const size_t k = rest.section(" ==> ", 0, 0).trimmed().toUInt();
        const QStringList parts = rest.section(" ==> ", 1).split(" ; ");
        if (k >= delivered.size()) { if (steps->since.elapsed() > 10000) stepFailed(line, "nothing delivered as " + QString::number(k)); return; }
        QProcess info; info.start("pdfinfo", {delivered[k].path}); info.waitForFinished(10000);
        QProcess totext; totext.start("pdftotext", {"-layout", delivered[k].path, "-"}); totext.waitForFinished(10000);
        if (info.exitCode() != 0) stepFailed(line, "pdfinfo: rc " + QString::number(info.exitCode()) + " " + QString::fromUtf8(info.readAllStandardError()).left(120));
        QString pages;
        for (const QString &l : QString::fromUtf8(info.readAllStandardOutput()).split('\n')) if (l.startsWith("Pages:")) pages = l.section(':', 1).trimmed();
        if (pages != parts.value(0).trimmed()) stepFailed(line, "pdfinfo: pages " + pages + ", expected " + parts.value(0).trimmed());
        const QString text = QString::fromUtf8(totext.readAllStandardOutput()).simplified();
        int at = 0;
        for (int i = 1; i < parts.size(); ++i) {
            const QString frag = parts[i].trimmed();
            const int found = text.indexOf(frag, at);
            if (found < 0) stepFailed(line, "pdftotext: '" + frag + "' not found (in order) in " + text.left(300));
            at = found + frag.size();
        }
        done(); return;
    }
    if (verb == "screenarea" || verb == "viewport") {                           // screenarea W H: the screen's free area is W by H at 0,0 (0 0: the screen's own); the dialogs are kept within it
        const QStringList v = rest.split(' ', Qt::SkipEmptyParts);
        reachArea = v.value(0).toInt() > 0 ? QRect(0, 0, v.value(0).toInt(), v.value(1).toInt()) : QRect();
        fitAll();
        done(); return;
    }
    if (verb == "scrollend") {                            // scrollend SELECTOR: scroll a list or tree to its end, as setting scrollTop to scrollHeight
        auto *v = qobject_cast<QAbstractScrollArea *>(find(rest, &why));
        if (!v) { if (steps->since.elapsed() > 10000) stepFailed(line, why.isEmpty() ? "not a scrolled view" : why); return; }
        v->verticalScrollBar()->setValue(v->verticalScrollBar()->maximum());
        done(); return;
    }
    if (verb == "marklayout") {                           // marklayout SELECTOR: its dialog's client size and controls, for delta, scaled, unchanged, limits
        Dlg *hit = dialogOf(qobject_cast<QWidget *>(find(rest, &why)));
        if (!hit) { if (steps->since.elapsed() > 10000) stepFailed(line, why.isEmpty() ? "no dialog" : why); return; }
        layoutMark = {hit, hit->client->size(), layoutNow(hit), pagesNow(hit), pageCtlsNow(hit)};
        fprintf(stderr, "oodqt: layout marked: client %dx%d, %d controls\n", layoutMark.client.width(), layoutMark.client.height(), (int)layoutMark.rects.size());
        done(); return;
    }
    if (verb == "mcpick") {                               // mcpick SELECTOR => D: click day D of the month shown, with the mouse
        QObject *o = find(rest.section(" => ", 0, 0), &why);
        Mc *m = mcOf(o);
        if (!m) { if (steps->since.elapsed() > 10000) stepFailed(line, why.isEmpty() ? "no month calendar" : why); return; }
        auto *view = m->cal->findChild<QTableView *>("qt_calendar_calendarview");
        const QDate day(m->cal->yearShown(), m->cal->monthShown(), rest.section(" => ", 1).toInt());
        const int k = mcFirstShown(*m).daysTo(day);
        const int col = k % 7 + (m->cal->verticalHeaderFormat() == QCalendarWidget::NoVerticalHeader ? 0 : 1), row = k / 7 + 1;
        const QRect r = view ? view->visualRect(view->model()->index(row, col)) : QRect();
        if (!day.isValid() || r.isEmpty()) stepFailed(line, "no cell for that day");
        pickedDay = day;
        const QPoint at = r.center();
        for (QEvent::Type t : {QEvent::MouseButtonPress, QEvent::MouseButtonRelease}) {
            QMouseEvent ev(t, at, view->viewport()->mapToGlobal(at), Qt::LeftButton, t == QEvent::MouseButtonPress ? Qt::LeftButton : Qt::NoButton, Qt::NoModifier);
            QApplication::sendEvent(view->viewport(), &ev);
        }
        done(); return;
    }
    if (verb == "mark") {                                 // mark SELECTOR: remember its picture and place, for expect moved
        QObject *o = find(rest, &why);
        if (!o) { if (steps->since.elapsed() > 10000) stepFailed(line, why); return; }
        markedState = pictureState(o);
        done(); return;
    }
    if (verb == "dismiss") {                              // the top message box's first button, or the newest of several dialogs' close box
        for (QWidget *w : QApplication::topLevelWidgets()) if (auto *mb = qobject_cast<QMessageBox *>(w); mb && mb->isVisible() && !mb->buttons().isEmpty()) {
            mb->buttons().first()->click(); done(); return;
        }
        Dlg *newest = nullptr; int shown = 0;
        for (auto &kv : dialogs) if (kv.second->win->isVisible() && kv.second->win->isWindow()) { newest = kv.second; ++shown; }
        if (shown > 1 && newest && !newest->noClose) newest->win->close();
        done(); return;
    }
    if (verb == "dblclick") {                             // dblclick SELECTOR => ITEM: a list box item, double-clicked
        QObject *o = find(rest.section(" => ", 0, 0), &why);
        auto *lw = qobject_cast<QListWidget *>(o);
        if (!lw) { if (steps->since.elapsed() > 10000) stepFailed(line, why.isEmpty() ? "not a list box" : why); return; }
        const auto hits = lw->findItems(rest.section(" => ", 1), Qt::MatchExactly);
        if (hits.isEmpty()) { if (steps->since.elapsed() > 10000) stepFailed(line, "no item " + rest.section(" => ", 1)); return; }
        lw->setFocus(); lw->setCurrentItem(hits.first());
        emit lw->itemDoubleClicked(hits.first());
        done(); return;
    }
    if (verb == "focus") {                                // focus SELECTOR: the widget, and its window, take the keys
        QObject *o = find(rest, &why);
        if (!o) { if (steps->since.elapsed() > 10000) stepFailed(line, why); return; }
        if (auto *w = qobject_cast<QWidget *>(o)) { w->window()->activateWindow(); w->setFocus(); }
        done(); return;
    }
    if (verb == "press") {                                // press KEY, Shift+F2, Control+k
        QStringList parts = rest.trimmed().split('+');
        QString k = parts.takeLast();
        if (k.size() == 4 && k.startsWith("Key") && k[3].isLetter()) k = k.mid(3).toLower();   // v0.29.0: Playwright's codes, KeyQ, Digit5
        else if (k.size() == 6 && k.startsWith("Digit") && k[5].isDigit()) k = k.mid(5);
        Qt::KeyboardModifiers mods;
        for (const QString &m : parts) {
            if (m == "Shift") mods |= Qt::ShiftModifier;
            else if (m == "Control") mods |= Qt::ControlModifier;
            else if (m == "Alt") mods |= Qt::AltModifier;
        }
        int key = 0;
        QString text;
        // Playwright's key names; with Shift, the key is the character the US layout makes, as a keyboard reports it
        static const std::map<QString, std::pair<int, QString>> named = {
            {"Enter", {Qt::Key_Return, "\r"}}, {"Escape", {Qt::Key_Escape, ""}}, {"Tab", {Qt::Key_Tab, "\t"}},
            {"Backspace", {Qt::Key_Backspace, "\b"}}, {"Delete", {Qt::Key_Delete, ""}}, {"Space", {Qt::Key_Space, " "}},
            {"Equal", {Qt::Key_Equal, "="}}, {"Minus", {Qt::Key_Minus, "-"}}, {"Slash", {Qt::Key_Slash, "/"}}, {"Period", {Qt::Key_Period, "."}},
            {"Comma", {Qt::Key_Comma, ","}}, {"Semicolon", {Qt::Key_Semicolon, ";"}},
            {"ArrowUp", {Qt::Key_Up, ""}}, {"ArrowDown", {Qt::Key_Down, ""}}, {"ArrowLeft", {Qt::Key_Left, ""}}, {"ArrowRight", {Qt::Key_Right, ""}},
            {"Home", {Qt::Key_Home, ""}}, {"End", {Qt::Key_End, ""}}, {"PageUp", {Qt::Key_PageUp, ""}}, {"PageDown", {Qt::Key_PageDown, ""}}};
        static const std::map<QString, std::pair<int, QString>> shiftedKeys = {
            {"Equal", {Qt::Key_Plus, "+"}}, {"Minus", {Qt::Key_Underscore, "_"}}, {"Slash", {Qt::Key_Question, "?"}}, {"Period", {Qt::Key_Greater, ">"}},
            {"1", {Qt::Key_Exclam, "!"}}, {"2", {Qt::Key_At, "@"}}, {"3", {Qt::Key_NumberSign, "#"}}, {"4", {Qt::Key_Dollar, "$"}},
            {"5", {Qt::Key_Percent, "%"}}, {"6", {Qt::Key_AsciiCircum, "^"}}, {"7", {Qt::Key_Ampersand, "&"}}, {"8", {Qt::Key_Asterisk, "*"}},
            {"9", {Qt::Key_ParenLeft, "("}}, {"0", {Qt::Key_ParenRight, ")"}}};
        static const std::map<QString, std::pair<int, QString>> numpad = {
            {"NumpadAdd", {Qt::Key_Plus, "+"}}, {"NumpadSubtract", {Qt::Key_Minus, "-"}}, {"NumpadMultiply", {Qt::Key_Asterisk, "*"}},
            {"NumpadDivide", {Qt::Key_Slash, "/"}}, {"NumpadDecimal", {Qt::Key_Period, "."}}, {"NumpadEnter", {Qt::Key_Enter, "\r"}}};
        if ((mods & Qt::ShiftModifier) && shiftedKeys.count(k)) { key = shiftedKeys.at(k).first; text = shiftedKeys.at(k).second; }
        else if (named.count(k)) { key = named.at(k).first; text = named.at(k).second; }
        else if (numpad.count(k)) { key = numpad.at(k).first; text = numpad.at(k).second; mods |= Qt::KeypadModifier; }
        else if (k.startsWith("Numpad") && k.size() == 7 && k[6].isDigit()) { key = Qt::Key_0 + k[6].digitValue(); text = k.mid(6); mods |= Qt::KeypadModifier; }
        else if (k.size() > 1 && k[0] == 'F' && k.mid(1).toInt() >= 1) key = Qt::Key_F1 + k.mid(1).toInt() - 1;
        else if (k.size() == 1) { key = k[0].toUpper().unicode(); text = (mods & Qt::ShiftModifier) ? k.toUpper() : k; }
        if (mods & (Qt::ControlModifier | Qt::AltModifier)) text.clear();
        QWidget *target = QApplication::focusWidget() ? QApplication::focusWidget() : topDialog();
        for (QWidget *w : QApplication::topLevelWidgets()) if (qobject_cast<QMenu *>(w) && w->isVisible()) target = w;   // an open menu takes the key
        if (!target || !key) stepFailed(line, "no focus or unknown key");
        /* v0.29.0: the modifiers' own keys go down first, as Playwright's press and a keyboard send them
           (Shift+X: Shift, then X with Shift held); a program's KEYDOWN and KEYDOWNEX see both. */
        {
            Qt::KeyboardModifiers held;
            for (const QString &m : parts) {
                const int mk = m == "Shift" ? Qt::Key_Shift : m == "Control" ? Qt::Key_Control : m == "Alt" ? Qt::Key_Alt : 0;
                if (!mk) continue;
                QKeyEvent md(QEvent::KeyPress, mk, held);   // the state before, as X gives it: Qt's modifiers() adds the key's own (it flips it for a modifier key)
                QApplication::sendEvent(target, &md);
                held |= m == "Shift" ? Qt::ShiftModifier : m == "Control" ? Qt::ControlModifier : Qt::AltModifier;
            }
        }
        QKeyEvent dn(QEvent::KeyPress, key, mods, text);
        QPointer<QWidget> there = target;                    // v0.49.0: and let go again, as a hand does: a button acts on that (Space)
        QApplication::sendEvent(target, &dn);
        auto letGo = [&there](int k, Qt::KeyboardModifiers m, const QString &t) {
            QWidget *to = QApplication::focusWidget() ? QApplication::focusWidget() : there.data();    // where the keyboard is by now
            if (!to) return;
            QKeyEvent up(QEvent::KeyRelease, k, m, t); QApplication::sendEvent(to, &up);
        };
        letGo(key, mods, text);
        Qt::KeyboardModifiers still = mods & ~Qt::KeyboardModifiers(Qt::KeypadModifier);
        for (const auto &m : {std::make_pair((int)Qt::Key_Alt, Qt::AltModifier), std::make_pair((int)Qt::Key_Control, Qt::ControlModifier), std::make_pair((int)Qt::Key_Shift, Qt::ShiftModifier)})
            if (still & m.second) { letGo(m.first, still, QString()); still &= ~Qt::KeyboardModifiers(m.second); }
        done(); return;
    }
    stepFailed(line, "this step is not supported by the Qt player (" + verb + ")");
}

/* Qt runs on a thread of its own, started by the first call and running its event
 * loop for the life of the process.  Every Rexx thread's calls are run there and
 * oodqt_next only waits on the event queue, so Qt never waits on Rexx: a Rexx
 * thread blocked on a guard cannot stop the renderer, and no thread is "the" GUI thread. */
std::thread qtThread;
std::mutex startLock;
std::condition_variable started;

void setUp() {                                         // on the Qt thread
    static int argc = 1;
    static char name[] = "oodqt";
    static char *argv[] = {name, nullptr};
    app = new QApplication(argc, argv);
    dropAccept(nullptr);                                  // v0.24.0: the drop watcher from the start, so that dialogs that did not ask refuse files
    {   // v0.23.0 (REQ-00010387): text as GDI draws it, one glyph per character, so "-->", "->" and "!=" are not joined into
        // ligatures by fonts that have them (Fira Code, Cascadia Code, JetBrains Mono); every font made from the
        // application's font inherits this, and gdiFont and pointFont set it on the fonts they make from a name
        QFont f = QApplication::font(); f.setStyleStrategy(QFont::PreferNoShaping); QApplication::setFont(f);
    }
    app->setQuitOnLastWindowClosed(false);
    app->installEventFilter(new KeyFilter(app));
    app->installEventFilter(new NmFilter(app));
    QObject::connect(app, &QApplication::focusChanged, [](QWidget *old, QWidget *now) { NmFilter::focusMoved(old, now); });
    app->installEventFilter(new MouseHub(app));
    const QByteArray file = qgetenv("OODQT_STEPS");
    if (!file.isEmpty()) {
        QFile f(QString::fromLocal8Bit(file));
        if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
            steps = new Steps;
            steps->lines = QTextStream(&f).readAll().split('\n');
            const QString home = QString::fromLocal8Bit(qgetenv("OODQT_HOME"));   // the runner's fresh directory is the page's /home/rexx
            if (!home.isEmpty()) for (QString &l : steps->lines) l.replace("/home/rexx", home);
            steps->shots = QString::fromLocal8Bit(qgetenv("OODQT_SHOTS"));
            steps->since.start();
            QObject::connect(&steps->timer, &QTimer::timeout, stepTick);
            steps->timer.start(50);
        }
    }
}

void shutDown() {                                      // stop the loop and let the Qt thread clean up, once
    static std::once_flag once;
    std::call_once(once, [] {
    if (qEnvironmentVariableIsSet("OODQT_DEBUG")) fprintf(stderr, "oodqt: shutdown requested\n");
    if (!app) return;
    QMetaObject::invokeMethod(app, [] { QApplication::quit(); }, Qt::QueuedConnection);
    if (qtThread.joinable()) qtThread.join();
    });
}

void ensureApp() {
    std::unique_lock<std::mutex> g(startLock);
    if (app) return;
    qtThread = std::thread([] {
        {
            std::lock_guard<std::mutex> s(startLock);
            setUp();
        }
        started.notify_all();
        app->exec();
        if (qEnvironmentVariableIsSet("OODQT_DEBUG")) fprintf(stderr, "oodqt: Qt loop ended\n");
        // The process is exiting: widgets are left for it to reclaim.  Deleting them here freed
        // windows already owned by other windows and corrupted the heap (v0.1.1 test runs).
        if (steps) steps->timer.stop();
        // A program that ends before its steps are done has not passed them: the rest were never checked
        // (up to v0.7.0 such a run counted as a pass; dropDownComboBox's Enter closed the dialog early in v0.8.0's first run).
        if (steps) for (int i = steps->at; i < steps->lines.size(); ++i) {
            const QString l = steps->lines[i].trimmed();
            if (l.isEmpty() || l.startsWith('#')) continue;
            fflush(stdout);
            fprintf(stderr, "oodqt: STEPS NOT FINISHED: the program ended at step %d: %s\n", i + 1, qPrintable(l));
            fflush(stderr);
            std::_Exit(4);
        }
        // Qt's pixmap cache is a global with a flush timer: emptied here, on its own thread, it stops the timer.
        // Left to the process's exit handlers, it was destroyed on the main thread ("Timers cannot be stopped
        // from another thread", every run up to v0.3.0).
        QPixmapCache::clear();
    });
    started.wait(g, [] { return app != nullptr; });
    std::atexit(shutDown);
}

QString onQt(const QString &n, const QString &p) {
    if (QThread::currentThread() == app->thread()) return call(n, p);
    QString result;
    QMetaObject::invokeMethod(app, [&] { result = call(n, p); }, Qt::BlockingQueuedConnection);
    return result;
}

}  // namespace

RexxRoutine2(RexxStringObject, oodqt_call, CSTRING, name, RexxStringObject, payload)
{
    std::string heard;                                 // v0.46.0: sound is not Qt's business: answered here, on the caller's thread
    if (oodsound::call(name, std::string(context->StringData(payload), context->StringLength(payload)), heard)) return context->NewString(heard.data(), heard.size());
    ensureApp();
    const QString p = QString::fromUtf8(context->StringData(payload), (int)context->StringLength(payload));
    const QByteArray out = onQt(QString::fromUtf8(name), p).toUtf8();
    return context->NewString(out.constData(), out.size());
}

/* Wait up to ms for one queued event; Qt keeps running on its own thread meanwhile. */
RexxRoutine1(RexxStringObject, oodqt_next, int, ms)
{
    ensureApp();
    QByteArray out;
    {
        std::unique_lock<std::mutex> g(eventsLock);
        eventsReady.wait_for(g, std::chrono::milliseconds(std::max(0, ms)), [] { return !events.empty(); });
        if (events.empty()) { ++idleWaits; return context->NullString(); }
        out = events.front().toUtf8();
        events.pop_front();
        if (qEnvironmentVariableIsSet("OODQT_DEBUG")) fprintf(stderr, "oodqt: thread %zx takes %s\n", std::hash<std::thread::id>{}(std::this_thread::get_id()) % 0xffff, QByteArray(out).replace('\x1f', '|').constData());
    }
    return context->NewString(out.constData(), out.size());
}

/* ooRexx calls this before it unloads the library: the Qt thread must be gone by then. */
void RexxEntry oodqt_unload(RexxThreadContext *) { oodsound::player().end(); shutDown(); }

RexxRoutineEntry oodqt_routines[] = {
    REXX_TYPED_ROUTINE(oodqt_call, oodqt_call),
    REXX_TYPED_ROUTINE(oodqt_next, oodqt_next),
    REXX_LAST_ROUTINE()
};

RexxPackageEntry oodqt_package_entry = {
    STANDARD_PACKAGE_HEADER
    REXX_INTERPRETER_5_0_0,
    "oodqt",
    "0.49.0",
    NULL,
    oodqt_unload,
    oodqt_routines,
    NULL
};

OOREXX_GET_PACKAGE(oodqt);
