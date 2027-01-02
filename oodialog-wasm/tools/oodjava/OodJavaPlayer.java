/* OodJavaPlayer -- drives an ooDialog program on the Java/Swing renderer from a steps file.
 * It runs as a thread in the JVM that BSF4ooRexx made; the Rexx program runs unchanged.
 * It knows nothing of the renderer's classes: it reads and acts on Swing's own component tree.
 *   play mode : the verbs wait, click, press, sleep, shot of the browser steps that name no page markup
 *   probe mode: waits for a window, notes it, then closes every window (default button, a closing word, dispose)
 * A line it cannot play ends the run with UNSUPPORTED and that line.
 * Architecture: Tom Dyer.  Coding: Claude (Fable 5.2).  30 Dec 2026.
 * Copyright (c) 2026 Tom Dyer, Rasen Falcon, Alchemy project.  CPL 1.0. */
import java.awt.*;
import java.awt.event.*;
import java.awt.image.BufferedImage;
import java.io.*;
import java.nio.file.*;
import java.util.*;
import java.util.List;
import java.util.regex.*;
import javax.swing.*;
import javax.swing.text.JTextComponent;

public class OodJavaPlayer extends Thread {
    private final String steps, logPath;
    private PrintWriter log;
    public OodJavaPlayer(String steps, String logPath) { this.steps = steps; this.logPath = logPath; setDaemon(true); setName("OodJavaPlayer"); }

    private volatile Window keyWindow;          // the window a focus step named: keys go to it while it shows
    private void say(String s) { log.println(s); log.flush(); }
    private static <T> T edt(java.util.concurrent.Callable<T> c) throws Exception {
        if (SwingUtilities.isEventDispatchThread()) return c.call();
        final Object[] r = new Object[2];
        SwingUtilities.invokeAndWait(() -> { try { r[0] = c.call(); } catch (Exception e) { r[1] = e; } });
        if (r[1] != null) throw (Exception) r[1];
        @SuppressWarnings("unchecked") T t = (T) r[0]; return t;
    }
    private static List<Window> windows() {
        List<Window> out = new ArrayList<>();
        for (Window w : Window.getWindows()) if (w.isShowing()) out.add(w);
        return out;
    }
    private static void walk(Component c, List<Component> out) {
        out.add(c);
        if (c instanceof JMenu) for (Component m : ((JMenu) c).getMenuComponents()) walk(m, out);
        if (c instanceof Container) for (Component k : ((Container) c).getComponents()) walk(k, out);
    }
    private static String plain(String s) { return s == null ? "" : s.replaceAll("<[^>]*>", "").replace("&", "").trim(); }
    private static List<String> texts(Component c) {
        List<String> t = new ArrayList<>();
        if (c instanceof Frame) t.add(((Frame) c).getTitle());
        if (c instanceof Dialog) t.add(((Dialog) c).getTitle());
        if (c instanceof AbstractButton) t.add(((AbstractButton) c).getText());
        if (c instanceof JLabel) t.add(((JLabel) c).getText());
        if (c instanceof JTextComponent) t.add(((JTextComponent) c).getText());
        if (c instanceof JTabbedPane) { JTabbedPane p = (JTabbedPane) c; for (int i = 0; i < p.getTabCount(); i++) t.add(p.getTitleAt(i)); }
        if (c instanceof JList) { ListModel<?> m = ((JList<?>) c).getModel(); for (int i = 0; i < Math.min(m.getSize(), 500); i++) t.add(String.valueOf(m.getElementAt(i))); }
        if (c instanceof JComboBox) { Object o = ((JComboBox<?>) c).getSelectedItem(); if (o != null) t.add(o.toString()); }
        if (c instanceof JTable) { JTable tb = (JTable) c; for (int r = 0; r < Math.min(tb.getRowCount(), 200); r++) for (int k = 0; k < tb.getColumnCount(); k++) t.add(String.valueOf(tb.getValueAt(r, k))); }
        if (c instanceof JTree) { JTree tr = (JTree) c; for (int i = 0; i < tr.getRowCount(); i++) t.add(String.valueOf(tr.getPathForRow(i).getLastPathComponent())); }
        List<String> out = new ArrayList<>(); for (String s : t) if (s != null) out.add(plain(s)); return out;
    }
    private static boolean match(String have, String want) {
        if (want.length() > 2 && want.startsWith("/") && want.lastIndexOf('/') > 0) {
            int e = want.lastIndexOf('/'); int f = want.substring(e + 1).contains("i") ? Pattern.CASE_INSENSITIVE : 0;
            return Pattern.compile(want.substring(1, e), f).matcher(have).find();
        }
        return have.contains(want);
    }
    /** every showing component one of whose texts matches; buttons first, front window first */
    private List<Component> find(String want) throws Exception {
        return edt(() -> {
            List<Component> all = new ArrayList<>(), hit = new ArrayList<>();
            List<Window> ws = windows(); Collections.reverse(ws);
            for (Window w : ws) walk(w, all);
            for (Component c : all) { if (!(c instanceof Window) && !c.isShowing() && !(c instanceof JMenuItem)) continue; for (String s : texts(c)) if (match(s, want)) { hit.add(c); break; } }
            hit.sort((a, b) -> Boolean.compare(b instanceof AbstractButton, a instanceof AbstractButton));
            return hit;
        });
    }
    private boolean waitFor(String want, long ms) throws Exception {
        long end = System.currentTimeMillis() + ms;
        while (System.currentTimeMillis() < end) {
            if (want == null ? !edt(OodJavaPlayer::windows).isEmpty() : !find(want).isEmpty()) return true;
            Thread.sleep(100);
        }
        return false;
    }
    private static void mouse(Component c, int x, int y) {      // press, release, click at a point of a component
        long t = System.currentTimeMillis();
        for (int id : new int[] { MouseEvent.MOUSE_PRESSED, MouseEvent.MOUSE_RELEASED, MouseEvent.MOUSE_CLICKED })
            c.dispatchEvent(new MouseEvent(c, id, t, id == MouseEvent.MOUSE_PRESSED ? InputEvent.BUTTON1_DOWN_MASK : 0, x, y, 1, false, MouseEvent.BUTTON1));
    }
    /** the front list view: its header by text, or the check box of its row R (from 1) */
    private boolean listView(String header, int row) throws Exception {
        return edt(() -> {
            List<Window> ws = windows(); Collections.reverse(ws);
            for (Window w : ws) { List<Component> all = new ArrayList<>(); walk(w, all);
                for (Component c : all) if (c instanceof JTable && c.isShowing()) { JTable t = (JTable) c;
                    if (header == null) { if (row > t.getRowCount()) return false; Rectangle r = t.getCellRect(row - 1, 0, true); mouse(t, r.x + 8, r.y + r.height / 2); return true; }
                    for (int k = 0; k < t.getColumnCount(); k++) if (match(plain(String.valueOf(t.getColumnModel().getColumn(k).getHeaderValue())), header)) { Rectangle r = t.getTableHeader().getHeaderRect(k); mouse(t.getTableHeader(), r.x + r.width / 2, r.y + r.height / 2); return true; } } }
            return false; });
    }
    private void click(Component c, String want) throws Exception {
        edt(() -> {
            if (c instanceof AbstractButton) { ((AbstractButton) c).doClick(60); return null; }
            if (c instanceof JTextComponent) c.requestFocusInWindow();   // a click in an edit control moves the focus there
            if (c instanceof JTabbedPane) { JTabbedPane p = (JTabbedPane) c; for (int i = 0; i < p.getTabCount(); i++) if (match(plain(p.getTitleAt(i)), want)) { p.setSelectedIndex(i); return null; } }
            if (c instanceof JTree) { JTree tr = (JTree) c; for (int i = 0; i < tr.getRowCount(); i++) if (match(plain(String.valueOf(tr.getPathForRow(i).getLastPathComponent())), want)) { Rectangle r = tr.getRowBounds(i); mouse(tr, r.x + r.width / 2, r.y + r.height / 2); return null; } }
            if (c instanceof JList) { JList<?> l = (JList<?>) c; for (int i = 0; i < l.getModel().getSize(); i++) if (match(plain(String.valueOf(l.getModel().getElementAt(i))), want)) { l.setSelectedIndex(i); return null; } }
            mouse(c, c.getWidth() / 2, c.getHeight() / 2);
            return null;
        });
    }
    private static final Map<String, Integer> KEYS = new HashMap<>();
    static {
        Object[] k = { "Enter", KeyEvent.VK_ENTER, "Escape", KeyEvent.VK_ESCAPE, "Tab", KeyEvent.VK_TAB, "Space", KeyEvent.VK_SPACE, " ", KeyEvent.VK_SPACE,
            "ArrowUp", KeyEvent.VK_UP, "ArrowDown", KeyEvent.VK_DOWN, "ArrowLeft", KeyEvent.VK_LEFT, "ArrowRight", KeyEvent.VK_RIGHT, "Home", KeyEvent.VK_HOME,
            "End", KeyEvent.VK_END, "PageUp", KeyEvent.VK_PAGE_UP, "PageDown", KeyEvent.VK_PAGE_DOWN, "Delete", KeyEvent.VK_DELETE, "Backspace", KeyEvent.VK_BACK_SPACE,
            "F1", KeyEvent.VK_F1, "F2", KeyEvent.VK_F2, "F3", KeyEvent.VK_F3, "F4", KeyEvent.VK_F4, "F5", KeyEvent.VK_F5, "F10", KeyEvent.VK_F10 };
        for (int i = 0; i < k.length; i += 2) KEYS.put((String) k[i], (Integer) k[i + 1]);
        for (int i = 1; i <= 12; i++) KEYS.put("F" + i, KeyEvent.VK_F1 + i - 1);
    }
    private boolean press(String combo) throws Exception {
        String[] parts = combo.split("\\+"); int mods = 0; String key = parts[parts.length - 1];
        for (int i = 0; i < parts.length - 1; i++) mods |= parts[i].equals("Control") ? InputEvent.CTRL_DOWN_MASK : parts[i].equals("Shift") ? InputEvent.SHIFT_DOWN_MASK : parts[i].equals("Alt") ? InputEvent.ALT_DOWN_MASK : 0;
        Integer code = KEYS.get(key);
        if (code == null && key.length() == 1) code = KeyEvent.getExtendedKeyCodeForChar(key.charAt(0));
        if (code == null) return false;
        final int vk = code, m = mods; final char ch = key.length() == 1 ? key.charAt(0) : key.equals("Enter") ? '\n' : key.equals("Space") ? ' ' : KeyEvent.CHAR_UNDEFINED;
        /* Escape with a menu open closes the menu, as Swing does with a real key (the menu takes the key before the window) */
        if (vk == KeyEvent.VK_ESCAPE && edt(() -> { MenuSelectionManager msm = MenuSelectionManager.defaultManager(); if (msm.getSelectedPath().length == 0) return false; msm.clearSelectedPath(); return true; })) return true;
        edt(() -> {
            Component f = KeyboardFocusManager.getCurrentKeyboardFocusManager().getFocusOwner();
            Window kw = keyWindow;                      // without a window manager (Xvfb) the focus does not follow toFront
            if (kw != null && kw.isShowing() && (f == null || SwingUtilities.getWindowAncestor(f) != kw && f != kw)) { f = kw.getMostRecentFocusOwner(); if (f == null) f = kw; }
            if (f == null) { List<Window> ws = windows(); if (ws.isEmpty()) return null; f = ws.get(ws.size() - 1); }
            long t = System.currentTimeMillis();
            f.dispatchEvent(new KeyEvent(f, KeyEvent.KEY_PRESSED, t, m, vk, ch));
            if (ch != KeyEvent.CHAR_UNDEFINED && (m & ~InputEvent.SHIFT_DOWN_MASK) == 0) f.dispatchEvent(new KeyEvent(f, KeyEvent.KEY_TYPED, t, m, KeyEvent.VK_UNDEFINED, ch));
            f.dispatchEvent(new KeyEvent(f, KeyEvent.KEY_RELEASED, t, m, vk, ch));
            return null;
        });
        return true;
    }
    /** the Qt6 runner's named probes that Swing's own components can answer (on the event thread) */
    private static String probe(String what, String arg) {
        List<Window> ws = windows(); List<Component> all = new ArrayList<>(), top = new ArrayList<>();
        for (Window w : ws) walk(w, all);
        if (!ws.isEmpty()) walk(ws.get(ws.size() - 1), top);
        List<String> v = new ArrayList<>();
        switch (what) {
            case "dlgCount": return String.valueOf(ws.size());
            case "dlgHas":                               // does any text of the top dialog hold ARG
                for (Component c : top) for (String t : texts(c)) if (t.contains(arg)) return "True";
                return "False";
            case "tabCur":                               // the current tab of the first tab control
                for (Component c : top) if (c instanceof JTabbedPane && c.isShowing()) { JTabbedPane p = (JTabbedPane) c; return p.getSelectedIndex() < 0 ? "" : plain(p.getTitleAt(p.getSelectedIndex())); }
                return "no tab control";
            case "gbTitle":                              // the first group box: its title and where it sits
                for (Component c : top) if (c instanceof JComponent && c.isShowing() && ((JComponent) c).getBorder() instanceof javax.swing.border.TitledBorder) { javax.swing.border.TitledBorder b = (javax.swing.border.TitledBorder) ((JComponent) c).getBorder(); int j = b.getTitleJustification();
                    return plain(b.getTitle()) + " " + (j == javax.swing.border.TitledBorder.RIGHT || j == javax.swing.border.TitledBorder.TRAILING ? "right" : j == javax.swing.border.TitledBorder.CENTER ? "center" : "left"); }
                return "";
            case "lvHead":                               // lvHead N: the first list view's header N, its text and alignment
                for (Component c : top) if (c instanceof JTable && c.isShowing()) { JTable t = (JTable) c; int k = Integer.parseInt(arg.trim()); if (k >= t.getColumnCount()) return "no column";
                    javax.swing.table.TableColumn col = t.getColumnModel().getColumn(k); javax.swing.table.TableCellRenderer r = col.getHeaderRenderer() != null ? col.getHeaderRenderer() : t.getTableHeader().getDefaultRenderer();
                    Component h = r.getTableCellRendererComponent(t, col.getHeaderValue(), false, false, -1, k); int a = h instanceof JLabel ? ((JLabel) h).getHorizontalAlignment() : SwingConstants.LEFT;
                    String txt = h instanceof JLabel ? plain(((JLabel) h).getText()) : plain(String.valueOf(col.getHeaderValue()));
                    return txt + " " + (a == SwingConstants.RIGHT || a == SwingConstants.TRAILING ? "right" : a == SwingConstants.CENTER ? "center" : "left"); }
                return "no list-view";
            case "stbAll": {                             // every status bar part's text, run together
                StringBuilder b = new StringBuilder(); for (Component c : top) if ("ood-stbpart".equals(c.getName()) && c.isShowing()) b.append(plain(((JLabel) c).getText())); return b.toString(); }
            case "childCount": case "childShown": {     // the child dialogs shown (the renderer names them ood-child): their number, or the first static text of each, sorted, joined by |
                int count = 0;
                for (Component c : top) if ("ood-child".equals(c.getName()) && c.isShowing()) { count++; List<Component> in = new ArrayList<>(); walk(c, in); for (Component k : in) if (k instanceof JLabel && !"ood-child".equals(k.getName())) { v.add(plain(((JLabel) k).getText())); break; } }
                if (what.equals("childCount")) return String.valueOf(count);
                Collections.sort(v); return String.join("|", v); }
            case "tabsCur":                              // every tab of the top window's tab controls, the current one with *
                for (Component c : top) if (c instanceof JTabbedPane && c.isShowing()) { JTabbedPane p = (JTabbedPane) c; for (int i = 0; i < p.getTabCount(); i++) v.add(plain(p.getTitleAt(i)) + (i == p.getSelectedIndex() ? "*" : "")); }
                return String.join(" ", v);
            case "statics":                              // the static texts of every dialog that start with ARG, joined by ,
                for (Component c : all) if (c instanceof JLabel && plain(((JLabel) c).getText()).startsWith(arg) && !plain(((JLabel) c).getText()).isEmpty()) v.add(plain(((JLabel) c).getText()));
                return String.join(",", v);
            case "lvRows": case "lvFirsts":              // every row's cells joined by /, rows by a space; or only the first cells
                for (Component c : top) if (c instanceof JTable && c.isShowing()) { JTable t = (JTable) c;
                    for (int r = 0; r < t.getRowCount(); r++) { List<String> cells = new ArrayList<>(); for (int k = 0; k < (what.equals("lvRows") ? t.getColumnCount() : 1); k++) cells.add(plain(String.valueOf(t.getValueAt(r, k)))); v.add(String.join("/", cells)); }
                    return String.join(" ", v); }
                return "no list-view";
            case "listItems":                            // the items of the top dialog's first list box
                for (Component c : top) if (c instanceof JList && c.isShowing()) { ListModel<?> m = ((JList<?>) c).getModel(); for (int i = 0; i < m.getSize(); i++) v.add(plain(String.valueOf(m.getElementAt(i)))); return String.join(",", v); }
                return "no list box";
            case "stbDocked": case "tbDocked": {        // the bar lies along the bottom (top) of its dialog's client area, full width
                boolean stb = what.equals("stbDocked"); Component bar = named(top, stb ? "ood-stb" : "ood-tb");
                if (bar == null) return "no bar";
                Rectangle b = bar.getBounds(); Container cl = bar.getParent();
                boolean edge = stb ? Math.abs(b.y + b.height - cl.getHeight()) <= 1 : b.y <= 1;
                boolean yes = edge && b.x <= 1 && Math.abs(b.width - cl.getWidth()) <= 1 && b.height >= (stb ? 18 : 22);
                return yes ? "True" : "False (bar " + b.x + "," + b.y + " " + b.width + "x" + b.height + ", client " + cl.getWidth() + "x" + cl.getHeight() + ")"; }
            case "stbText": { StringBuilder b = new StringBuilder(); for (JLabel l : parts(top)) b.append(plain(l.getText())); return b.toString(); }
            case "stbPartWidths": { List<JLabel> p = parts(top); for (int k = 0; k < Math.min(p.size(), Integer.parseInt(arg.trim())); k++) v.add(plain(p.get(k).getText()) + ":" + p.get(k).getWidth()); return String.join(" ", v); }
            case "stbPartText": case "stbPartTip": { List<JLabel> p = parts(top); int k = Integer.parseInt(arg.trim()); if (k >= p.size()) return "no part " + arg;
                return what.equals("stbPartText") ? plain(p.get(k).getText()) : String.valueOf(p.get(k).getToolTipText()); }
            case "clientBg": return ws.isEmpty() ? "" : rgb(((RootPaneContainer) ws.get(ws.size() - 1)).getContentPane().getBackground());
            case "lvColors": for (Component c : top) if (c instanceof JTable && c.isShowing()) return rgb(c.getBackground()) + " " + rgb(c.getForeground()); return "no list-view";
            case "buttonTexts": case "counts": {        // buttons and group titles outside a tool bar, in tree order; or how many of each kind
                int checks = 0, radios = 0, selects = 0, heads = 0;
                for (Component c : top) {
                    if (!c.isShowing() || (c.getParent() != null && "ood-tb".equals(c.getParent().getName()))) continue;
                    if (c instanceof AbstractButton && !(c instanceof JMenuItem)) { String t = plain(((AbstractButton) c).getText()); if (!t.isEmpty()) v.add(t); if (c instanceof JCheckBox) checks++; if (c instanceof JRadioButton) radios++; }
                    else if (c instanceof JComponent && ((JComponent) c).getBorder() instanceof javax.swing.border.TitledBorder) { String t = plain(((javax.swing.border.TitledBorder) ((JComponent) c).getBorder()).getTitle()); if (!t.isEmpty()) v.add(t); }
                    else if (c instanceof JComboBox || c instanceof JList) selects++;
                    else if (c instanceof JTable && ((JTable) c).getTableHeader() != null && ((JTable) c).getTableHeader().isShowing()) heads = ((JTable) c).getColumnCount();
                }
                return what.equals("buttonTexts") ? String.join("|", v) : checks + " " + radios + " " + selects + " " + heads; }
            case "tbButtons": case "tbPushed": case "tbDisabled": {
                Component bar = named(top, "ood-tb"); if (bar == null) return "no tool bar";
                List<AbstractButton> bs = new ArrayList<>();
                for (Component c : ((Container) bar).getComponents()) {
                    if ("ood-tbsep".equals(c.getName())) { if (what.equals("tbButtons")) v.add("|"); continue; }
                    if (!(c instanceof AbstractButton)) continue;
                    AbstractButton b = (AbstractButton) c; bs.add(b);
                    if (what.equals("tbButtons")) v.add(plain(b.getText()) + (b.isEnabled() ? "" : "(off)") + (b.isSelected() ? "(on)" : ""));
                    else if (what.equals("tbPushed") && b.isSelected()) v.add(plain(b.getText()));
                }
                if (what.equals("tbDisabled")) { int k = Integer.parseInt(arg.trim()); return k >= bs.size() ? "no button " + arg : bs.get(k).isEnabled() ? "False" : "True"; }
                return String.join(" ", v); }
            case "childInTab": {                        // the child dialog showing ARG lies inside the first tab control, below its strip
                Component tab = null, page = null;
                for (Component c : top) if (tab == null && c instanceof JTabbedPane && c.isShowing()) tab = c;
                for (Component c : top) if ("ood-child".equals(c.getName()) && c.isShowing()) { List<Component> in = new ArrayList<>(); walk(c, in); for (Component k : in) if (k instanceof JLabel && plain(((JLabel) k).getText()).contains(arg)) page = c; }
                if (tab == null || page == null) return "False (no " + (tab == null ? "tab" : "page") + ")";
                Rectangle t = new Rectangle(tab.getLocationOnScreen(), tab.getSize()), p = new Rectangle(page.getLocationOnScreen(), page.getSize());
                boolean in = p.x >= t.x && p.x + p.width <= t.x + t.width && p.y > t.y + 10 && p.y + p.height <= t.y + t.height && p.width > t.width - 20;
                return in ? "True" : "False (tab " + t + ", page " + p + ")"; }
            case "gdiPixels": {                         // "r,g,b" of each X,Y point of the top dialog's first control, as shown
                List<String> at = new ArrayList<>(); for (String xy : arg.trim().split("\\s+")) { String[] q = xy.split(","); at.add(firstControlPixel(Integer.parseInt(q[0]), Integer.parseInt(q[1]))); }
                return String.join(" ", at); }
            case "bmpButton": case "imageShown": {
                for (Component c : top) {
                    if (!c.isShowing()) continue;
                    if (what.equals("bmpButton")) { if ("ood-bmp".equals(c.getName())) return "True"; continue; }   // named by the renderer only when the picture decoded
                    Icon i = c instanceof JLabel ? ((JLabel) c).getIcon() : null;
                    if (i != null && i.getIconWidth() > 0) return "True";
                }
                return "False"; }
            case "dtpTexts": { for (Component d : byName(top, "ood-dtp")) v.add(dtpText(d)); return String.join(" | ", v); }
            case "dtpText": case "dtpOff": {
                List<Component> ds = byName(top, "ood-dtp"); int k = Integer.parseInt(arg.trim()); if (k >= ds.size()) return "no picker " + arg;
                if (what.equals("dtpText")) return dtpText(ds.get(k));
                List<Component> f = within(ds.get(k), "ood-dtp-f"); return f.isEmpty() || f.get(0).isEnabled() ? "on" : "off"; }
            case "dtpCbWidth": { for (Component c : top) if (c instanceof JComponent && arg.trim().equals(((JComponent) c).getClientProperty("data-cb"))) return ((JComponent) c).getClientProperty("min-width") + "px"; return "no field " + arg; }
            case "dtpPops": { int k = 0; for (Component c : top) if ("ood-dtp-pop".equals(c.getName()) && c.isShowing()) k++; return String.valueOf(k); }
            case "dtpPopHead": {                        // the page's head is the two arrows round the title; here they are two buttons
                for (Component c : top) if ("ood-mc-title".equals(c.getName()) && c.isShowing()) return "\u25C2" + plain(((JLabel) c).getText()) + "\u25B8";
                return "no calendar"; }
            case "fontWeight": { for (Component c : top) if (c instanceof JLabel && c.isShowing() && !inPicker(c) && !((JLabel) c).getText().isEmpty()) return c.getFont().isBold() ? "700" : "400"; return "no text"; }
            /* dev36: what is seen of pictures, read from the pixels drawn (the page reads names and offsets, which Swing has not).
               pictures: the labels that show a picture with something in it.  msgIcon: the message box's picture, its size and
               whether it is Swing's own.  lvPics N W COLOUR...: in the first W pixels of each row of the Nth list view, each of
               these colours that is there, the box round it and how many pixels; tvPics W COLOUR...: the same of the first tree.
               lvPlaces: where the first list view puts its rows. */
            case "pictures": { int k = 0; for (Component c : top) if (c instanceof JLabel && c.isShowing() && inked(((JLabel) c).getIcon())) k++; return String.valueOf(k); }
            case "msgIcon": { for (Component c : top) if (c instanceof JLabel && c.isShowing() && ((JLabel) c).getIcon() != null) { Icon i = ((JLabel) c).getIcon(), own = UIManager.getIcon("OptionPane.questionIcon");
                return i.getIconWidth() + "x" + i.getIconHeight() + " drawn " + inked(i) + " swing's own " + (own != null && Arrays.equals(pixels(i), pixels(own))); } return "none"; }
            case "lvPics": case "lvPlaces": case "tvPics": {
                String[] w = arg.trim().split("\\s+"); JComponent view = null; int k = what.equals("lvPics") ? Integer.parseInt(w[0]) : 0, at = what.equals("lvPics") ? 1 : 0;
                if (what.equals("tvPics")) { for (Component c : top) if (c instanceof JTree && c.isShowing() && view == null) view = (JComponent) c; }
                else for (Component c : top) if (isListView(c) && k-- == 0) view = (JComponent) c;
                if (view == null) return "no such view";
                List<Rectangle> cell = new ArrayList<>();
                if (view instanceof JTable) { JTable t = (JTable) view; for (int i = 0; i < t.getRowCount(); i++) cell.add(t.getCellRect(i, 0, true)); }
                else if (view instanceof JList) { JList<?> l = (JList<?>) view; for (int i = 0; i < l.getModel().getSize(); i++) cell.add(l.getCellBounds(i, i)); }
                else { JTree t = (JTree) view; for (int i = 0; i < t.getRowCount(); i++) cell.add(t.getRowBounds(i)); }
                if (what.equals("lvPlaces")) { if (cell.size() < 7) return "fewer than 7 rows"; Rectangle a = cell.get(0), b = cell.get(1), g = cell.get(6);
                    return "second " + (b.y == a.y && b.x > a.x ? "beside" : b.x == a.x && b.y > a.y ? "below" : "elsewhere") + ", seventh " + (g.y > a.y && g.x < b.x + b.width && g.y > b.y ? g.x == a.x && b.y > a.y ? "in one column" : "on a later line" : g.x > a.x ? "in a later column" : "elsewhere"); }
                java.awt.image.BufferedImage im = new java.awt.image.BufferedImage(Math.max(1, view.getWidth()), Math.max(1, view.getHeight()), java.awt.image.BufferedImage.TYPE_INT_RGB);
                Graphics2D g = im.createGraphics(); view.paint(g); g.dispose(); int wide = Integer.parseInt(w[at]);
                for (Rectangle c : cell) { StringBuilder o = new StringBuilder();
                    for (int q = at + 1; q < w.length; q++) { String[] z = w[q].split(","); int want = Integer.parseInt(z[0]) << 16 | Integer.parseInt(z[1]) << 8 | Integer.parseInt(z[2]); Rectangle box = null; int count = 0;
                        for (int y = Math.max(0, c.y); y < Math.min(im.getHeight(), c.y + c.height); y++) for (int x = Math.max(0, c.x); x < Math.min(im.getWidth(), c.x + Math.min(wide, c.width)); x++)
                            if ((im.getRGB(x, y) & 0xffffff) == want) { count++; if (box == null) box = new Rectangle(x, y, 1, 1); else box.add(new Rectangle(x, y, 1, 1)); }
                        if (box != null) o.append(o.length() > 0 ? " " : "").append(w[q]).append(' ').append(box.width).append('x').append(box.height).append(' ').append(count); }
                    v.add(o.length() == 0 ? "none" : o.toString()); }
                return String.join(" | ", v); }
            case "seenColors": { List<String> l = new ArrayList<>(seen); Collections.sort(l); return String.join(" ", l); }
            default: return null;
        }
    }
    /** the colour the top dialog's first control shows at x,y: the content pane is painted, so drawing layers are included */
    private static String firstControlPixel(int x, int y) {
        List<Window> ws = windows(); if (ws.isEmpty()) return "no dialog";
        Container pane = ((RootPaneContainer) ws.get(ws.size() - 1)).getContentPane();
        Component c = null; for (Component k : pane.getComponents()) if (c == null && k.isShowing()) c = k;
        if (c == null || x >= c.getWidth() || y >= c.getHeight()) return "outside";
        BufferedImage img = new BufferedImage(Math.max(1, pane.getWidth()), Math.max(1, pane.getHeight()), BufferedImage.TYPE_INT_ARGB);
        Graphics2D g = img.createGraphics(); try { pane.paint(g); } finally { g.dispose(); }
        Point p = SwingUtilities.convertPoint(c, x, y, pane);
        if (p.x < 0 || p.y < 0 || p.x >= img.getWidth() || p.y >= img.getHeight()) return "outside";
        Color col = new Color(img.getRGB(p.x, p.y)); return col.getRed() + "," + col.getGreen() + "," + col.getBlue();
    }
    private static boolean inPicker(Component c) { for (Component p = c.getParent(); p != null; p = p.getParent()) if ("ood-dtp".equals(p.getName())) return true; return false; }
    private static List<Component> byName(List<Component> in, String name) { List<Component> out = new ArrayList<>(); for (Component c : in) if (name.equals(c.getName()) && c.isShowing()) out.add(c); return out; }
    private static List<Component> within(Component d, String name) { List<Component> all = new ArrayList<>(); walk(d, all); return byName(all, name); }
    /** what a date picker shows: the parse box if it is up, else the texts of the field view */
    private static String dtpText(Component d) {
        List<Component> p = within(d, "ood-dtp-parse"); if (!p.isEmpty()) return ((JTextField) p.get(0)).getText();
        StringBuilder b = new StringBuilder(); for (Component view : within(d, "ood-dtp-view")) for (Component k : ((Container) view).getComponents()) if (k instanceof JLabel) b.append(((JLabel) k).getText());
        return b.toString();
    }
    /** a date picker selector of the steps (.ood-dtp >> nth=N >> part), in the front window */
    private Component dtpPart(String sel) throws Exception {
        String[] path = sel.split("\\s*>>\\s*"); int[] at = { 0 };
        return edt(() -> {
            List<Window> ws = windows(); if (ws.isEmpty()) return null; List<Component> top = new ArrayList<>(); walk(ws.get(ws.size() - 1), top);
            if (sel.equals(".ood-dtp-parse") || sel.equals(".ood-dtp-pop")) { List<Component> h = byName(top, sel.substring(1)); return h.isEmpty() ? null : h.get(0); }
            if (path[0].equals(".ood-dtp-grid")) {      // the calendar day with exactly this number, in the month shown
                Matcher day = Pattern.compile("^text=\"(\\d+)\"$").matcher(path[1]); if (!day.matches()) return null;
                for (Component g : byName(top, "ood-mc-grid")) for (Component c : ((Container) g).getComponents())
                    if (c instanceof JButton && c.isEnabled() && ((JButton) c).getText().equals(day.group(1)) && !Color.GRAY.equals(c.getForeground())) return c;
                return null; }
            int i = 1, n = 0; if (i < path.length && path[i].startsWith("nth=")) { n = Integer.parseInt(path[i].substring(4)); i++; }
            List<Component> pickers = byName(top, "ood-dtp"); if (path[0].equals(".ood-dtp .ood-dtp-f")) pickers = null;
            if (pickers == null) { List<Component> f = byName(top, "ood-dtp-f"); return n < f.size() ? f.get(n) : null; }
            if (n >= pickers.size()) return null; Component d = pickers.get(n);
            if (i >= path.length) { List<Component> f = within(d, "ood-dtp-f"); return f.isEmpty() ? null : f.get(0); }
            String part = path[i]; int m = 0; if (i + 1 < path.length && path[i + 1].startsWith("nth=")) m = Integer.parseInt(path[i + 1].substring(4));
            List<Component> all = new ArrayList<>(), hit = new ArrayList<>(); walk(d, all);
            for (Component c : all) {
                if (!c.isShowing()) continue;
                if (part.equals(".ood-dtp-f") && "ood-dtp-f".equals(c.getName())) hit.add(c);
                if (part.startsWith("[data-cb=") && c instanceof JComponent && part.equals("[data-cb=\"" + ((JComponent) c).getClientProperty("data-cb") + "\"]")) hit.add(c);
                if (part.equals(".ood-dtp-check") && c instanceof JCheckBox) hit.add(c);
                if (part.equals(".ood-dtp-spin span") && c instanceof JButton && c.getParent() instanceof JSpinner) hit.add(c);
            }
            if (part.equals(".ood-dtp-spin span")) hit.sort(Comparator.comparingInt(Component::getY));   // the up arrow first, as on the page
            return m < hit.size() ? hit.get(m) : null;
        });
    }
    private static final Set<String> seen = Collections.synchronizedSet(new LinkedHashSet<>());
    private static volatile Thread watcher;
    private static Component named(List<Component> in, String name) { for (Component c : in) if (name.equals(c.getName()) && c.isShowing()) return c; return null; }
    private static List<JLabel> parts(List<Component> in) { List<JLabel> p = new ArrayList<>(); for (Component c : in) if ("ood-stbpart".equals(c.getName()) && c.isShowing()) p.add((JLabel) c); return p; }
    private static String rgb(Color c) { return "rgb(" + c.getRed() + ", " + c.getGreen() + ", " + c.getBlue() + ")"; }
    /** the kind a selector names: edit, check, static, sbar; null when the player does not know it */
    private static String kindOf(String sel) {
        String s = sel.replaceAll(">>\\s*nth=\\d+", "").replaceAll(":not\\(:empty\\)", "").trim();
        if (s.matches("\\.ood-child:has-text\\(\".*\"\\) input")) return "childedit";   // the edit in the child dialog showing that text
        if (s.matches("\\.ood-(dlg|child) (input|input\\.ood-edit)")) return "edit1";      // a one-line edit control
        if (s.equals(".ood-dlg input:not([readonly])")) return "edit1";
        if (s.equals(".ood-dlg input[readonly]")) return "roedit";
        if (s.equals(".ood-dlg button.ood-def")) return "defbutton";
        if (s.equals(".ood-track")) return "track";                   // dev35: the track bars and the list boxes, in the order they were added
        if (s.equals(".ood-dlg select")) return "list";
        if (s.equals(".ood-lv")) return "listview";                   // dev36
        if (s.equals(".ood-dlg .ood-c")) return "ctl";                // the dialog's controls, in the order they were added
        if (s.matches("\\.ood-(dlg|child) textarea")) return "editm";                      // a multi-line one
        if (s.matches("\\.ood-(dlg|child) \\.ood-edit")) return "edit";
        if (s.equals(".ood-image img")) return "picture";
        if (s.equals("button.ood-bmp")) return "picbutton";
        if (s.equals(".ood-ud")) return "ud";
        if (s.equals(".ood-ud button:first-child")) return "udup";
        if (s.equals(".ood-ud button:last-child")) return "uddown";
        if (s.matches("(\\.ood-(dlg|child) )?\\.ood-check( input)?")) return "check";
        if (s.equals(".ood-dlg > .ood-client > button")) return "ownbutton";
        if (s.matches("(\\.ood-dlg )?\\.ood-static")) return "static";
        if (s.matches("(\\.ood-dlg )?\\.ood-sbar")) return "sbar";
        return null;
    }
    /** the selector's control in the front window that has one: >> nth=N picks, :not(:empty) wants a text */
    private Component control(String sel) throws Exception {
        final String kind = kindOf(sel); if (kind == null) return null;
        Matcher m = Pattern.compile(">>\\s*nth=(\\d+)").matcher(sel); final int nth = m.find() ? Integer.parseInt(m.group(1)) : 0;
        final boolean filled = sel.contains(":not(:empty)");
        Matcher hm = Pattern.compile(":has-text\\(\"(.*)\"\\)").matcher(sel); final String within = hm.find() ? hm.group(1) : null;
        return edt(() -> {
            List<Window> ws = windows(); Collections.reverse(ws);
            for (Window w : ws) {
                List<Component> all = new ArrayList<>(), hit = new ArrayList<>(); walk(w, all);
                for (Component c : all) {
                    if (c instanceof Window || !c.isShowing()) continue;
                    if (kind.equals("ctl")) { if (w instanceof RootPaneContainer && c.getParent() == ((RootPaneContainer) w).getContentPane()) hit.add(c); continue; }
                    if (kind.equals("defbutton")) { if (w instanceof RootPaneContainer && c == ((RootPaneContainer) w).getRootPane().getDefaultButton()) hit.add(c); continue; }
                    if (kind.equals("roedit")) { if (c instanceof JTextField && !((JTextField) c).isEditable()) hit.add(c); continue; }
                    if (kind.equals("childedit")) { if (c instanceof JTextField && childShows(c, within)) hit.add(c); continue; }
                    if (kind.equals("picture")) { if (c instanceof JLabel && ((JLabel) c).getIcon() != null) hit.add(c); continue; }
                    if (kind.equals("picbutton")) { if ("ood-bmp".equals(c.getName())) hit.add(c); continue; }
                    if (inPicker(c)) continue;
                    boolean is = kind.startsWith("edit") ? (kind.equals("edit1") ? c instanceof JTextField : kind.equals("editm") ? c instanceof JTextArea || c instanceof JEditorPane : true) && c instanceof JTextComponent && ((JTextComponent) c).isEditable() && !(c.getParent() instanceof JComboBox) && !(SwingUtilities.getAncestorOfClass(JSpinner.class, c) != null)
                               : kind.equals("check") ? c instanceof JCheckBox
                               : kind.equals("ud") ? "ood-ud".equals(c.getName())
                               : kind.equals("udup") ? c instanceof JButton && c.getParent() != null && "ood-ud".equals(c.getParent().getName()) && c.getParent().getComponent(0) == c
                               : kind.equals("uddown") ? c instanceof JButton && c.getParent() != null && "ood-ud".equals(c.getParent().getName()) && c.getParent().getComponent(c.getParent().getComponentCount() - 1) == c
                               : kind.equals("ownbutton") ? c instanceof JButton && !inChild(c)
                               : kind.equals("track") ? c instanceof JSlider : kind.equals("listview") ? isListView(c) : kind.equals("list") ? c instanceof JList && !isListView(c) && !(SwingUtilities.getWindowAncestor(c) instanceof JWindow)
                               : kind.equals("sbar") ? c instanceof JScrollBar && !(c.getParent() instanceof JScrollPane)
                               : c instanceof JLabel || (c instanceof JTextComponent && !((JTextComponent) c).isEditable());
                    if (is && filled && String.join("", texts(c)).isEmpty()) is = false;
                    if (is) hit.add(c);
                }
                if (hit.size() > nth) return hit.get(nth);
            }
            return null;
        });
    }
    private static boolean childShows(Component c, String text) {
        for (Component p = c; p != null; p = p.getParent()) if ("ood-child".equals(p.getName())) { List<Component> in = new ArrayList<>(); walk(p, in); for (Component k : in) for (String t : texts(k)) if (k instanceof JLabel && t.contains(text)) return true; return false; }
        return false; }
    private static boolean inChild(Component c) { for (Component p = c; p != null; p = p.getParent()) if ("ood-child".equals(p.getName())) return true; return false; }
    private void typeChar(char ch) throws Exception {
        edt(() -> {
            Component f = KeyboardFocusManager.getCurrentKeyboardFocusManager().getFocusOwner(); if (f == null) return null;
            f.dispatchEvent(new KeyEvent(f, KeyEvent.KEY_TYPED, System.currentTimeMillis(), 0, KeyEvent.VK_UNDEFINED, ch));
            return null;
        });
    }
    /** a list view's table, or the list it shows its icon, small icon and list views in (a list box's list is never wrapped) */
    private static boolean isListView(Component c) { return c.isShowing() && (c instanceof JTable || c instanceof JList && ((JList<?>) c).getLayoutOrientation() != JList.VERTICAL); }
    private static int[] pixels(Icon i) {
        java.awt.image.BufferedImage b = new java.awt.image.BufferedImage(Math.max(1, i.getIconWidth()), Math.max(1, i.getIconHeight()), java.awt.image.BufferedImage.TYPE_INT_ARGB);
        Graphics2D g = b.createGraphics(); i.paintIcon(new JLabel(), g, 0, 0); g.dispose(); return b.getRGB(0, 0, b.getWidth(), b.getHeight(), null, 0, b.getWidth());
    }
    private static boolean inked(Icon i) { if (i == null) return false; for (int p : pixels(i)) if (p >>> 24 > 128) return true; return false; }
    private static String dialogPixel(int x, int y) {
        List<Window> ws = windows(); if (ws.isEmpty() || !(ws.get(ws.size() - 1) instanceof RootPaneContainer)) return "no dialog";
        Container c = ((RootPaneContainer) ws.get(ws.size() - 1)).getContentPane(); if (x >= c.getWidth() || y >= c.getHeight()) return "outside " + c.getWidth() + "x" + c.getHeight();
        java.awt.image.BufferedImage b = new java.awt.image.BufferedImage(c.getWidth(), c.getHeight(), java.awt.image.BufferedImage.TYPE_INT_RGB);
        Graphics2D g = b.createGraphics(); c.paint(g); g.dispose(); return String.format("#%06x", b.getRGB(x, y) & 0xffffff);
    }
    private void shot(String name) {
        try {
            List<Window> ws = edt(OodJavaPlayer::windows); if (ws.isEmpty()) return;
            Window w = ws.get(ws.size() - 1);
            java.awt.image.BufferedImage im = edt(() -> { java.awt.image.BufferedImage b = new java.awt.image.BufferedImage(Math.max(1, w.getWidth()), Math.max(1, w.getHeight()), java.awt.image.BufferedImage.TYPE_INT_RGB); w.paint(b.getGraphics()); return b; });
            javax.imageio.ImageIO.write(im, "png", new File(name)); say("shot " + name);
        } catch (Exception e) { say("shot failed " + e); }
    }
    private static final String CLOSERS = "/^(OK|Ok|Close|Cancel|Exit|Quit|Done|Finish|End|No|Yes|E&xit|Abbrechen)$/";
    private static final String REFUSERS = "/^(Cancel|Close|No|Exit|Quit|Abbrechen)$/";
    private void closeAll(long ms) throws Exception {
        int tries = 0; Window last = null;
        long end = System.currentTimeMillis() + ms;
        while (System.currentTimeMillis() < end) {
            List<Window> ws = edt(OodJavaPlayer::windows); if (ws.isEmpty()) { Thread.sleep(400); if (edt(OodJavaPlayer::windows).isEmpty()) return; continue; }
            Window top = ws.get(ws.size() - 1);
            if (top != last) { tries = 0; last = top; }
            JButton def = edt(() -> top instanceof RootPaneContainer ? ((RootPaneContainer) top).getRootPane().getDefaultButton() : null);
            /* the first press is the dialog's own way out (OK, Close ...); a dialog that refuses it, as a
               property sheet whose page will not be left, is then cancelled */
            String words = tries++ == 0 ? CLOSERS : REFUSERS;
            List<Component> named = find(words);
            if (named.isEmpty() && words == REFUSERS) named = find(words = CLOSERS);
            if (!named.isEmpty() && named.get(0) instanceof AbstractButton) click(named.get(0), words);
            else if (def != null) click(def, "");
            else edt(() -> { top.dispatchEvent(new WindowEvent(top, WindowEvent.WINDOW_CLOSING)); return null; });
            Thread.sleep(500);
        }
    }
    private String describe() throws Exception {
        return edt(() -> {
            StringBuilder b = new StringBuilder();
            for (Window w : windows()) { List<Component> all = new ArrayList<>(); walk(w, all); List<String> t = texts(w); b.append("window \"").append(t.isEmpty() ? "" : t.get(0)).append("\" ").append(w.getWidth()).append("x").append(w.getHeight()).append(" components ").append(all.size()).append("; "); }
            return b.toString();
        });
    }

    @Override public void run() {
        try { log = new PrintWriter(new FileWriter(logPath)); } catch (IOException e) { return; }
        try {
            if (steps.equals("PROBE")) {
                if (!waitFor(null, 25000)) { say("RESULT nowindow"); return; }
                Thread.sleep(1200); say("SHOWN " + describe());
                closeAll(12000);
                if (edt(OodJavaPlayer::windows).isEmpty()) say("RESULT closed");
                else { say("RESULT stillopen " + describe()); say("TEXTS " + edt(() -> { StringBuilder b = new StringBuilder(); List<Component> all = new ArrayList<>(); for (Window w : windows()) walk(w, all); for (Component c : all) if (c instanceof AbstractButton) b.append(c.getClass().getSimpleName()).append(c.isEnabled() ? "" : "(off)").append(texts(c)).append(' '); return b.toString(); })); }
                return;
            }
            int n = 0;
            for (String raw : Files.readAllLines(Paths.get(steps))) {
                n++; String line = raw.trim(); if (line.isEmpty() || line.startsWith("#")) continue;
                String verb = line.split("\\s+")[0], rest = line.substring(verb.length()).trim();
                String text = null; int at = rest.indexOf(">> text="); if (at >= 0) text = rest.substring(at + 8).trim();
                if (text != null && text.length() > 1 && text.startsWith("\"") && text.endsWith("\"")) text = "/^" + Pattern.quote(text.substring(1, text.length() - 1)) + "$/";   // text="Ok" is the whole text
                { Matcher ti = Pattern.compile("^(\\.ood-(?:dlg|msgbox)) >> button:text-is\\(\"(.*)\"\\)$").matcher(rest);   // a button with exactly this text
                  if (ti.matches()) { text = "/^" + Pattern.quote(ti.group(2)) + "$/"; rest = ti.group(1) + " button"; at = -1; } }
                String sel = (at >= 0 ? rest.substring(0, at) : rest).trim();
                boolean plainSel = (sel.matches("\\.ood-(dlg|msgbox|menubar|menu|tabbtn)( button(\\.ood-def)?)?") || (text != null && sel.matches("\\.ood-(child|lv|tb|tv)"))) ;
                if (verb.equals("click") && sel.equals(".ood-lv th") && text != null) { if (!listView(text, 0)) { say("RESULT STEPFAILED line " + n + " no such header: " + line); closeAll(6000); return; } Thread.sleep(200); continue; }
                { Matcher lc = Pattern.compile("^\\.ood-lv tr:nth-child\\((\\d+)\\) \\.ood-lvchk$").matcher(rest);
                  if (verb.equals("click") && lc.matches()) { if (!listView(null, Integer.parseInt(lc.group(1)))) { say("RESULT STEPFAILED line " + n + " no such row: " + line); closeAll(6000); return; } Thread.sleep(200); continue; } }
                if ((verb.equals("click") || verb.equals("wait")) && rest.startsWith(".ood-dtp")) {
                    Component c = null; long end = System.currentTimeMillis() + 10000;
                    while (c == null && System.currentTimeMillis() < end) { c = dtpPart(rest); if (c == null) Thread.sleep(100); }
                    if (c == null) { say("RESULT STEPFAILED line " + n + ": " + line + " | showing: " + describe()); closeAll(6000); return; }
                    if (verb.equals("click")) click(c, ""); Thread.sleep(200); continue;
                }
                if (verb.equals("clearseen")) { seen.clear(); continue; }
                if (verb.equals("watchpixel")) {         // watchpixel SELECTOR @ X Y: record the pure drawing colours shown there
                    Matcher wm = Pattern.compile("^\\.ood-dlg \\.ood-c >> nth=0 @ (\\d+) (\\d+)$").matcher(rest);
                    if (!wm.matches()) { say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return; }
                    final int wx = Integer.parseInt(wm.group(1)), wy = Integer.parseInt(wm.group(2)); seen.clear();
                    final String before = edt(() -> firstControlPixel(wx, wy));
                    watcher = new Thread(() -> { while (true) { try { String c = edt(() -> firstControlPixel(wx, wy)); if (!c.equals(before) && c.contains(",")) seen.add(c); Thread.sleep(10); } catch (Exception e) { return; } } });
                    watcher.setDaemon(true); watcher.start(); continue;
                }
                if (verb.equals("mouse")) {              // dev35: mouse click SELECTOR >> nth=N @ X Y: a real press and release at that place of the control
                    Matcher mm = Pattern.compile("^click (.*) @ (\\d+) (\\d+)$").matcher(rest);
                    if (!mm.matches() || kindOf(mm.group(1)) == null) { say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return; }
                    Component c = control(mm.group(1)); if (c == null) { say("RESULT STEPFAILED line " + n + " no such control: " + line); closeAll(6000); return; }
                    edt(() -> { mouse(c, Integer.parseInt(mm.group(2)), Integer.parseInt(mm.group(3))); return null; }); Thread.sleep(200); continue;
                }
                if (verb.equals("expect") && rest.startsWith("pixel .ood-dlg @ ")) {   // dev35: the colour the front dialog shows at a place of its client area
                    Matcher pm = Pattern.compile("^pixel \\.ood-dlg @ (\\d+) (\\d+) ==> (#[0-9a-f]{6})$").matcher(rest);
                    if (!pm.matches()) { say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return; }
                    String got = ""; long end = System.currentTimeMillis() + 5000;
                    while (!got.equals(pm.group(3)) && System.currentTimeMillis() < end) { got = edt(() -> dialogPixel(Integer.parseInt(pm.group(1)), Integer.parseInt(pm.group(2)))); Thread.sleep(100); }
                    if (!got.equals(pm.group(3))) { say("RESULT STEPFAILED line " + n + ": " + line + " | got: " + got); closeAll(6000); return; }
                    continue;
                }
                if (verb.equals("sleep")) { Thread.sleep(Long.parseLong(rest)); continue; }
                if (verb.equals("shot")) { shot(rest.replaceAll("[^A-Za-z0-9_.-]", "_") + ".png"); continue; }
                if (verb.equals("press")) { if (!press(rest)) { say("RESULT UNSUPPORTED line " + n + ": " + line); return; } Thread.sleep(150); continue; }
                if ((verb.equals("wait") || verb.equals("click")) && plainSel && (text != null || verb.equals("wait") || sel.endsWith("ood-def"))) {
                    if (text == null && verb.equals("click")) {
                        /* the front window that has a default button (an owned palette in front may have none) */
                        JButton def = edt(() -> { List<Window> ws = windows(); Collections.reverse(ws); for (Window w : ws) if (w instanceof RootPaneContainer) { JButton b = ((RootPaneContainer) w).getRootPane().getDefaultButton(); if (b != null && b.isShowing()) return b; } return null; });
                        if (def == null) { say("RESULT STEPFAILED line " + n + " no default button: " + line); return; }
                        click(def, ""); Thread.sleep(150); continue;
                    }
                    if (!waitFor(text, 15000)) { say("RESULT STEPFAILED line " + n + ": " + line + " | showing: " + describe()); closeAll(6000); return; }
                    if (verb.equals("click")) { click(find(text).get(0), text); Thread.sleep(150); }
                    continue;
                }
                /* 30 Dec, second pass: fill, focus, type, click and expect text|value|title on a control named by
                   its kind (the Qt6 runner's dialect).  A selector's kind is its last .ood-NAME or tag word. */
                if (verb.equals("type")) { for (char ch : rest.toCharArray()) typeChar(ch); Thread.sleep(150); continue; }
                String value = null; String target = rest;
                if (verb.equals("expect")) {
                    int cut = rest.indexOf(" ==> ");
                    if (cut < 0 && rest.endsWith(" ==>")) { cut = rest.length() - 4; rest = rest + " "; }
                    String left = cut < 0 ? rest : rest.substring(0, cut).trim(); String what = left.split("\\s+")[0];
                    String argOf = left.startsWith(what) ? left.substring(what.length()).trim() : "";
                    if (left.equals("document.querySelector('button.ood-bmp').style.backgroundImage.startsWith('url(\"data:image/bmp;base64,')")) what = "bmpButton";
                    if (left.equals("document.querySelector('.ood-image img').naturalWidth > 0")) what = "imageShown";
                    if (left.equals("document.querySelector('.ood-dtp .ood-dtp-view').textContent")) { what = "dtpText"; argOf = "0"; }
                    if (left.equals("document.querySelector('.ood-dlg input.ood-edit').value")) { what = "value"; left = "value .ood-dlg input.ood-edit"; }
                    if (left.equals("getComputedStyle(document.querySelector('.ood-static')).fontWeight")) what = "fontWeight";
                    if (left.equals("document.querySelectorAll('.ood-dlg').length")) what = "dlgCount";
                    if (left.equals("document.querySelector('.ood-tabbtn.ood-cur').textContent")) what = "tabCur";
                    if (left.equals("[...document.querySelectorAll('.ood-child')].filter(e => e.style.visibility !== 'hidden').length")) what = "childCount";
                    if (left.equals("document.querySelector('.ood-static:not(:empty)').textContent")) { what = "text"; left = "text .ood-static:not(:empty)"; }
                    if (left.equals("[...document.querySelectorAll('.ood-dlg select[size] option')].map(o => o.textContent).join(',')")) what = "listItems";
                    if (left.equals("document.querySelector('.ood-dlg input[readonly]').value")) { what = "value"; left = "value .ood-dlg input[readonly]"; }
                    Matcher has = Pattern.compile("^document\\.querySelector\\('\\.ood-dlg'\\)\\.innerText\\.includes\\('(.*)'\\)$").matcher(left);
                    final boolean includes = has.matches(); if (includes) what = "dlgHas";
                    if (cut < 0 || !what.matches("dtpTexts|dtpText|dtpOff|dtpCbWidth|dtpPops|dtpPopHead|fontWeight|bmpButton|imageShown|gdiPixels|seenColors|text|value|title|tabsCur|statics|lvRows|lvFirsts|dlgCount|childCount|childShown|tabCur|gbTitle|lvHead|stbAll|dlgHas|stbDocked|tbDocked|stbText|stbPartWidths|stbPartText|stbPartTip|clientBg|lvColors|buttonTexts|counts|tbButtons|tbPushed|tbDisabled|childInTab|listItems|pictures|msgIcon|lvPics|tvPics|lvPlaces|fontFamily|size")) { say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return; }
                    value = rest.substring(Math.min(rest.length(), cut + 5)).trim();
                    if (what.matches("text|value") && left.startsWith(what + " ")) argOf = left.substring(what.length()).trim();
                    if (includes) argOf = has.group(1);
                    final String parg = argOf; target = parg;
                    if (what.matches("fontFamily|size") && kindOf(target) == null) { say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return; }
                    if (what.matches("text|value") && kindOf(target) == null) { say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return; }
                    long end = System.currentTimeMillis() + 5000; String got = null; final String w = what;
                    while (System.currentTimeMillis() < end) {
                        if (what.equals("title")) { List<Window> ws = edt(OodJavaPlayer::windows); got = ws.isEmpty() ? null : texts(ws.get(ws.size() - 1)).stream().findFirst().orElse(""); }
                        else if (what.matches("text|value")) { Component c = control(target); got = c == null ? null : edt(() -> String.join(" ", texts(c))); }
                        else if (what.matches("fontFamily|size")) { Component c = control(target); got = c == null ? null : edt(() -> w.equals("size") ? c.getWidth() + " " + c.getHeight() : c.getFont().getName()); }
                        else got = edt(() -> probe(w, parg));
                        if (got != null) got = got.replace(System.getProperty("user.dir"), "/home/rexx");   // the test folder, as the runner maps it in the output
                        if (value.equals(got)) break;
                        Thread.sleep(100);
                    }
                    if (!value.equals(got)) { say("RESULT STEPFAILED line " + n + ": " + line + " | got: " + got + " | " + describe()); closeAll(6000); return; }
                    continue;
                }
                if (verb.equals("focus") && sel.equals(".ood-dlg") && text != null) {
                    if (!waitFor(text, 10000)) { say("RESULT STEPFAILED line " + n + ": " + line); closeAll(6000); return; }
                    final Component hit = find(text).get(0);
                    boolean ok = edt(() -> { Window w = hit instanceof Window ? (Window) hit : SwingUtilities.getWindowAncestor(hit); if (w == null) return false; w.toFront(); w.requestFocus(); keyWindow = w; return true; });
                    if (!ok) { say("RESULT STEPFAILED line " + n + ": " + line); closeAll(6000); return; }
                    Thread.sleep(300); continue;
                }
                if (verb.equals("fill") || verb.equals("select")) { int cut = rest.indexOf(" => "); if (cut >= 0) { value = rest.substring(cut + 4); target = rest.substring(0, cut).trim(); } }
                if (verb.equals("fill") || verb.equals("focus") || verb.equals("click") || verb.equals("wait")) {
                    Component c = null; long end = System.currentTimeMillis() + 10000; String tsel = target;
                    if (kindOf(tsel) == null) { say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return; }
                    while (c == null && System.currentTimeMillis() < end) { c = control(tsel); if (c == null) Thread.sleep(100); }
                    if (c == null) { say("RESULT STEPFAILED line " + n + ": " + line + " | showing: " + describe()); closeAll(6000); return; }
                    final Component cc = c; final String v = value;
                    if (verb.equals("focus")) edt(() -> { cc.requestFocusInWindow(); return null; });
                    if (verb.equals("click")) click(cc, "");
                    if (verb.equals("fill")) {
                        if (!(cc instanceof JTextComponent) || v == null) { say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return; }
                        edt(() -> { cc.requestFocusInWindow(); ((JTextComponent) cc).selectAll(); ((JTextComponent) cc).replaceSelection(v); return null; });
                    }
                    Thread.sleep(200); continue;
                }
                say("RESULT UNSUPPORTED line " + n + ": " + line); closeAll(6000); return;
            }
            Thread.sleep(800);
            if (!edt(OodJavaPlayer::windows).isEmpty()) { say("NOTE windows left after the steps: " + describe()); closeAll(8000); }
            say("RESULT played");
        } catch (Throwable t) { say("RESULT PLAYERERROR " + t); }
    }
}
